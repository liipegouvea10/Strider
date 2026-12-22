begin;

alter table public.strider_clans
 add column city text not null default '' check(char_length(city) <= 80),
 add column neighborhood text not null default '' check(char_length(neighborhood) <= 80),
 add column description text not null default '' check(char_length(description) <= 500);

create function public.strider_save_clan_directory_profile(
 p_name text, p_photo text, p_frame text, p_id uuid,
 p_city text, p_neighborhood text, p_description text
) returns uuid
language plpgsql security definer set search_path='' as $$
declare clan_id uuid;
begin
 if not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if p_city is null or char_length(btrim(p_city)) > 80
  or p_neighborhood is null or char_length(btrim(p_neighborhood)) > 80
  or p_description is null or char_length(btrim(p_description)) > 500
  or (btrim(p_neighborhood) <> '' and btrim(p_city) = '') then
  raise exception 'Invalid clan profile' using errcode='22023';
 end if;
 clan_id := public.strider_save_clan(p_name,p_photo,p_frame,p_id);
 update public.strider_clans
 set city=btrim(p_city), neighborhood=btrim(p_neighborhood), description=btrim(p_description)
 where id=clan_id;
 return clan_id;
end;
$$;
revoke all on function public.strider_save_clan_directory_profile(text,text,text,uuid,text,text,text)
 from public,anon,authenticated;

-- The existing action remains valid for older clients without the directory fields.
do $$
declare original text; updated text;
begin
 original := pg_get_functiondef('public.strider_secure_action(uuid,text,jsonb)'::regprocedure);
 updated := replace(original, 'when ''strider_save_clan'' then v_result:=',
 $branch$when 'strider_save_clan_profile' then
  v_result:=public.strider_save_clan_directory_profile(
   p_params->>'p_name',p_params->>'p_photo',p_params->>'p_frame',(p_params->>'p_id')::uuid,
   p_params->>'p_city',p_params->>'p_neighborhood',p_params->>'p_description');
 when 'strider_save_clan' then v_result:=$branch$);
 if updated=original then raise exception 'Unexpected clan save action'; end if;
 execute updated;
end;
$$;

create function public.strider_clan_search_text(p_text text) returns text
language sql immutable strict set search_path='' as $$
 select translate(lower(btrim(p_text)), 'áàâãäéèêëíìîïóòôõöúùûüç', 'aaaaaeeeeiiiiooooouuuuc');
$$;
revoke all on function public.strider_clan_search_text(text) from public,anon,authenticated;

create function public.strider_explore_clans(
 p_search text, p_scope text, p_sort text, p_city text, p_neighborhood text, p_offset integer
) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
 v_search text := public.strider_clan_search_text(p_search);
 v_city text := public.strider_clan_search_text(p_city);
 v_neighborhood text := public.strider_clan_search_text(p_neighborhood);
begin
 if not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if coalesce(char_length(p_search),81)>80 or coalesce(char_length(p_city),81)>80
  or coalesce(char_length(p_neighborhood),81)>80
  or coalesce(p_scope,'') not in ('all','following','followers')
  or coalesce(p_sort,'') not in ('name','nearby','members')
  or (p_sort='nearby' and v_city='')
  or p_offset is null or p_offset<0 then
  raise exception 'Invalid clan search' using errcode='22023';
 end if;
 with matches as (
  select c.id,c.name,c.photo_path,c.frame,c.equipped_clan_frame,c.city,c.neighborhood,
   (select count(*) from public.strider_clan_members m where m.clan_id=c.id) members,
   case when p_sort='nearby' and public.strider_clan_search_text(c.city)=v_city then
    case when v_neighborhood<>'' and public.strider_clan_search_text(c.neighborhood)=v_neighborhood
     then 2 else 1 end
    else 0 end proximity
  from public.strider_clans c
  where strpos(public.strider_clan_search_text(c.name),v_search)>0
   and not public.strider_is_blocked(auth.uid(),c.owner_id)
   and (p_scope='all' or exists (
    select from public.strider_clan_members m
    join public.strider_follows f on (
     (p_scope='following' and f.follower=auth.uid() and f.followed=m.user_id)
     or (p_scope='followers' and f.followed=auth.uid() and f.follower=m.user_id)
    )
    where m.clan_id=c.id and not public.strider_is_blocked(auth.uid(),m.user_id)
   ))
 ), ranked as (
  select *, row_number() over(order by proximity desc,
   case when p_sort='members' then members end desc,
   public.strider_clan_search_text(name),id) as position
  from matches
 ), page as (
  select * from ranked order by position offset p_offset limit 26
 )
 select jsonb_build_object(
  'items',coalesce((select jsonb_agg(to_jsonb(p)-'proximity'-'position' order by position)
   from page p where position<=p_offset::bigint+25),'[]'::jsonb),
  'next_offset',case when (select count(*) from page)=26 then p_offset::bigint+25 end
 ) into result;
 return result;
end;
$$;
revoke all on function public.strider_explore_clans(text,text,text,text,text,integer) from public,anon;
grant execute on function public.strider_explore_clans(text,text,text,text,text,integer) to authenticated;

-- Keep the training marker optional for existing clients and out of public projections.
do $$
declare original text; updated text;
begin
 original := pg_get_functiondef('public.strider_save_activity_details(uuid,text,jsonb)'::regprocedure);
 updated := replace(original, ' select * into old from public.strider_activity_details',
 $body$ if v_type='run' and p_data->'details'->'guided_training'='true'::jsonb then
  d:=d || '{"guided_training":true}'::jsonb;
 end if;
 select * into old from public.strider_activity_details$body$);
 if original=updated then raise exception 'Unexpected activity details body'; end if;
 execute updated;
end;
$$;

create index strider_walk_ranking_date on public.strider_activity_details(recorded_at)
 where details->>'activity_type'='walk';

create function public.strider_ranking_activities(p_start timestamptz,p_activity text)
returns table(user_id uuid, recorded_at timestamptz, km numeric, seconds integer)
language sql stable set search_path='' as $$
 with candidates as (
  select r.user_id,r.id,r.recorded_at,r.distancia_km km,r.segundos_totais seconds,a.details,'run' sport,
   r.watch_platform is not null imported_from_watch
  from public.strider_runs r
  left join public.strider_activity_details a on a.user_id=r.user_id and a.run_id=r.id
  where p_activity in ('all','run') and r.recorded_at between p_start and now()
   and coalesce(a.details->>'activity_type','run')='run'
  union all
  select a.user_id,a.run_id,a.recorded_at,a.km,a.seconds,a.details,'walk',false
  from public.strider_activity_details a
  where p_activity in ('all','walk') and a.recorded_at between p_start and now()
   and a.details->>'activity_type'='walk' and a.km*3600 <= a.seconds::numeric*15
 )
 select c.user_id,c.recorded_at,c.km,c.seconds from candidates c
 -- A validated watch import starts private for sharing, independently of ranking.
 where (c.imported_from_watch or (c.details->>'visibility') is distinct from 'private')
  and not exists(select from public.strider_hidden_runs h where h.user_id=c.user_id and h.run_id=c.id)
  and (c.sport='walk' or (
   (c.details->'guided_training') is distinct from 'true'::jsonb
   and not exists(select from public.strider_training_plans t
    where t.user_id=c.user_id
     and (t.payload->'sessions') @> jsonb_build_array(jsonb_build_object('run_id',c.id))
   )
  ));
$$;
revoke all on function public.strider_ranking_activities(timestamptz,text) from public,anon,authenticated;

create function public.strider_ranking_by_activity(
 p_scope text,p_period text,p_metric text,p_activity text
) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if coalesce(p_scope,'') not in ('global','following','pro')
  or coalesce(p_period,'') not in ('day','week','month','all')
  or coalesce(p_metric,'') not in ('distance','time','runs')
  or coalesce(p_activity,'') not in ('all','run','walk') then
  raise exception 'Invalid ranking' using errcode='22023';
 end if;
 with totals as (
  select p.user_id,p.nome name,p.avatar,p.moldura_equipada frame,p.prestige,
   sum(a.km) km,sum(a.seconds) seconds,count(*) runs
  from public.strider_ranking_activities(public.strider_period_start(p_period),p_activity) a
  join public.strider_profiles p on p.user_id=a.user_id
  where (p_scope='global'
   or (p_scope='following' and (p.user_id=auth.uid() or public.strider_is_following(auth.uid(),p.user_id)))
   or (p_scope='pro' and public.strider_effective_plan(p.user_id)<>'basic'))
   and not public.strider_is_blocked(auth.uid(),p.user_id)
  group by p.user_id
 ), ranked as (
  select *,row_number() over(order by
   case when p_metric='distance' then km when p_metric='time' then seconds else runs end desc,
   user_id) position,user_id=auth.uid() is_me
  from totals
 )
 select jsonb_build_object(
  'items',coalesce((select jsonb_agg(to_jsonb(r) order by position) from ranked r where position<=10),'[]'::jsonb),
  'me',(select to_jsonb(r) from ranked r where user_id=auth.uid())
 ) into result;
 return result;
end;
$$;
revoke all on function public.strider_ranking_by_activity(text,text,text,text) from public,anon;
grant execute on function public.strider_ranking_by_activity(text,text,text,text) to authenticated;

create function public.strider_clans_ranking_by_activity(
 p_period text,p_metric text,p_activity text,p_offset integer
) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if coalesce(p_period,'') not in ('day','week','month','all')
  or coalesce(p_metric,'') not in ('distance','time','runs')
  or coalesce(p_activity,'') not in ('all','run','walk')
  or p_offset is null or p_offset<0 then
  raise exception 'Invalid clan ranking' using errcode='22023';
 end if;
 with activities as (
  select * from public.strider_ranking_activities(public.strider_period_start(p_period),p_activity)
 ), totals as (
  select c.id,c.name,c.photo_path,c.frame,c.equipped_clan_frame,c.owner_id,
   coalesce(sum(a.km),0) km,coalesce(sum(a.seconds),0) seconds,count(a.user_id) runs
  from public.strider_clans c
  left join public.strider_clan_members m on m.clan_id=c.id
  left join activities a on a.user_id=m.user_id and a.recorded_at>=m.joined_at
  where not public.strider_is_blocked(auth.uid(),c.owner_id)
  group by c.id
 ), ranked as (
  select *,row_number() over(order by
   case when p_metric='distance' then km when p_metric='time' then seconds else runs end desc,
   lower(name),id) position from totals
 ), windowed as (
  select * from ranked order by position offset p_offset limit 26
 ), page as (
  select to_jsonb(w)||public.strider_clan_capacity(w.id)
   ||jsonb_build_object('owner_name',p.nome) item,w.position
  from windowed w left join public.strider_profiles p on p.user_id=w.owner_id
  where w.position<=p_offset::bigint+25
 )
 select jsonb_build_object(
  'items',coalesce((select jsonb_agg(item order by position) from page),'[]'::jsonb),
  'next_offset',case when (select count(*) from windowed)=26 then p_offset::bigint+25 end
 ) into result;
 return result;
end;
$$;
revoke all on function public.strider_clans_ranking_by_activity(text,text,text,integer) from public,anon;
grant execute on function public.strider_clans_ranking_by_activity(text,text,text,integer) to authenticated;

notify pgrst,'reload schema';
commit;

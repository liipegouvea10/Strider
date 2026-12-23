begin;

create table public.strider_challenges (
 id uuid primary key default gen_random_uuid(),
 title text not null,
 description text not null,
 metric text not null check (metric in ('distance','time','activities','days')),
 goal numeric not null check (goal>0),
 cadence text not null check (cadence in ('week','month')),
 sports text[] not null check (cardinality(sports)>0),
 starts_at timestamptz not null,
 ends_at timestamptz not null check (ends_at>starts_at)
);

create table public.strider_challenge_members (
 challenge_id uuid references public.strider_challenges on delete cascade,
 user_id uuid references auth.users on delete cascade,
 joined_at timestamptz not null default now(),
 left_at timestamptz,
 earned_at timestamptz,
 primary key (challenge_id,user_id)
);
create index strider_challenge_member_user on public.strider_challenge_members(user_id);
alter table public.strider_challenges enable row level security;
alter table public.strider_challenge_members enable row level security;
revoke all on public.strider_challenges,public.strider_challenge_members from public,anon,authenticated;

create function public.strider_challenge_totals(p_id uuid,p_user uuid,p_public boolean)
returns table(user_id uuid,km numeric,seconds bigint,activities bigint,days bigint)
language sql stable set search_path='' as $$
 with candidates as (
  select m.user_id,a.run_id,a.recorded_at,a.km,
   case when a.details->>'moving_seconds' ~ '^[0-9]{1,6}$'
    then least((a.details->>'moving_seconds')::int,a.seconds) else a.seconds end seconds,
   coalesce(a.details->>'activity_type','run') sport,a.details->>'visibility' visibility
  from public.strider_challenge_members m
  join public.strider_challenges c on c.id=m.challenge_id
  join public.strider_activity_details a on a.user_id=m.user_id
   and a.recorded_at>=greatest(m.joined_at,c.starts_at) and a.recorded_at<c.ends_at
  where c.id=p_id and (p_user is null or m.user_id=p_user) and m.left_at is null
  union all
  select m.user_id,r.id,r.recorded_at,r.distancia_km,r.segundos_totais,'run',null
  from public.strider_challenge_members m
  join public.strider_challenges c on c.id=m.challenge_id
  join public.strider_runs r on r.user_id=m.user_id
   and r.recorded_at>=greatest(m.joined_at,c.starts_at) and r.recorded_at<c.ends_at
  where c.id=p_id and (p_user is null or m.user_id=p_user) and m.left_at is null
   and not exists(select from public.strider_activity_details a where a.user_id=r.user_id and a.run_id=r.id)
 )
 select a.user_id,sum(a.km),sum(a.seconds),count(*),
  count(distinct (a.recorded_at at time zone 'America/Sao_Paulo')::date)
 from candidates a
 join public.strider_challenges c on c.id=p_id
 where a.recorded_at<=now() and a.km>0 and a.seconds>0 and a.sport=any(c.sports)
  and not exists(select from public.strider_hidden_runs h where h.user_id=a.user_id and h.run_id=a.run_id)
  and (not p_public or (
   a.visibility is distinct from 'private' and exists(
    select from public.strider_posts p where p.user_id=a.user_id and p.visibility='public'
     and p.post_type='activity' and (p.run_id=a.run_id or p.activity_id=a.run_id)
   )
  ))
 group by a.user_id;
$$;

create function public.strider_challenge_value(metric text,km numeric,seconds bigint,activities bigint,days bigint)
returns numeric language sql immutable set search_path='' as $$
 select case metric when 'distance' then km when 'time' then seconds when 'activities' then activities when 'days' then days end;
$$;

create function public.strider_challenge_award(p_user uuid)
returns void language sql set search_path='' as $$
 update public.strider_challenge_members m set earned_at=now()
 from public.strider_challenges c
 cross join lateral public.strider_challenge_totals(c.id,p_user,false) t
 where c.id=m.challenge_id and m.user_id=p_user and m.left_at is null and m.earned_at is null
 and public.strider_challenge_value(c.metric,t.km,t.seconds,t.activities,t.days)>=c.goal;
$$;

create function public.strider_challenge_award_activity()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 if exists (select from public.strider_challenge_members m
  where m.user_id=new.user_id and m.left_at is null and m.earned_at is null) then
  perform public.strider_challenge_award(new.user_id);
 end if;
 return new;
end $$;
create trigger strider_challenge_activity_award after insert or update on public.strider_activity_details
 for each row execute function public.strider_challenge_award_activity();
create trigger strider_challenge_run_award after insert or update on public.strider_runs
 for each row execute function public.strider_challenge_award_activity();

create function public.strider_challenges_list()
returns jsonb language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() then raise exception 'Authentication required'; end if;
 perform public.strider_challenge_award(auth.uid());
 return coalesce((
  select jsonb_agg(to_jsonb(c)||jsonb_build_object(
   'joined',m.user_id is not null and m.left_at is null,'earned_at',m.earned_at,
   'progress',coalesce(public.strider_challenge_value(c.metric,t.km,t.seconds,t.activities,t.days),0)
  ) order by c.ends_at,c.title)
  from public.strider_challenges c
  left join public.strider_challenge_members m on m.challenge_id=c.id and m.user_id=auth.uid()
  left join lateral public.strider_challenge_totals(c.id,auth.uid(),false) t on m.left_at is null and m.user_id is not null
  where c.ends_at>now() or (m.user_id is not null and (m.left_at is null or m.earned_at is not null))
 ),'[]'::jsonb);
end $$;

create function public.strider_challenge_membership(p_id uuid,p_join boolean)
returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if p_join then
  if not exists(select from public.strider_challenges where id=p_id and ends_at>now()) then
   raise exception 'Challenge finished or missing';
  end if;
  insert into public.strider_challenge_members(challenge_id,user_id) values(p_id,auth.uid())
  on conflict (challenge_id,user_id) do update set joined_at=now(),left_at=null
  where strider_challenge_members.left_at is not null;
 else
  update public.strider_challenge_members set left_at=now()
  where challenge_id=p_id and user_id=auth.uid() and left_at is null;
 end if;
end $$;

create function public.strider_challenge_detail(p_id uuid,p_following boolean)
returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 if not public.strider_account_active() then raise exception 'Authentication required'; end if;
 perform public.strider_challenge_award(auth.uid());
 select to_jsonb(c)||jsonb_build_object(
  'joined',m.user_id is not null and m.left_at is null,'earned_at',m.earned_at,
  'progress',coalesce(public.strider_challenge_value(c.metric,t.km,t.seconds,t.activities,t.days),0),
  'km',coalesce(t.km,0),'seconds',coalesce(t.seconds,0),
  'activities',coalesce(t.activities,0),'days',coalesce(t.days,0)
 )
 into result
 from public.strider_challenges c
 left join public.strider_challenge_members m on m.challenge_id=c.id and m.user_id=auth.uid()
 left join lateral public.strider_challenge_totals(c.id,auth.uid(),false) t on m.user_id is not null and m.left_at is null
 where c.id=p_id;
 if result is null then return null; end if;
 return result||(
  with totals as (
   select p.user_id,p.nome,p.avatar,
    public.strider_challenge_value(result->>'metric',t.km,t.seconds,t.activities,t.days) score
   from public.strider_challenge_totals(p_id,null,true) t
   join public.strider_profiles p on p.user_id=t.user_id
   where not public.strider_is_blocked(auth.uid(),p.user_id)
    and (not coalesce(p_following,false) or p.user_id=auth.uid() or public.strider_is_following(auth.uid(),p.user_id))
  ), ranked as (
   select *,row_number() over(order by score desc,user_id) position
   from totals
  )
  select jsonb_build_object('ranking',coalesce(jsonb_agg(to_jsonb(r) order by r.position),'[]'::jsonb))
  from ranked r where r.position<=10 or r.user_id=auth.uid()
 );
end $$;

revoke all on function public.strider_challenge_totals(uuid,uuid,boolean),
 public.strider_challenge_value(text,numeric,bigint,bigint,bigint),public.strider_challenge_award(uuid),
 public.strider_challenge_award_activity() from public,anon,authenticated;
revoke all on function public.strider_challenges_list(),public.strider_challenge_membership(uuid,boolean),
 public.strider_challenge_detail(uuid,boolean) from public,anon;
grant execute on function public.strider_challenges_list(),public.strider_challenge_membership(uuid,boolean),
 public.strider_challenge_detail(uuid,boolean) to authenticated;

-- The pilot starts with the next complete week and month in Brasília.
with calendar as (
 select date_trunc('week',now() at time zone 'America/Sao_Paulo')+interval '1 week' week_start,
  date_trunc('month',now() at time zone 'America/Sao_Paulo')+interval '1 month' month_start
)
insert into public.strider_challenges(title,description,metric,goal,cadence,sports,starts_at,ends_at)
select v.title,v.description,v.metric,v.goal,v.cadence,v.sports,
 v.starts at time zone 'America/Sao_Paulo',v.ends at time zone 'America/Sao_Paulo'
from calendar cross join lateral (values
 ('5 km na semana','Some 5 km em Corrida livre. Você pode correr, caminhar ou alternar.','distance',5,'week',array['run'],week_start,week_start+interval '1 week'),
 ('400 minutos no mês','Some 400 minutos nas modalidades do desafio.','time',24000,'month',array['run','cycle'],month_start,month_start+interval '1 month'),
 ('10 atividades no mês','Complete 10 atividades nas modalidades do desafio.','activities',10,'month',array['run','cycle'],month_start,month_start+interval '1 month')
) v(title,description,metric,goal,cadence,sports,starts,ends);
notify pgrst,'reload schema';
commit;

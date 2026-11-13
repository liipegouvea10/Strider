-- Post-run details: owner-only notes, unscored cycling, explicit publication.
begin;
create table public.strider_activity_details (
 user_id uuid not null references public.strider_profiles(user_id) on delete cascade,
 run_id text not null check(length(run_id) between 1 and 80),
 details jsonb not null, km numeric not null check(km>0 and km<1000),
 seconds integer not null check(seconds>0 and seconds<=604800),
 route jsonb not null check(jsonb_typeof(route)='array' and jsonb_array_length(route)<=100000),
 recorded_at timestamptz not null, primary key(user_id,run_id)
);
alter table public.strider_activity_details enable row level security;
revoke all on public.strider_activity_details from public,anon,authenticated;
grant select on public.strider_activity_details to authenticated;
create policy activity_owner_read on public.strider_activity_details for select to authenticated using(user_id=auth.uid());
alter table public.strider_posts alter column run_id drop not null;
alter table public.strider_posts add column activity_id text;
alter table public.strider_posts add constraint post_activity_fk foreign key(user_id,activity_id) references public.strider_activity_details(user_id,run_id) on delete cascade;
alter table public.strider_posts add constraint post_one_activity check((run_id is null) <> (activity_id is null));
create unique index post_activity_once on public.strider_posts(user_id,activity_id) where activity_id is not null;
alter table public.strider_posts drop constraint strider_posts_visibility_check;
alter table public.strider_posts add constraint strider_posts_visibility_check check(visibility in('public','friends','clan'));
create or replace function public.strider_can_view_post(p_id uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select public.strider_account_active() and exists(select 1 from public.strider_posts p where p.id=p_id and
 (p.user_id=auth.uid() or p.visibility='public' or (p.visibility='friends' and public.strider_are_friends(p.user_id,auth.uid()))
 or (p.visibility='clan' and exists(select 1 from public.strider_clan_members a join public.strider_clan_members b using(clan_id)
 where a.user_id=p.user_id and b.user_id=auth.uid()))));
$$;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('strider-activities','strider-activities',false,52428800,array['image/jpeg','image/png','image/webp','image/heic','image/heif','video/mp4','video/quicktime','video/webm']) on conflict(id) do nothing;
create policy activity_media_insert on storage.objects for insert to authenticated with check(bucket_id='strider-activities' and (storage.foldername(name))[1]=auth.uid()::text and public.strider_account_active());
create policy activity_media_read on storage.objects for select to authenticated using(bucket_id='strider-activities' and ((storage.foldername(name))[1]=auth.uid()::text or exists(select 1 from public.strider_posts p where public.strider_can_view_post(p.id) and exists(select 1 from public.strider_activity_details a where a.user_id=p.user_id and a.run_id=coalesce(p.run_id,p.activity_id) and a.details->'media' @> jsonb_build_array(jsonb_build_object('storage',name))))));
-- A definer helper avoids owner-only table RLS preventing authorized feed media reads.
create function public.strider_can_view_activity_media(p_name text) returns boolean language sql stable security definer set search_path='' as $$
 select public.strider_account_active() and exists(select 1 from public.strider_activity_details a join public.strider_posts p on p.user_id=a.user_id and coalesce(p.run_id,p.activity_id)=a.run_id where public.strider_can_view_post(p.id) and a.details->'media' @> jsonb_build_array(jsonb_build_object('storage',p_name)));
$$;
drop policy activity_media_read on storage.objects;
create policy activity_media_read on storage.objects for select to authenticated using(bucket_id='strider-activities' and ((storage.foldername(name))[1]=auth.uid()::text or public.strider_can_view_activity_media(name)));
create policy activity_media_delete on storage.objects for delete to authenticated using(bucket_id='strider-activities' and (storage.foldername(name))[1]=auth.uid()::text);
create function public.strider_save_activity_details(p_expected_user uuid,p_run text,p_data jsonb) returns void
language plpgsql security definer set search_path='' as $$
declare d jsonb:=p_data->'details'; v_type text:=d->>'activity_type'; v_visibility text; m jsonb; r public.strider_runs; old public.strider_activity_details;
begin
 if auth.uid() is null or auth.uid() is distinct from p_expected_user or not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if p_run is null or length(p_run) not between 1 and 80 or v_type is null or v_type not in('run','walk','cycle')
 or coalesce(length(btrim(d->>'title')),0) not between 1 and 100 or coalesce(length(d->>'description'),0)>1000
 or coalesce(length(d->>'private_notes'),0)>2000 or coalesce(d->>'visibility','') not in('public','clan','private')
 or jsonb_typeof(d->'muted') is distinct from 'boolean' or jsonb_typeof(d->'media') is distinct from 'array'
 or jsonb_array_length(d->'media')>4 or coalesce(d->>'tag','') not in('Treino leve','Longão','Intervalado','Corrida de Clã')
 or coalesce(d->>'effort','') not in('Fácil','Moderado','Difícil','Épico') then raise exception 'Invalid activity' using errcode='22023'; end if;
 -- Whitelist fields: local filesystem paths are never transmitted or published.
 d:=jsonb_build_object('title',d->>'title','description',coalesce(d->>'description',''),'private_notes',coalesce(d->>'private_notes',''),
 'activity_type',v_type,'tag',d->>'tag','effort',d->>'effort','visibility',d->>'visibility','muted',(d->>'muted')::boolean,'media',d->'media');
 for m in select value from jsonb_array_elements(d->'media') loop
  if coalesce(m->>'kind','') not in('photo','video') or not exists(select 1 from storage.objects o where o.bucket_id='strider-activities' and o.name=m->>'storage' and (storage.foldername(o.name))[1]=auth.uid()::text) then raise exception 'Invalid activity media' using errcode='22023'; end if;
 end loop;
 d:=jsonb_set(d,'{media}',coalesce((select jsonb_agg(jsonb_build_object('storage',value->>'storage','kind',value->>'kind')) from jsonb_array_elements(d->'media')),'[]'::jsonb));
 select * into old from public.strider_activity_details where user_id=auth.uid() and run_id=p_run for update;
 if found then if old.details is distinct from d then raise exception 'Activity already saved' using errcode='22023'; end if; return; end if;
 if v_type<>'cycle' then
  select * into r from public.strider_runs where user_id=auth.uid() and id=p_run;
  if not found then raise exception 'Sync run first'; end if;
  insert into public.strider_activity_details values(auth.uid(),p_run,d,r.distancia_km,r.segundos_totais,r.rota,r.recorded_at);
 else
  -- Never insert cycling into the rewarded runs table.
  insert into public.strider_activity_details values(auth.uid(),p_run,d,(p_data->>'km')::numeric,(p_data->>'seconds')::integer,p_data->'route',(p_data->>'recorded_at')::timestamptz);
 end if;
 v_visibility:=case when (d->>'muted')::boolean then 'private' else d->>'visibility' end;
 if v_visibility<>'private' then
  insert into public.strider_posts(id,user_id,run_id,activity_id,caption,visibility,share_route)
  values(gen_random_uuid(),auth.uid(),case when v_type<>'cycle' then p_run end,case when v_type='cycle' then p_run end,
  left((d->>'title')||case when d->>'description'<>'' then E'\n'||(d->>'description') else '' end,1000),v_visibility,true);
 end if;
end; $$;
revoke all on function public.strider_save_activity_details(uuid,text,jsonb),public.strider_can_view_activity_media(text) from public,anon;
grant execute on function public.strider_save_activity_details(uuid,text,jsonb),public.strider_can_view_activity_media(text) to authenticated;
create or replace function public.strider_feed(p_filter text default 'community',p_region text default '',p_cursor jsonb default null) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if p_filter not in('community','friends') or length(p_region)>80 then raise exception 'Invalid filter'; end if;
 with ranked as (
 select p.*,case when btrim(p_region)<>'' and lower(p.region)=lower(btrim(p_region)) then 1 else 0 end rank
 from public.strider_posts p where public.strider_can_view_post(p.id)
 and (p_filter='community' or public.strider_are_friends(p.user_id,auth.uid()))
 ), limited as (
 select * from ranked where p_cursor is null or (rank,created_at,id)<
 ((p_cursor->>'rank')::integer,(p_cursor->>'created_at')::timestamptz,(p_cursor->>'id')::uuid)
 order by rank desc,created_at desc,id desc limit 21
 ), page as (select * from limited order by rank desc,created_at desc,id desc limit 20),
 details as (
 select p.id,p.user_id,p.caption,p.photo_path,p.visibility,p.region,p.created_at,p.rank,
 u.nome as name,u.avatar,u.prestige,u.moldura_equipada as frame,coalesce(r.distancia_km,a.km) as km,coalesce(r.segundos_totais,a.seconds) as seconds,
 a.details->>'activity_type' as activity_type,coalesce(a.details->'media','[]'::jsonb) as media,
 case when p.share_route then public.strider_feed_route(coalesce(r.rota,a.route)) else '[]'::jsonb end route,
 (select count(*) from public.strider_post_likes l where l.post_id=p.id) likes,
 exists(select 1 from public.strider_post_likes l where l.post_id=p.id and l.user_id=auth.uid()) liked,
 (select count(*) from public.strider_post_comments c where c.post_id=p.id) comments
 from page p join public.strider_profiles u on u.user_id=p.user_id
 left join public.strider_runs r on r.user_id=p.user_id and r.id=p.run_id
 left join public.strider_activity_details a on a.user_id=p.user_id and a.run_id=coalesce(p.run_id,p.activity_id)
 ) select jsonb_build_object('items',coalesce((select jsonb_agg(to_jsonb(details)-'rank' order by rank desc,created_at desc,id desc) from details),'[]'::jsonb),
 'next_cursor',case when (select count(*) from limited)>20 then
 (select jsonb_build_object('rank',rank,'created_at',created_at,'id',id) from page order by rank,created_at,id limit 1) else null end) into result;
 return result;
end; $$;



do $$declare u uuid:=gen_random_uuid(); outsider uuid:=gen_random_uuid(); teammate uuid:=gen_random_uuid(); clan uuid:=gen_random_uuid(); post uuid; d jsonb; f jsonb; n integer;
begin
 insert into auth.users(id) values(u),(outsider),(teammate);
 insert into public.strider_profiles(user_id) values(u),(outsider),(teammate);
 insert into public.strider_clans(id,owner_id,name) values(clan,u,'Teste transacional');
 insert into public.strider_clan_members(clan_id,user_id) values(clan,u),(clan,teammate);
 perform set_config('request.jwt.claim.sub',u::text,true);
 d:=jsonb_build_object('title','Pedalada de teste','description','Legenda pública','private_notes','SEGREDO PRIVADO','activity_type','cycle','tag','Treino leve','effort','Moderado','visibility','clan','muted',false,'media','[]'::jsonb);
 perform public.strider_save_activity_details(u,'cycle-test',jsonb_build_object('details',d,'km',10,'seconds',1800,'route','[]'::jsonb,'recorded_at',now()));
 perform public.strider_save_activity_details(u,'cycle-test',jsonb_build_object('details',d,'km',10,'seconds',1800,'route','[]'::jsonb,'recorded_at',now()));
 select id into post from public.strider_posts where user_id=u;
 if post is null or (select count(*) from public.strider_posts where user_id=u)<>1 then raise exception 'Publication not idempotent'; end if;
 if exists(select 1 from public.strider_runs where user_id=u) or exists(select 1 from public.strider_profiles where user_id=u and (moedas<>0 or xp<>0 or km_total<>0)) then raise exception 'Cycling rewarded'; end if;
 perform set_config('request.jwt.claim.sub',outsider::text,true);
 if public.strider_can_view_post(post) then raise exception 'Clan privacy failed'; end if;
 execute 'set local role authenticated';
 select count(*) into n from public.strider_activity_details where user_id=u;
 if n<>0 then raise exception 'Private notes exposed'; end if;
 execute 'reset role';
 perform set_config('request.jwt.claim.sub',teammate::text,true);
 if not public.strider_can_view_post(post) then raise exception 'Teammate cannot view'; end if;
 f:=public.strider_feed('community','',null);
 if f::text like '%SEGREDO PRIVADO%' or jsonb_array_length(f->'items')=0 then raise exception 'Feed privacy failed'; end if;
 perform set_config('request.jwt.claim.sub',u::text,true);
 d:=jsonb_set(d,'{muted}','true');
 perform public.strider_save_activity_details(u,'muted-test',jsonb_build_object('details',d,'km',10,'seconds',1800,'route','[]'::jsonb,'recorded_at',now()));
 if exists(select 1 from public.strider_posts where user_id=u and activity_id='muted-test') then raise exception 'Muted activity published'; end if;
end;$$;
select 'PASS: notas privadas isoladas; clãs restritos; ciclismo sem recompensas; publicação idempotente; silêncio respeitado' as resultado;

rollback;

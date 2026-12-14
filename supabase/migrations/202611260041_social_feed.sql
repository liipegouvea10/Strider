begin;
set local lock_timeout='15s';
alter table public.strider_posts add column post_type text not null default 'activity' check(post_type in('activity','social'));
alter table public.strider_posts add column social_media jsonb not null default '[]' check(jsonb_typeof(social_media)='array' and jsonb_array_length(social_media)<=1);
alter table public.strider_posts drop constraint post_one_activity;
alter table public.strider_posts add constraint post_one_activity check(
 (post_type='activity' and ((run_id is null)<>(activity_id is null))) or
 (post_type='social' and run_id is null and activity_id is null));
alter table public.strider_posts drop constraint strider_posts_caption_check;
alter table public.strider_posts add constraint strider_posts_caption_check check(length(caption)<=3000);
create table public.strider_blocks(
 blocker uuid references public.strider_profiles(user_id) on delete cascade,
 blocked uuid references public.strider_profiles(user_id) on delete cascade,
 created_at timestamptz not null default now(),primary key(blocker,blocked),check(blocker<>blocked));
alter table public.strider_blocks enable row level security;
revoke all on public.strider_blocks from public,anon,authenticated;
grant select on public.strider_blocks to authenticated;
create policy blocks_owner on public.strider_blocks for select to authenticated using(blocker=auth.uid());
create function public.strider_is_blocked(a uuid,b uuid) returns boolean language sql stable security definer set search_path='' as $$
 select (auth.uid()=a or auth.uid()=b) and exists(select from public.strider_blocks where (blocker=a and blocked=b) or (blocker=b and blocked=a));
$$;
revoke all on function public.strider_is_blocked(uuid,uuid) from public,anon;
grant execute on function public.strider_is_blocked(uuid,uuid) to authenticated;
create function public.strider_block_user(p_target uuid,p_block boolean default true) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() or p_target=auth.uid() or p_target is null or p_block is null then raise exception 'Invalid block';end if;
 if p_block then
  insert into public.strider_blocks values(auth.uid(),p_target,now()) on conflict do nothing;
  delete from public.strider_follows where (follower=auth.uid() and followed=p_target) or (follower=p_target and followed=auth.uid());
  delete from public.strider_social_invites where (sender=auth.uid() and recipient=p_target) or (sender=p_target and recipient=auth.uid());
 else delete from public.strider_blocks where blocker=auth.uid() and blocked=p_target;end if;
end $$;
create or replace function public.strider_can_view_post(p_id uuid) returns boolean language sql stable security definer set search_path='' as $$
 select public.strider_account_active() and exists(select from public.strider_posts p where p.id=p_id
 and not public.strider_is_blocked(auth.uid(),p.user_id) and
 (p.user_id=auth.uid() or p.visibility='public' or (p.visibility='friends' and public.strider_are_friends(p.user_id,auth.uid()))
 or (p.visibility='clan' and exists(select from public.strider_clan_members a join public.strider_clan_members b using(clan_id) where a.user_id=p.user_id and b.user_id=auth.uid()))));
$$;
create table public.strider_post_reports(
 id uuid primary key default gen_random_uuid(),post_id uuid not null references public.strider_posts(id) on delete cascade,
 reporter uuid not null references public.strider_profiles(user_id) on delete cascade,
 reason text not null check(length(reason) between 1 and 500),status text not null default 'pending' check(status in('pending','reviewed','dismissed')),
 created_at timestamptz not null default now(),unique(post_id,reporter));
alter table public.strider_post_reports enable row level security;
revoke all on public.strider_post_reports from public,anon,authenticated;
grant all on public.strider_post_reports to service_role;
create function public.strider_report_post(p_post uuid,p_reason text) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_can_view_post(p_post) or p_reason is null or length(btrim(p_reason)) not between 1 and 500 then raise exception 'Invalid report';end if;
 if (select count(*) from public.strider_post_reports where reporter=auth.uid() and created_at>now()-interval '1 day')>=30 then raise exception 'Report limit reached';end if;
 insert into public.strider_post_reports(post_id,reporter,reason) values(p_post,auth.uid(),btrim(p_reason)) on conflict(post_id,reporter) do nothing;
end $$;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('strider-social','strider-social',false,20971520,array['image/png','image/jpeg','image/webp','video/mp4']) on conflict(id) do nothing;
create function public.strider_can_view_social_media(p_name text) returns boolean language sql stable security definer set search_path='' as $$
 select public.strider_account_active() and exists(select from public.strider_posts p where p.post_type='social' and public.strider_can_view_post(p.id) and p.social_media @> jsonb_build_array(jsonb_build_object('storage',p_name)));
$$;
revoke all on function public.strider_can_view_social_media(text) from public,anon;
grant execute on function public.strider_can_view_social_media(text) to authenticated;
create policy social_media_insert on storage.objects for insert to authenticated with check(bucket_id='strider-social' and public.strider_account_active() and (storage.foldername(name))[1]=auth.uid()::text);
create policy social_media_read on storage.objects for select to authenticated using(bucket_id='strider-social' and public.strider_account_active() and ((storage.foldername(name))[1]=auth.uid()::text or public.strider_can_view_social_media(name)));
create policy social_media_delete on storage.objects for delete to authenticated using(bucket_id='strider-social' and public.strider_account_active() and (storage.foldername(name))[1]=auth.uid()::text);
create function public.strider_publish_social(p_expected_user uuid,p_id uuid,p_caption text,p_media jsonb default '[]') returns void language plpgsql security definer set search_path='' as $$
declare old public.strider_posts;m jsonb;sanitized jsonb:='[]';
begin
 if auth.uid() is distinct from p_expected_user or not public.strider_account_active() then raise exception 'Authentication required';end if;
 if p_caption is null or length(p_caption)>3000 or jsonb_typeof(p_media) is distinct from 'array' or jsonb_array_length(p_media)>1 or (length(btrim(p_caption))=0 and jsonb_array_length(p_media)=0) then raise exception 'Invalid post';end if;
 perform public.strider_ensure_profile();
 perform 1 from public.strider_profiles where user_id=auth.uid() for update;
 for m in select value from jsonb_array_elements(p_media) loop
  if coalesce(m->>'kind','') not in('photo','video') or not exists(select from storage.objects o where bucket_id='strider-social' and o.name=m->>'storage' and (storage.foldername(o.name))[1]=auth.uid()::text
   and ((m->>'kind'='photo' and metadata->>'mimetype' in('image/png','image/jpeg','image/webp')) or (m->>'kind'='video' and metadata->>'mimetype'='video/mp4'))) then raise exception 'Invalid social media';end if;
  if m->>'kind'='video' and (jsonb_typeof(m->'duration') is distinct from 'number' or (m->>'duration')::numeric not between 0.1 and 60.1) then raise exception 'Video exceeds 60 seconds';end if;
  sanitized:=jsonb_build_array(jsonb_build_object('kind',m->>'kind','storage',m->>'storage') || case when m->>'kind'='video' then jsonb_build_object('duration',m->'duration') else '{}'::jsonb end);
 end loop;
 select * into old from public.strider_posts where id=p_id;
 if found then
  if old.user_id<>auth.uid() or old.post_type<>'social' or old.caption<>btrim(p_caption) or old.social_media<>sanitized then raise exception 'Conflicting publication';end if;return;
 end if;
 if (select count(*) from public.strider_posts where user_id=auth.uid() and post_type='social' and created_at>now()-interval '1 hour')>=20 then raise exception 'Publication limit reached';end if;
 insert into public.strider_posts(id,user_id,caption,visibility,post_type,social_media) values(p_id,auth.uid(),btrim(p_caption),'public','social',sanitized);
end $$;
create or replace function public.strider_feed(p_filter text default 'community',p_region text default '',p_cursor jsonb default null) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 if p_filter not in('community','explore','following','friends') then raise exception 'Invalid filter';end if;
 with limited as(select p.* from public.strider_posts p where public.strider_can_view_post(p.id)
 and (case when p_filter in('community','explore') then p.visibility='public' else p.user_id=auth.uid() or public.strider_is_following(auth.uid(),p.user_id) end)
 and (p_cursor is null or (p.created_at,p.id)<((p_cursor->>'created_at')::timestamptz,(p_cursor->>'id')::uuid))
 order by created_at desc,id desc limit 21),page as(select * from limited order by created_at desc,id desc limit 20),
 details as(select p.id,p.user_id,p.post_type,p.caption,p.photo_path,p.visibility,p.region,p.created_at,0 as rank,
 u.nome name,u.avatar,u.prestige,u.moldura_equipada frame,public.strider_is_following(auth.uid(),p.user_id) following,
 coalesce(r.distancia_km,a.km) km,coalesce(r.segundos_totais,a.seconds) seconds,a.details->>'activity_type' activity_type,
 a.details->'splits' splits,a.details->'pace_series' pace_series,a.details->'kcal' as kcal,
 case when p.post_type='social' then p.social_media else coalesce(a.details->'media','[]') end media,
 case when p.post_type='social' then 'strider-social' else 'strider-activities' end media_bucket,
 case when p.share_route then public.strider_feed_route(coalesce(r.rota,a.route)) else '[]'::jsonb end route,
 (select count(*) from public.strider_post_likes l where l.post_id=p.id and not public.strider_is_blocked(auth.uid(),l.user_id)) likes,
 exists(select from public.strider_post_likes l where l.post_id=p.id and l.user_id=auth.uid()) liked,
 (select count(*) from public.strider_post_comments c where c.post_id=p.id and not public.strider_is_blocked(auth.uid(),c.user_id)) comments
 from page p join public.strider_profiles u on u.user_id=p.user_id left join public.strider_runs r on r.user_id=p.user_id and r.id=p.run_id
 left join public.strider_activity_details a on a.user_id=p.user_id and a.run_id=coalesce(p.run_id,p.activity_id))
 select jsonb_build_object('items',coalesce((select jsonb_agg(to_jsonb(details)-'rank' order by created_at desc,id desc) from details),'[]'),
 'next_cursor',case when (select count(*) from limited)>20 then (select jsonb_build_object('rank',0,'created_at',created_at,'id',id) from page order by created_at,id limit 1) end) into result;
 return result;
end $$;
do $$declare d text;patched text;begin
 d:=pg_get_functiondef('public.strider_comments(uuid,jsonb)'::regprocedure);
 patched:=replace(d,'where c.post_id=p_post','where c.post_id=p_post and not public.strider_is_blocked(auth.uid(),c.user_id)');
 if patched=d then raise exception 'Unexpected comments function';end if;execute patched;
 d:=pg_get_functiondef('public.strider_public_runs(uuid,integer)'::regprocedure);
 patched:=replace(d,'where p.user_id=p_user','where p.post_type=''activity'' and p.user_id=p_user');
 if patched=d then raise exception 'Unexpected public activity history';end if;execute patched;
 d:=pg_get_functiondef('public.strider_social_event()'::regprocedure);
 execute replace(d,'if new.visibility=''public'' then','if new.visibility=''public'' and new.post_type=''activity'' then');
 d:=pg_get_functiondef('public.strider_like_post(uuid,uuid,boolean)'::regprocedure);
 execute replace(d,'where post_id=p_post)','where post_id=p_post and not public.strider_is_blocked(auth.uid(),user_id))');
end $$;
-- Leitura das tabelas também respeita visibilidade e bloqueios, não só a RPC.
drop policy strider_post_read on public.strider_posts;
drop policy strider_like_read on public.strider_post_likes;
drop policy strider_comment_read on public.strider_post_comments;
create policy feed_public_read on public.strider_posts for select to authenticated using(public.strider_can_view_post(id));
create policy feed_likes_read on public.strider_post_likes for select to authenticated using(public.strider_can_view_post(post_id) and not public.strider_is_blocked(auth.uid(),user_id));
create policy feed_comments_read on public.strider_post_comments for select to authenticated using(public.strider_can_view_post(post_id) and not public.strider_is_blocked(auth.uid(),user_id));
grant select on public.strider_posts,public.strider_post_likes,public.strider_post_comments to authenticated;
do $$declare f regprocedure;begin
 foreach f in array array['public.strider_publish_social(uuid,uuid,text,jsonb)'::regprocedure,'public.strider_report_post(uuid,text)'::regprocedure,'public.strider_block_user(uuid,boolean)'::regprocedure] loop
 execute format('revoke all on function %s from public,anon',f);execute format('grant execute on function %s to authenticated',f);end loop;
end $$;
alter publication supabase_realtime add table public.strider_posts,public.strider_post_likes,public.strider_post_comments,public.strider_blocks;
notify pgrst,'reload schema';
commit;

begin;
alter table public.strider_profiles add column social_region text not null default '' check(length(social_region)<=80);
create table public.strider_friendships (
 requester uuid not null references public.strider_profiles(user_id) on delete cascade,
 recipient uuid not null references public.strider_profiles(user_id) on delete cascade,
 status text not null default 'pending' check(status in ('pending','accepted')),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 primary key(requester,recipient),check(requester<>recipient)
);
create unique index strider_friend_pair on public.strider_friendships(least(requester,recipient),greatest(requester,recipient));
create index strider_friend_recipient on public.strider_friendships(recipient,status);
create function public.strider_are_friends(a uuid,b uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.strider_friendships where status='accepted'
 and least(requester,recipient)=least(a,b) and greatest(requester,recipient)=greatest(a,b));
$$;

alter table public.strider_media drop constraint strider_media_kind_check;
alter table public.strider_media add check(kind in ('avatar','clan','story','post'));
create table public.strider_posts (
 id uuid primary key, user_id uuid not null references public.strider_profiles(user_id) on delete cascade,
 run_id text not null,caption text not null default '' check(length(caption)<=1000),
 photo_path text references public.strider_media(path) on delete set null,
 visibility text not null check(visibility in ('public','friends')),
 region text not null default '' check(length(region)<=80),share_route boolean not null default false,
 created_at timestamptz not null default now(), unique(user_id,run_id),
 foreign key(user_id,run_id) references public.strider_runs(user_id,id) on delete cascade
);
create index strider_posts_recent on public.strider_posts(created_at desc,id desc);
create table public.strider_post_likes (
 post_id uuid not null references public.strider_posts(id) on delete cascade,
 user_id uuid not null references public.strider_profiles(user_id) on delete cascade,
 primary key(post_id,user_id)
);
create table public.strider_post_comments (
 id uuid primary key,post_id uuid not null references public.strider_posts(id) on delete cascade,
 user_id uuid not null references public.strider_profiles(user_id) on delete cascade,
 body text not null check(length(btrim(body)) between 1 and 500),created_at timestamptz not null default now()
);
create index strider_comments_recent on public.strider_post_comments(post_id,created_at desc,id desc);
create function public.strider_can_view_post(p_id uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select public.strider_account_active() and exists(select 1 from public.strider_posts p
 where p.id=p_id and (p.user_id=auth.uid() or p.visibility='public' or public.strider_are_friends(p.user_id,auth.uid())));
$$;
alter table public.strider_friendships enable row level security;
alter table public.strider_posts enable row level security;
alter table public.strider_post_likes enable row level security;
alter table public.strider_post_comments enable row level security;
revoke all on public.strider_friendships,public.strider_posts,public.strider_post_likes,public.strider_post_comments from public,anon,authenticated;
grant select on public.strider_friendships,public.strider_posts,public.strider_post_likes,public.strider_post_comments to authenticated;
create policy strider_friend_read on public.strider_friendships for select to authenticated using(auth.uid() in(requester,recipient));
create policy strider_post_read on public.strider_posts for select to authenticated using(public.strider_can_view_post(id));
create policy strider_like_read on public.strider_post_likes for select to authenticated using(public.strider_can_view_post(post_id));
create policy strider_comment_read on public.strider_post_comments for select to authenticated using(public.strider_can_view_post(post_id));

create function public.strider_friend_action(p_expected_user uuid,p_target uuid,p_action text) returns void
language plpgsql security definer set search_path='' as $$
declare f public.strider_friendships;
begin
 if auth.uid() is null or auth.uid() is distinct from p_expected_user or not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if p_target is null or p_target=auth.uid() then raise exception 'Invalid friend'; end if;
 perform public.strider_ensure_profile();
 if p_action='request' then
  insert into public.strider_friendships(requester,recipient) values(auth.uid(),p_target) on conflict do nothing;
  return;
 end if;
 select * into f from public.strider_friendships where least(requester,recipient)=least(auth.uid(),p_target)
 and greatest(requester,recipient)=greatest(auth.uid(),p_target) for update;
 if not found then return; end if;
 if p_action='accept' and f.recipient=auth.uid() and f.status='pending' then
  update public.strider_friendships set status='accepted',updated_at=now() where requester=f.requester and recipient=f.recipient;
 elsif (p_action='reject' and f.recipient=auth.uid() and f.status='pending')
 or (p_action='cancel' and f.requester=auth.uid() and f.status='pending')
 or (p_action='remove' and f.status='accepted') then
  delete from public.strider_friendships where requester=f.requester and recipient=f.recipient;
 elsif p_action='accept' and f.status='accepted' then return;
 else raise exception 'Invalid friend action'; end if;
end; $$;

create function public.strider_people(p_query text default '',p_offset integer default 0) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare result jsonb; q text:=btrim(coalesce(p_query,''));
begin
 if not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if length(q)>80 or (q<>'' and length(q)<2) or p_offset<0 or p_offset>100000 then raise exception 'Invalid search'; end if;
 with people as (
 select p.user_id as id,p.nome as name,p.avatar,p.moldura_equipada as frame,
 case when f.status='accepted' then 'friends' when f.recipient=auth.uid() then 'incoming'
 when f.requester=auth.uid() then 'outgoing' else 'none' end as relation,f.updated_at
 from public.strider_profiles p left join public.strider_friendships f
 on least(f.requester,f.recipient)=least(p.user_id,auth.uid()) and greatest(f.requester,f.recipient)=greatest(p.user_id,auth.uid())
 where p.user_id<>auth.uid() and ((q='' and f.requester is not null) or (q<>'' and strpos(lower(p.nome),lower(q))>0))
 order by (f.status='pending') desc nulls last,p.nome,p.user_id offset p_offset limit 31
 ), page as (select * from people limit 30)
 select jsonb_build_object('items',coalesce((select jsonb_agg(to_jsonb(page)-'updated_at') from page),'[]'::jsonb),
 'next_offset',case when (select count(*) from people)>30 then p_offset+30 else null end) into result;
 return result;
end; $$;

create or replace function public.strider_register_media(p_path text,p_kind text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() or p_kind not in ('avatar','clan','story','post') or split_part(p_path,'/',1)<>auth.uid()::text then raise exception 'Invalid media'; end if;
 if not exists(select 1 from storage.objects where bucket_id='strider-media' and name=p_path) then raise exception 'Upload missing'; end if;
 insert into public.strider_media(path,owner_id,kind,expires_at)
 values(p_path,auth.uid(),p_kind,case when p_kind='story' then now()+interval '24 hours' else null end);
end; $$;
drop policy strider_media_read on public.strider_media;
create policy strider_media_read on public.strider_media for select to authenticated using(
 owner_id=auth.uid() or kind in('avatar','clan') or (kind='story' and expires_at>now())
 or (kind='post' and exists(select 1 from public.strider_posts p where p.photo_path=path and public.strider_can_view_post(p.id))));
drop policy strider_media_download on storage.objects;
create policy strider_media_download on storage.objects for select to authenticated using(bucket_id='strider-media'
 and exists(select 1 from public.strider_media m where m.path=name and (
 m.kind in('avatar','clan') or (m.kind='story' and m.expires_at>now())
 or (m.kind='post' and exists(select 1 from public.strider_posts p where p.photo_path=m.path and public.strider_can_view_post(p.id))))));

create function public.strider_publish_post(p_expected_user uuid,p_id uuid,p_run text,p_caption text,
 p_photo text,p_visibility text,p_region text,p_share_route boolean) returns uuid
language plpgsql security definer set search_path='' as $$
declare existing public.strider_posts;
begin
 if auth.uid() is null or auth.uid() is distinct from p_expected_user or not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if p_id is null or p_caption is null or length(p_caption)>1000 or p_visibility not in('public','friends')
 or p_region is null or length(p_region)>80 or p_share_route is null then raise exception 'Invalid post'; end if;
 if not exists(select 1 from public.strider_runs where user_id=auth.uid() and id=p_run) then raise exception 'Sync run first'; end if;
 if p_photo is not null and not exists(select 1 from public.strider_media where path=p_photo and owner_id=auth.uid() and kind='post') then raise exception 'Invalid photo'; end if;
 select * into existing from public.strider_posts where id=p_id;
 if found then
  if existing.user_id<>auth.uid() or existing.run_id<>p_run or existing.caption<>btrim(p_caption)
   or existing.photo_path is distinct from p_photo or existing.visibility<>p_visibility
   or existing.region<>btrim(p_region) or existing.share_route<>p_share_route then raise exception 'Conflicting post'; end if;
  return p_id;
 end if;
 insert into public.strider_posts(id,user_id,run_id,caption,photo_path,visibility,region,share_route)
 values(p_id,auth.uid(),p_run,btrim(p_caption),p_photo,p_visibility,btrim(p_region),p_share_route);
 return p_id;
end; $$;

-- Miniatura sem coordenadas: remove as extremidades e normaliza até 100 pontos.
create function public.strider_feed_route(p_route jsonb) returns jsonb
language sql immutable set search_path='' as $$
 with raw as (select v,n,jsonb_array_length(p_route) total from jsonb_array_elements(p_route) with ordinality t(v,n)),
 valid as (select (v->>'lat')::numeric lat,(v->>'lng')::numeric lng,n from raw
 where jsonb_typeof(v->'lat')='number' and jsonb_typeof(v->'lng')='number'
 and n>greatest(1,total/10) and n<=total-greatest(1,total/10)
 and mod(n,greatest(1,ceil(total/100.0)::integer))=0),
 bounds as (select *,min(lat) over() a,max(lat) over() b,min(lng) over() c,max(lng) over() d from valid)
 select coalesce(jsonb_agg(jsonb_build_object('x',case when d=c then .5 else (lng-c)/(d-c) end,
 'y',case when a=b then .5 else (b-lat)/(b-a) end) order by n),'[]'::jsonb) from bounds;
$$;

create function public.strider_feed(p_filter text default 'community',p_region text default '',p_cursor jsonb default null) returns jsonb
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
 u.nome as name,u.avatar,u.moldura_equipada as frame,r.distancia_km as km,r.segundos_totais as seconds,
 case when p.share_route then public.strider_feed_route(r.rota) else '[]'::jsonb end route,
 (select count(*) from public.strider_post_likes l where l.post_id=p.id) likes,
 exists(select 1 from public.strider_post_likes l where l.post_id=p.id and l.user_id=auth.uid()) liked,
 (select count(*) from public.strider_post_comments c where c.post_id=p.id) comments
 from page p join public.strider_profiles u on u.user_id=p.user_id
 join public.strider_runs r on r.user_id=p.user_id and r.id=p.run_id
 ) select jsonb_build_object('items',coalesce((select jsonb_agg(to_jsonb(details)-'rank' order by rank desc,created_at desc,id desc) from details),'[]'::jsonb),
 'next_cursor',case when (select count(*) from limited)>20 then
 (select jsonb_build_object('rank',rank,'created_at',created_at,'id',id) from page order by rank,created_at,id limit 1) else null end) into result;
 return result;
end; $$;

create function public.strider_like_post(p_expected_user uuid,p_post uuid,p_liked boolean) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or auth.uid() is distinct from p_expected_user or not public.strider_can_view_post(p_post) then raise exception 'Post unavailable'; end if;
 if p_liked then insert into public.strider_post_likes values(p_post,auth.uid()) on conflict do nothing;
 else delete from public.strider_post_likes where post_id=p_post and user_id=auth.uid(); end if;
 return jsonb_build_object('liked',p_liked,'likes',(select count(*) from public.strider_post_likes where post_id=p_post));
end; $$;
create function public.strider_comment_post(p_expected_user uuid,p_post uuid,p_id uuid,p_body text) returns void
language plpgsql security definer set search_path='' as $$
declare existing public.strider_post_comments;
begin
 if auth.uid() is null or auth.uid() is distinct from p_expected_user or not public.strider_can_view_post(p_post) then raise exception 'Post unavailable'; end if;
 if p_body is null or length(btrim(p_body)) not between 1 and 500 then raise exception 'Invalid comment'; end if;
 select * into existing from public.strider_post_comments where id=p_id;
 if found then
  if existing.user_id<>auth.uid() or existing.post_id<>p_post or existing.body<>btrim(p_body) then raise exception 'Conflicting comment'; end if;
  return;
 end if;
 insert into public.strider_post_comments(id,post_id,user_id,body) values(p_id,p_post,auth.uid(),btrim(p_body));
end; $$;
create function public.strider_comments(p_post uuid,p_cursor jsonb default null) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if not public.strider_can_view_post(p_post) then raise exception 'Post unavailable'; end if;
 with limited as (select c.*,p.nome as name,p.avatar,p.moldura_equipada as frame
 from public.strider_post_comments c join public.strider_profiles p on p.user_id=c.user_id where c.post_id=p_post
 and (p_cursor is null or (c.created_at,c.id)<((p_cursor->>'created_at')::timestamptz,(p_cursor->>'id')::uuid))
 order by c.created_at desc,c.id desc limit 31),page as (select * from limited order by created_at desc,id desc limit 30)
 select jsonb_build_object('items',coalesce((select jsonb_agg(to_jsonb(page) order by created_at desc,id desc) from page),'[]'::jsonb),
 'next_cursor',case when (select count(*) from limited)>30 then (select jsonb_build_object('created_at',created_at,'id',id) from page order by created_at,id limit 1) else null end) into result;
 return result;
end; $$;

-- Helpers internos não são uma API para consultar redes de terceiros ou rotas privadas.
create function public.strider_discard_post_photo(p_path text) returns boolean
language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() then raise exception 'Authentication required'; end if;
 delete from public.strider_media m where m.path=p_path and m.owner_id=auth.uid() and m.kind='post'
 and not exists(select 1 from public.strider_posts p where p.photo_path=m.path);
 return found;
end; $$;
revoke all on function public.strider_discard_post_photo(text) from public,anon;
grant execute on function public.strider_discard_post_photo(text) to authenticated;
create function public.strider_feed_region(p_expected_user uuid,p_region text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or auth.uid() is distinct from p_expected_user or not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if p_region is null or length(p_region)>80 then raise exception 'Invalid region'; end if;
 perform public.strider_ensure_profile();
 update public.strider_profiles set social_region=btrim(p_region) where user_id=auth.uid();
end; $$;
revoke all on function public.strider_feed_region(uuid,text) from public,anon;
grant execute on function public.strider_feed_region(uuid,text) to authenticated;
revoke all on function public.strider_are_friends(uuid,uuid),public.strider_feed_route(jsonb) from public,anon,authenticated;
revoke all on function public.strider_can_view_post(uuid),public.strider_friend_action(uuid,uuid,text),public.strider_people(text,integer),
 public.strider_publish_post(uuid,uuid,text,text,text,text,text,boolean),public.strider_feed(text,text,jsonb),
 public.strider_like_post(uuid,uuid,boolean),public.strider_comment_post(uuid,uuid,uuid,text),public.strider_comments(uuid,jsonb) from public,anon;
grant execute on function public.strider_can_view_post(uuid),public.strider_friend_action(uuid,uuid,text),public.strider_people(text,integer),
 public.strider_publish_post(uuid,uuid,text,text,text,text,text,boolean),public.strider_feed(text,text,jsonb),
 public.strider_like_post(uuid,uuid,boolean),public.strider_comment_post(uuid,uuid,uuid,text),public.strider_comments(uuid,jsonb) to authenticated;
notify pgrst,'reload schema';
commit;

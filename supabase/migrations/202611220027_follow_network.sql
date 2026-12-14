begin;
create table public.strider_follows (
 follower uuid references public.strider_profiles(user_id) on delete cascade,
 followed uuid references public.strider_profiles(user_id) on delete cascade,
 primary key(follower,followed), check(follower<>followed)
);
create index strider_followers_idx on public.strider_follows(followed,follower);
alter table public.strider_follows enable row level security;
revoke all on public.strider_follows from public,anon,authenticated;
grant select on public.strider_follows to authenticated;
create policy follow_graph_read on public.strider_follows for select to authenticated using(public.strider_account_active());
lock table public.strider_friendships in share row exclusive mode;
insert into public.strider_follows select requester,recipient from public.strider_friendships
 union select recipient,requester from public.strider_friendships where status='accepted';
revoke execute on function public.strider_friend_action(uuid,uuid,text) from authenticated,public,anon;
create function public.strider_follow(p_expected_user uuid,p_target uuid,p_follow boolean) returns void
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is distinct from p_expected_user or not public.strider_account_active() or p_target=auth.uid() or p_follow is null then raise exception 'Invalid follow'; end if;
 if p_follow then insert into public.strider_follows values(auth.uid(),p_target) on conflict do nothing;
 else delete from public.strider_follows where follower=auth.uid() and followed=p_target; end if;
end; $$;
create function public.strider_is_following(a uuid,b uuid) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select from public.strider_follows where follower=a and followed=b);
$$;
create or replace function public.strider_are_friends(a uuid,b uuid) returns boolean language sql stable security definer set search_path='' as $$
 select public.strider_is_following(a,b) and public.strider_is_following(b,a);
$$;
-- Preserve all installed ranking, entitlement, route and pagination refinements.
do $$
declare f regprocedure; d text;
begin
 foreach f in array array['public.strider_feed(text,text,jsonb)'::regprocedure,'public.strider_ranking(text,text,text,uuid)'::regprocedure] loop
 d:=pg_get_functiondef(f);
 if strpos(d,'public.strider_are_friends(p.user_id,auth.uid())')=0 then raise exception 'Unexpected social filter in %',f; end if;
 d:=replace(d,'public.strider_are_friends(p.user_id,auth.uid())','public.strider_is_following(auth.uid(),p.user_id)');
 if f='public.strider_feed(text,text,jsonb)'::regprocedure then
   execute replace(d,'''community'',''friends''','''community'',''friends'',''following''');
 else
   execute replace(replace(d,'''friends'',''clan''','''friends'',''following'',''clan'''),'p_scope=''friends''','p_scope in (''friends'',''following'')');
 end if;
 end loop;
end; $$;
create table public.strider_contact_opt_in(
 user_id uuid primary key references public.strider_profiles(user_id) on delete cascade
);
create table public.strider_contact_quota(
 user_id uuid primary key references public.strider_profiles(user_id) on delete cascade,
 day date not null, used integer not null
);
alter table public.strider_contact_quota enable row level security;
alter table public.strider_contact_opt_in enable row level security;
revoke all on public.strider_contact_opt_in,public.strider_contact_quota from public,anon,authenticated;
create function public.strider_contact_preference(p_enabled boolean) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if p_enabled then insert into public.strider_contact_opt_in values(auth.uid()) on conflict do nothing;
 else delete from public.strider_contact_opt_in where user_id=auth.uid(); end if;
end; $$;
create function public.strider_match_contacts(p_hashes text[]) returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 if not public.strider_account_active() or coalesce(cardinality(p_hashes),0) not between 1 and 200 then raise exception 'Invalid contact lookup'; end if;
 insert into public.strider_contact_quota as q values(auth.uid(),current_date,cardinality(p_hashes))
 on conflict(user_id) do update set day=current_date,used=(case when q.day=current_date then q.used else 0 end)+excluded.used
 where q.day<>current_date or q.used+excluded.used<=5000;
 if not found then raise exception 'Daily contact limit'; end if;
 with candidates as (select p.user_id id,p.nome name,encode(sha256(convert_to(lower(trim(u.email)),'UTF8')),'hex') hash
 from public.strider_contact_opt_in o join auth.users u on u.id=o.user_id join public.strider_profiles p on p.user_id=u.id
 where u.email_confirmed_at is not null and u.id<>auth.uid())
 select coalesce(jsonb_agg(to_jsonb(c)||jsonb_build_object('following',public.strider_is_following(auth.uid(),c.id))),'[]') into result from candidates c where hash=any(p_hashes);
 return result;
end; $$;
create function public.strider_social_profile(p_id uuid) returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('id',user_id,'name',nome,'avatar',avatar,'frame',moldura_equipada,'prestige',prestige,
 'following',public.strider_is_following(auth.uid(),p_id),'followers',(select count(*) from public.strider_follows where followed=p_id),
 'following_count',(select count(*) from public.strider_follows where follower=p_id),
 'discoverable',p_id=auth.uid() and exists(select from public.strider_contact_opt_in where user_id=p_id))
 from public.strider_profiles where user_id=p_id and public.strider_account_active();
$$;
create function public.strider_network(p_id uuid,p_scope text,p_query text default '',p_offset integer default 0) returns jsonb
language sql stable security definer set search_path='' as $$
 with page as (select user_id id,nome name,avatar,moldura_equipada frame,prestige,public.strider_is_following(auth.uid(),user_id) following
 from public.strider_profiles where public.strider_account_active() and case p_scope
 when 'discover' then user_id<>auth.uid()
 when 'followers' then public.strider_is_following(user_id,p_id)
 when 'following' then public.strider_is_following(p_id,user_id)
 else false end and strpos(lower(nome),lower(left(p_query,80)))>0
 order by lower(nome),user_id offset greatest(p_offset,0) limit 41)
 select jsonb_build_object('items',coalesce((select jsonb_agg(to_jsonb(t) order by lower(name),id) from(select * from page order by lower(name),id limit 40)t),'[]'),
 'next_offset',case when (select count(*) from page)>40 then p_offset+40 end);
$$;
create table public.strider_social_invites(
 sender uuid references public.strider_profiles(user_id) on delete cascade,
 recipient uuid references public.strider_profiles(user_id) on delete cascade,
 kind text not null check(kind in ('clan','duel')), target uuid not null, created_at timestamptz default now(),
 primary key(sender,recipient,kind,target)
);
alter table public.strider_social_invites enable row level security;
revoke all on public.strider_social_invites from public,anon,authenticated;
grant select,delete on public.strider_social_invites to authenticated;
create policy own_invites on public.strider_social_invites for select to authenticated using(recipient=auth.uid());
create policy dismiss_invites on public.strider_social_invites for delete to authenticated using(recipient=auth.uid());
create function public.strider_invite_connection(p_recipient uuid,p_kind text,p_target uuid) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() or not (public.strider_is_following(auth.uid(),p_recipient) or public.strider_is_following(p_recipient,auth.uid())) then raise exception 'Connection required'; end if;
 if p_kind='duel' and exists(select from public.strider_duels where id=p_target and creator_id=auth.uid() and status='open' and ends_at>now())
 or p_kind='clan' and public.strider_clan_manager(p_target) then
 insert into public.strider_social_invites(sender,recipient,kind,target) values(auth.uid(),p_recipient,p_kind,p_target) on conflict do nothing;
 else raise exception 'Invite unavailable'; end if;
end; $$;
revoke all on function public.strider_is_following(uuid,uuid) from public,anon,authenticated;
do $$ declare f regprocedure; begin
 foreach f in array array['public.strider_follow(uuid,uuid,boolean)'::regprocedure,'public.strider_social_profile(uuid)'::regprocedure,'public.strider_network(uuid,text,text,integer)'::regprocedure,'public.strider_contact_preference(boolean)'::regprocedure,'public.strider_match_contacts(text[])'::regprocedure,'public.strider_invite_connection(uuid,text,uuid)'::regprocedure] loop
 execute format('revoke all on function %s from public,anon',f);
 execute format('grant execute on function %s to authenticated',f);
 end loop;
end; $$;
create function public.strider_connection_inbox() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(q) order by created_at desc),'[]') from (
 select i.sender,i.kind,i.target,i.created_at,p.nome name from public.strider_social_invites i join public.strider_profiles p on p.user_id=i.sender
 where i.recipient=auth.uid() and public.strider_account_active() and (
 (i.kind='duel' and exists(select from public.strider_duels where id=i.target and status='open' and ends_at>now()))
 or (i.kind='clan' and exists(select from public.strider_clans where id=i.target)))
 order by created_at desc limit 100)q;
$$;
revoke all on function public.strider_connection_inbox() from public,anon;
grant execute on function public.strider_connection_inbox() to authenticated;
alter publication supabase_realtime add table public.strider_follows,public.strider_social_invites;
commit;

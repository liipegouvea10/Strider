begin;
set local lock_timeout='15s';
alter table public.strider_social_invites add column status text not null default 'pending' check(status in('pending','accepted','declined'));
alter table public.strider_social_invites add column responded_at timestamptz;
update public.strider_social_invites i set status='accepted',responded_at=now() where kind='clan' and exists(select from public.strider_clan_members m where m.clan_id=i.target and m.user_id=i.recipient);
-- Opening an invitation must never delete its persisted state.
alter policy dismiss_invites on public.strider_social_invites using(recipient=auth.uid() and kind<>'clan');
alter policy own_invites on public.strider_social_invites using(recipient=auth.uid() or sender=auth.uid() or (kind='clan' and exists(select from public.strider_clans c where c.id=target and c.owner_id=auth.uid())));
create table public.strider_clan_requests(
 id uuid primary key default gen_random_uuid(),clan_id uuid not null references public.strider_clans(id) on delete cascade,
 user_id uuid not null references public.strider_profiles(user_id) on delete cascade,status text not null default 'pending' check(status in('pending','accepted','declined')),
 created_at timestamptz not null default now(),responded_at timestamptz,unique(clan_id,user_id)
);
alter table public.strider_clan_requests enable row level security;
revoke all on public.strider_clan_requests from public,anon,authenticated;
grant select on public.strider_clan_requests to authenticated;
create policy own_clan_requests on public.strider_clan_requests for select to authenticated using(public.strider_account_active() and (user_id=auth.uid() or exists(select from public.strider_clans c where c.id=clan_id and c.owner_id=auth.uid())));
create index strider_clan_pending_requests on public.strider_clan_requests(clan_id,created_at desc) where status='pending';
create function public.strider_request_clan(p_clan uuid) returns void language plpgsql security definer set search_path='' as $$begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 perform public.strider_ensure_profile();perform 1 from public.strider_clans where id=p_clan and owner_id is not null for update;
 if not found then raise exception 'Clan missing';end if;
 if exists(select from public.strider_clan_members where clan_id=p_clan and user_id=auth.uid()) then return;end if;
 if (select count(*) from public.strider_clan_members where clan_id=p_clan)>=20 then raise exception 'Clan full';end if;
 insert into public.strider_clan_requests(clan_id,user_id) values(p_clan,auth.uid()) on conflict(clan_id,user_id) do update set status='pending',created_at=now(),responded_at=null where strider_clan_requests.status<>'pending';
end $$;
create function public.strider_respond_clan_invite(p_clan uuid,p_accept boolean) returns void language plpgsql security definer set search_path='' as $$begin
 if not public.strider_account_active() or p_accept is null then raise exception 'Authentication required';end if;
 perform 1 from public.strider_clans where id=p_clan for update;
 if not found then raise exception 'Clan missing';end if;
 if not exists(select from public.strider_social_invites where kind='clan' and target=p_clan and recipient=auth.uid() and status='pending') then
  if p_accept and exists(select from public.strider_clan_members where clan_id=p_clan and user_id=auth.uid()) then return;end if;
  if not p_accept and exists(select from public.strider_social_invites where kind='clan' and target=p_clan and recipient=auth.uid() and status='declined') then return;end if;
  raise exception 'Invite unavailable';
 end if;
 if p_accept then
  insert into public.strider_clan_members(clan_id,user_id) values(p_clan,auth.uid()) on conflict do nothing;
  update public.strider_clan_requests set status='accepted',responded_at=now() where clan_id=p_clan and user_id=auth.uid() and status='pending';
 end if;
 update public.strider_social_invites set status=case when p_accept then 'accepted' else 'declined' end,responded_at=now() where kind='clan' and target=p_clan and recipient=auth.uid() and status='pending';
end $$;
create function public.strider_review_clan_request(p_request uuid,p_accept boolean) returns void language plpgsql security definer set search_path='' as $$
declare r public.strider_clan_requests;begin
 if not public.strider_account_active() or p_accept is null then raise exception 'Authentication required';end if;
 select * into r from public.strider_clan_requests where id=p_request;if not found then raise exception 'Request missing';end if;
 perform 1 from public.strider_clans where id=r.clan_id and owner_id=auth.uid() for update;
 if not found then raise exception 'Owner required';end if;
 select * into r from public.strider_clan_requests where id=p_request for update;
 if r.status<>'pending' then
  if r.status=(case when p_accept then 'accepted' else 'declined' end) then return;end if;
  raise exception 'Request already reviewed';
 end if;
 if p_accept then
  insert into public.strider_clan_members(clan_id,user_id) values(r.clan_id,r.user_id) on conflict do nothing;
  update public.strider_social_invites set status='accepted',responded_at=now() where kind='clan' and target=r.clan_id and recipient=r.user_id and status='pending';
 end if;
 update public.strider_clan_requests set status=case when p_accept then 'accepted' else 'declined' end,responded_at=now() where id=p_request;
end $$;
create or replace function public.strider_join_clan(p_clan uuid) returns void language plpgsql security definer set search_path='' as $$begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 perform public.strider_ensure_profile();perform 1 from public.strider_clans where id=p_clan for update;
 if not found then raise exception 'Clan missing';end if;
 if exists(select from public.strider_clan_members where clan_id=p_clan and user_id=auth.uid()) then return;end if;
 if (select count(*) from public.strider_clan_members where clan_id=p_clan)>=20 then raise exception 'Clan full';end if;
 if not exists(select from public.strider_social_invites where kind='clan' and target=p_clan and recipient=auth.uid() and status='pending') then raise exception 'Clan approval required';end if;
 perform public.strider_respond_clan_invite(p_clan,true);
end $$;
create or replace function public.strider_invite_connection(p_recipient uuid,p_kind text,p_target uuid) returns void language plpgsql security definer set search_path='' as $$begin
 if not public.strider_account_active() or public.strider_is_blocked(auth.uid(),p_recipient) or not (public.strider_is_following(auth.uid(),p_recipient) or public.strider_is_following(p_recipient,auth.uid())) then raise exception 'Connection required';end if;
 if p_kind='clan' then
  perform 1 from public.strider_clans where id=p_target for update;
  if not found or not public.strider_clan_manager(p_target) then raise exception 'Manager required';end if;
  if exists(select from public.strider_clan_members where clan_id=p_target and user_id=p_recipient) then raise exception 'Already clan member';end if;
  if (select count(*) from public.strider_clan_members where clan_id=p_target)>=20 then raise exception 'Clan full';end if;
 elsif p_kind<>'duel' or not exists(select from public.strider_duels where id=p_target and creator_id=auth.uid() and status='open' and ends_at>now() and (invitation_status is null or invited_user=p_recipient)) then raise exception 'Invite unavailable';end if;
 insert into public.strider_social_invites(sender,recipient,kind,target) values(auth.uid(),p_recipient,p_kind,p_target)
 on conflict(sender,recipient,kind,target) do update set status='pending',responded_at=null,created_at=now() where strider_social_invites.status<>'pending';
end $$;
create function public.strider_clan_invite_state(p_clan uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$begin
 if not public.strider_account_active() or not public.strider_clan_manager(p_clan) then raise exception 'Manager required';end if;
 return jsonb_build_object('items',coalesce((select jsonb_agg(jsonb_build_object('id',recipient,'status',status)) from public.strider_social_invites where kind='clan' and target=p_clan and status='pending'),'[]'),
 'members',coalesce((select jsonb_agg(user_id) from public.strider_clan_members where clan_id=p_clan),'[]'));
end $$;
create function public.strider_managed_clans(p_target uuid default null) returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('items',coalesce(jsonb_agg(to_jsonb(x) order by name),'[]')) from(
 select c.*,p.nome owner_name,(select count(*) from public.strider_clan_members where clan_id=c.id) members,
 exists(select from public.strider_clan_members where clan_id=c.id and user_id=p_target) target_joined,
 exists(select from public.strider_social_invites where kind='clan' and target=c.id and recipient=p_target and status='pending') invitation_pending
 from public.strider_clans c join public.strider_profiles p on p.user_id=c.owner_id where public.strider_account_active() and public.strider_clan_manager(c.id))x;
$$;
create function public.strider_profile_clans(p_user uuid) returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('items',coalesce(jsonb_agg(to_jsonb(x) order by name),'[]')) from(
 select c.*,p.nome owner_name,(select count(*) from public.strider_clan_members where clan_id=c.id) members,
 exists(select from public.strider_clan_members where clan_id=c.id and user_id=auth.uid()) joined,public.strider_clan_manager(c.id) can_manage
 from public.strider_clans c join public.strider_clan_members m on m.clan_id=c.id join public.strider_profiles p on p.user_id=c.owner_id
 where m.user_id=p_user and public.strider_account_active() and not public.strider_is_blocked(auth.uid(),p_user))x;
$$;
create function public.strider_public_clan(p_clan uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 select to_jsonb(c)||public.strider_clan_capacity(c.id)||jsonb_build_object('owner_name',p.nome,
 'km_total',coalesce((select sum(r.distancia_km) from public.strider_clan_members m join public.strider_runs r on r.user_id=m.user_id where m.clan_id=c.id),0),
 'duel_wins',(select count(*) from public.strider_duels where status='finished' and (creator_clan=c.id and winner_side=0 or opponent_clan=c.id and winner_side=1)),
 'request_status',(select status from public.strider_clan_requests where clan_id=c.id and user_id=auth.uid()),
 'invite_pending',exists(select from public.strider_social_invites where kind='clan' and target=c.id and recipient=auth.uid() and status='pending'))
 into result from public.strider_clans c left join public.strider_profiles p on p.user_id=c.owner_id where c.id=p_clan;
 if result is null then raise exception 'Clan missing';end if;return result;
end $$;
create function public.strider_clan_management(p_clan uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$begin
 if not public.strider_account_active() or not exists(select from public.strider_clans where id=p_clan and owner_id=auth.uid()) then raise exception 'Owner required';end if;
 return jsonb_build_object('requests',coalesce((select jsonb_agg(to_jsonb(x) order by created_at desc) from(
 select r.*,p.nome name,p.avatar,p.moldura_equipada frame,p.prestige from public.strider_clan_requests r join public.strider_profiles p on p.user_id=r.user_id where r.clan_id=p_clan and r.status='pending')x),'[]'),
 'invites',coalesce((select jsonb_agg(to_jsonb(x) order by created_at desc) from(
 select i.*,p.nome name,p.avatar,p.moldura_equipada frame,p.prestige from public.strider_social_invites i join public.strider_profiles p on p.user_id=i.recipient where i.kind='clan' and i.target=p_clan)x),'[]'));
end $$;
-- Keep all pre-existing ranking metrics and story controls, adding only frame/rank metadata.
do $$declare s text;patched text;begin
 s:=pg_get_functiondef('public.strider_clan_ranking(uuid,text)'::regprocedure);
 patched:=replace(s,'jsonb_agg(x order by x.km desc,x.name)','jsonb_agg(to_jsonb(x)||jsonb_build_object(''frame'',public.strider_duel_runner(x.user_id)->>''frame'',''rank'',public.strider_duel_runner(x.user_id)->>''rank'',''following'',public.strider_is_following(auth.uid(),x.user_id)) order by x.km desc,x.name)');
 if s=patched then raise exception 'Unexpected clan ranking structure';end if;execute patched;
 s:=pg_get_functiondef('public.strider_connection_inbox()'::regprocedure);
 patched:=replace(s,'i.kind=''clan'' and exists','i.kind=''clan'' and i.status=''pending'' and exists');
 if s=patched then raise exception 'Unexpected inbox structure';end if;execute patched;
end $$;
do $$declare f regprocedure;begin foreach f in array array[
 'public.strider_request_clan(uuid)'::regprocedure,'public.strider_respond_clan_invite(uuid,boolean)'::regprocedure,'public.strider_review_clan_request(uuid,boolean)'::regprocedure,
 'public.strider_clan_invite_state(uuid)'::regprocedure,'public.strider_managed_clans(uuid)'::regprocedure,'public.strider_profile_clans(uuid)'::regprocedure,
 'public.strider_public_clan(uuid)'::regprocedure,'public.strider_clan_management(uuid)'::regprocedure]loop
 execute format('revoke all on function %s from public,anon',f);execute format('grant execute on function %s to authenticated',f);end loop;end $$;
alter publication supabase_realtime add table public.strider_clan_requests;
notify pgrst,'reload schema';
commit;

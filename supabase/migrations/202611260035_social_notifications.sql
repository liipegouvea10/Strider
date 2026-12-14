begin;
set local lock_timeout='15s';
alter table public.strider_duels add column invited_user uuid references public.strider_profiles(user_id) on delete set null;
alter table public.strider_duels add column invitation_status text check(invitation_status in('pending','accepted','declined'));
create table public.strider_hidden_duels(
 user_id uuid references public.strider_profiles(user_id) on delete cascade,
 duel_id uuid references public.strider_duels(id) on delete cascade,
 primary key(user_id,duel_id)
);
alter table public.strider_hidden_duels enable row level security;
revoke all on public.strider_hidden_duels from public,anon,authenticated;
create function public.strider_can_view_duel(p_id uuid) returns boolean language sql stable security definer set search_path='' as $$
 select public.strider_account_active() and exists(select from public.strider_duels d where d.id=p_id and
 (d.invitation_status is null or auth.uid() in(d.creator_id,d.opponent_id,d.invited_user)));
$$;
revoke all on function public.strider_can_view_duel(uuid) from public,anon;
grant execute on function public.strider_can_view_duel(uuid) to authenticated;
drop policy strider_duels_read on public.strider_duels;
create policy strider_duels_read on public.strider_duels for select to authenticated using(public.strider_can_view_duel(id));
drop policy strider_roster_read on public.strider_duel_roster;
create policy strider_roster_read on public.strider_duel_roster for select to authenticated using(public.strider_can_view_duel(duel_id));
create function public.strider_private_duel_guard() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if old.invitation_status is not null and old.status='open' and new.status='active' then
  if auth.uid() is distinct from old.invited_user or new.opponent_id is distinct from old.invited_user or old.invitation_status<>'pending' then raise exception 'Invitation is private';end if;
  new.invitation_status:='accepted';
 end if;
 return new;
end $$;
create trigger strider_private_duel_guard before update on public.strider_duels for each row execute function public.strider_private_duel_guard();
create function public.strider_create_direct_duel(p_target uuid,p_period text,p_id uuid default gen_random_uuid()) returns uuid language plpgsql security definer set search_path='' as $$
declare d public.strider_duels; v_day timestamp; v_dow int; v_start timestamptz; v_end timestamptz;
begin
 if not public.strider_account_active() or p_target=auth.uid() or p_target is null or not exists(select from public.strider_profiles p join auth.users u on u.id=p.user_id where p.user_id=p_target) then raise exception 'Invalid runner';end if;
 perform public.strider_ensure_profile();
 perform 1 from public.strider_profiles where user_id=auth.uid() for update;
 select * into d from public.strider_duels where id=p_id;
 if found then
  if d.creator_id<>auth.uid() or d.invited_user is distinct from p_target or d.period<>p_period then raise exception 'Conflicting duel';end if;
  return p_id;
 end if;
 v_day:=date_trunc('day',now() at time zone 'America/Sao_Paulo');v_dow:=extract(isodow from v_day);
 if p_period='day' then v_start:=now();v_end:=(v_day+interval '1 day') at time zone 'America/Sao_Paulo';
 elsif p_period='weekend' then
  v_start:=case when v_dow>=6 then now() else (v_day+(6-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo' end;
  v_end:=(v_day+(8-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo';
 elsif p_period='week' then
  if v_dow<=5 then v_start:=now();v_end:=(v_day+(6-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo';
  else v_start:=(v_day+(8-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo';v_end:=(v_day+(13-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo';end if;
 else raise exception 'Invalid period';end if;
 insert into public.strider_duels(id,creator_id,stake,period,starts_at,ends_at,invited_user,invitation_status)
 values(p_id,auth.uid(),0,p_period,v_start,v_end,p_target,'pending');
 return p_id;
end $$;
create function public.strider_decline_duel(p_duel uuid) returns void language plpgsql security definer set search_path='' as $$
declare d public.strider_duels;
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 select * into d from public.strider_duels where id=p_duel for update;
 if not found or d.invited_user is distinct from auth.uid() then raise exception 'Invitation unavailable';end if;
 if d.invitation_status='declined' then return;end if;
 if d.status<>'open' or d.invitation_status<>'pending' then raise exception 'Invitation unavailable';end if;
 update public.strider_duels set status='cancelled',invitation_status='declined' where id=p_duel;
end $$;
-- Oculta apenas para este corredor; não destrói histórico, resultados ou referências.
create function public.strider_hide_duel(p_duel uuid) returns void language plpgsql security definer set search_path='' as $$
declare d public.strider_duels;
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 select * into d from public.strider_duels where id=p_duel for update;
 if not found or not coalesce((auth.uid() in(d.creator_id,d.opponent_id,d.invited_user) or exists(select from public.strider_duel_roster where duel_id=p_duel and user_id=auth.uid()) or exists(select from public.strider_clan_members where user_id=auth.uid() and clan_id in(d.creator_clan,d.opponent_clan))),false) then raise exception 'Not your duel';end if;
 if d.status<>'cancelled' and not(d.status='open' and d.opponent_id is null) then raise exception 'Active and completed duels cannot be deleted';end if;
 if d.status='open' and d.creator_id=auth.uid() then perform public.strider_cancel_duel(p_duel);
 elsif d.status='open' and d.invited_user=auth.uid() then perform public.strider_decline_duel(p_duel);end if;
 insert into public.strider_hidden_duels values(auth.uid(),p_duel) on conflict do nothing;
end $$;
do $$declare d text;patched text;begin
 d:=pg_get_functiondef('public.strider_duel_list(uuid)'::regprocedure);
 patched:=replace(d,'where auth.uid() is not null and (p_id is null or d.id=p_id)',
 'where public.strider_can_view_duel(d.id) and not exists(select from public.strider_hidden_duels h where h.user_id=auth.uid() and h.duel_id=d.id) and (p_id is null or d.id=p_id)');
 if patched=d then raise exception 'Unexpected duel list structure';end if;
 patched:=replace(patched,'coalesce(c2.name,p2.nome,''Vaga aberta'')','coalesce(c2.name,p2.nome,inv.nome,''Vaga aberta'')');
 patched:=replace(patched,'left join public.strider_profiles p2 on p2.user_id=d.opponent_id','left join public.strider_profiles inv on inv.user_id=d.invited_user left join public.strider_profiles p2 on p2.user_id=d.opponent_id');
 execute patched;
end $$;
create table public.strider_notifications(
 id uuid primary key default gen_random_uuid(),recipient uuid not null references public.strider_profiles(user_id) on delete cascade,
 actor uuid references public.strider_profiles(user_id) on delete set null,
 kind text not null check(kind in('follow','run','arena','duel_accepted','duel_invite','contact_joined')),
 event_key text not null,duel_id uuid references public.strider_duels(id) on delete cascade,
 post_id uuid references public.strider_posts(id) on delete cascade,
 created_at timestamptz not null default now(),read_at timestamptz,
 unique(recipient,kind,event_key)
);
create index strider_notifications_inbox on public.strider_notifications(recipient,created_at desc,id);
create index strider_notifications_unread on public.strider_notifications(recipient) where read_at is null;
alter table public.strider_notifications enable row level security;
revoke all on public.strider_notifications from public,anon,authenticated;
grant select on public.strider_notifications to authenticated;
create policy strider_notifications_own on public.strider_notifications for select to authenticated
 using(recipient=auth.uid() and public.strider_account_active() and (post_id is null or public.strider_can_view_post(post_id)) and (duel_id is null or public.strider_can_view_duel(duel_id)));
create function public.strider_notification_list(p_filter text default 'all',p_offset int default 0) returns jsonb language sql stable security definer set search_path='' as $$
 with visible as(select n.*,p.nome name,p.avatar,p.moldura_equipada frame,p.prestige,d.status duel_status,d.invitation_status,d.invited_user,
 coalesce(r.distancia_km,a.km) km
 from public.strider_notifications n left join public.strider_profiles p on p.user_id=n.actor
 left join public.strider_duels d on d.id=n.duel_id left join public.strider_posts post on post.id=n.post_id
 left join public.strider_runs r on r.user_id=post.user_id and r.id=post.run_id
 left join public.strider_activity_details a on a.user_id=post.user_id and a.run_id=coalesce(post.run_id,post.activity_id)
 where n.recipient=auth.uid() and public.strider_account_active()
 and (n.post_id is null or public.strider_can_view_post(n.post_id)) and (n.duel_id is null or public.strider_can_view_duel(n.duel_id))),
 page as(select * from visible where p_filter='all' or (p_filter='invites' and kind='duel_invite') or (p_filter='social' and kind<>'duel_invite')
 order by created_at desc,id desc offset greatest(0,p_offset) limit 41)
 select jsonb_build_object('items',coalesce((select jsonb_agg(to_jsonb(q) order by created_at desc,id desc) from(select * from page order by created_at desc,id desc limit 40)q),'[]'),
 'next_offset',case when (select count(*) from page)>40 then p_offset+40 end,'unread',(select count(*) from visible where read_at is null));
$$;
create function public.strider_notification_read(p_id uuid default null,p_before timestamptz default now()) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 update public.strider_notifications set read_at=now() where recipient=auth.uid() and read_at is null and created_at<=p_before and (p_id is null or id=p_id);
end $$;
create function public.strider_social_event() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_table_name='strider_follows' then
  insert into public.strider_notifications(recipient,actor,kind,event_key) values(new.followed,new.follower,'follow',new.follower::text) on conflict do nothing;
 elsif tg_table_name='strider_posts' then
  if new.visibility='public' then
   insert into public.strider_notifications(recipient,actor,kind,event_key,post_id)
   select follower,new.user_id,'run',new.id::text,new.id from public.strider_follows where followed=new.user_id and follower<>new.user_id on conflict do nothing;
  end if;
 elsif tg_op='INSERT' then
  if new.invitation_status='pending' then
   insert into public.strider_notifications(recipient,actor,kind,event_key,duel_id) values(new.invited_user,new.creator_id,'duel_invite',new.id::text,new.id) on conflict do nothing;
  elsif new.creator_clan is null then
   insert into public.strider_notifications(recipient,actor,kind,event_key,duel_id) select follower,new.creator_id,'arena',new.id::text,new.id from public.strider_follows where followed=new.creator_id on conflict do nothing;
  end if;
 elsif old.status='open' and new.status='active' then
  insert into public.strider_notifications(recipient,actor,kind,event_key,duel_id)
  select new.creator_id,new.opponent_id,'duel_accepted',new.id::text,new.id
  union select follower,new.opponent_id,'duel_accepted',new.id::text,new.id from public.strider_follows where followed=new.opponent_id and follower<>new.opponent_id and new.invitation_status is null on conflict do nothing;
 end if;
 return new;
end $$;
create trigger strider_follow_notification after insert on public.strider_follows for each row execute function public.strider_social_event();
create trigger strider_run_notification after insert on public.strider_posts for each row execute function public.strider_social_event();
create trigger strider_duel_notification after insert or update of status on public.strider_duels for each row execute function public.strider_social_event();
create function public.strider_legacy_invite_notification() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.kind='duel' and exists(select from public.strider_duels where id=new.target and status='open' and ends_at>now() and (invitation_status is null or invited_user=new.recipient)) then
  insert into public.strider_notifications(recipient,actor,kind,event_key,duel_id) values(new.recipient,new.sender,'duel_invite',new.target::text,new.target) on conflict do nothing;
 end if;return new;
end $$;
revoke all on function public.strider_legacy_invite_notification() from public,anon,authenticated;
create trigger strider_legacy_invite_notification after insert on public.strider_social_invites for each row execute function public.strider_legacy_invite_notification();
insert into public.strider_notifications(recipient,actor,kind,event_key,duel_id)
select i.recipient,i.sender,'duel_invite',i.target::text,i.target from public.strider_social_invites i join public.strider_duels d on d.id=i.target where i.kind='duel' and d.status='open' and d.ends_at>now() and i.created_at>now()-interval '7 days' on conflict do nothing;
-- Galeria pública completa, incluindo catálogo bloqueado e as seis medalhas especiais.
create function public.strider_public_trophies(p_user uuid) returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('items',coalesce(jsonb_agg(jsonb_build_object('id',c.code,'title',c.title,'description',c.description,'rarity',c.rarity,
 'category',case when c.category='RPG de corrida' then 'Prateleira' else c.category end,'unlocked',u.code is not null,'unlocked_at',u.unlocked_at) order by c.code),'[]'))
 from public.strider_achievement_catalog c left join public.strider_achievement_unlocks u on u.code=c.code and u.user_id=p_user
 where public.strider_account_active() and exists(select from public.strider_profiles where user_id=p_user);
$$;
do $$declare f regprocedure;begin
 foreach f in array array['public.strider_create_direct_duel(uuid,text,uuid)'::regprocedure,'public.strider_decline_duel(uuid)'::regprocedure,'public.strider_hide_duel(uuid)'::regprocedure,'public.strider_notification_list(text,integer)'::regprocedure,'public.strider_notification_read(uuid,timestamp with time zone)'::regprocedure,'public.strider_public_trophies(uuid)'::regprocedure] loop
 execute format('revoke all on function %s from public,anon',f);execute format('grant execute on function %s to authenticated',f);end loop;
end $$;
revoke all on function public.strider_social_event(),public.strider_private_duel_guard() from public,anon,authenticated;
alter publication supabase_realtime add table public.strider_notifications;
notify pgrst,'reload schema';
commit;

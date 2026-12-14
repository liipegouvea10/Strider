begin;

create or replace function public.strider_frame_allowed(p_user uuid, p_frame text) returns boolean
language sql stable security definer set search_path='' as $$
 select case when p_frame='Padrao' then true
 when p_frame in ('5km','10km','50km','100km','200km','500km','1000km') then
 exists(select from public.strider_profiles where user_id=p_user and km_total>=replace(p_frame,'km','')::int)
 when p_frame in('paid_neon_cyber','paid_fogo','paid_elite','paid_royal_blue','paid_aurora','paid_stealth') then
 exists(select from public.strider_frame_packs where user_id=p_user)
 or exists(select from public.strider_training_unlocks where user_id=p_user and subscription_frames)
 or public.strider_effective_plan(p_user)='pro3'
 else false end;
$$;

-- Apply only after the existing provider, snapshot, replay and account checks have succeeded.
do $$
declare original text; updated text;
begin
 original:=pg_get_functiondef('public.strider_rc_apply(uuid,uuid,text,bigint,jsonb)'::regprocedure);
 updated:=replace(original, ' update public.strider_profiles set moldura_equipada=', $patch$
 if plan in ('pro1','pro2') and p_access->>'grant_subscription_unlocks'='true' then
  insert into public.strider_training_unlocks(user_id,subscription_frames,subscription_training)
  values(p_user,true,plan='pro2')
  on conflict(user_id) do update set subscription_frames=true,
   subscription_training=strider_training_unlocks.subscription_training or excluded.subscription_training;
 end if;
 if p_access ? 'training_pack' then
  insert into public.strider_training_unlocks(user_id,standalone_training)
  values(p_user,(p_access->>'training_pack')::boolean)
  on conflict(user_id) do update set standalone_training=excluded.standalone_training;
 end if;
 update public.strider_profiles set moldura_equipada=$patch$);
 if updated=original then raise exception 'Unexpected RevenueCat reconciliation definition'; end if;
 execute updated;
end $$;

alter table public.strider_notifications drop constraint strider_notifications_kind_check;
alter table public.strider_notifications add constraint strider_notifications_kind_check
 check(kind in ('follow','run','arena','duel_accepted','duel_invite','contact_joined','training_due','training_missed'));
alter table public.strider_notifications add column training_title text;

create or replace function public.strider_enqueue_push() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if new.kind in ('duel_invite','training_due','training_missed') then
  insert into public.strider_push_outbox(notification_id) values(new.id) on conflict do nothing;
 end if;
 return new;
end $$;

create function public.strider_schedule_training_push() returns void
language sql security definer set search_path='' as $$
 insert into public.strider_notifications(recipient,kind,event_key,training_title)
 select p.user_id, schedule.kind, s->>'id', s->>'type'
 from public.strider_training_plans p
 join public.strider_training_unlocks u on u.user_id=p.user_id and (u.subscription_training or u.standalone_training or u.tester_access)
 cross join lateral jsonb_array_elements(p.payload->'sessions') s
 cross join lateral (values ('training_due',(s->>'at')::timestamptz),
                            ('training_missed',(s->>'at')::timestamptz+interval '1 day')) schedule(kind,fire_at)
 where not p.archived and (p.payload->>'reminders')::boolean
 and s->>'run_id' is null and not coalesce((s->>'skipped')::boolean,false)
 and schedule.fire_at between now()-interval '20 minutes' and now()
 on conflict (recipient,kind,event_key) do nothing;
$$;
revoke all on function public.strider_schedule_training_push() from public,anon,authenticated;
select cron.schedule('strider-training-reminders','* * * * *','select public.strider_schedule_training_push()');

create or replace function public.strider_claim_push() returns jsonb
language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 with batch as (
  select notification_id from public.strider_push_outbox
  where sent_at is null and attempts<8 and available_at<=now() and (locked_until is null or locked_until<now())
  order by available_at limit 5 for update skip locked
 ), claimed as (
  update public.strider_push_outbox o set locked_until=now()+interval '2 minutes',attempts=attempts+1
  from batch b where b.notification_id=o.notification_id returning o.notification_id
 )
 select coalesce(jsonb_agg(jsonb_build_object(
  'id',n.id,'recipient',n.recipient,'kind',n.kind,'actor_name',p.nome,'duel_id',n.duel_id,
  'session_id',case when n.kind in ('training_due','training_missed') then n.event_key end,
  'training_title',n.training_title,
  'tokens',coalesce((select jsonb_agg(d.token) from public.strider_push_devices d
   where d.user_id=n.recipient and d.updated_at>now()-interval '90 days'),'[]')
 )),'[]') into result
 from claimed c join public.strider_notifications n on n.id=c.notification_id
 left join public.strider_profiles p on p.user_id=n.actor
 left join public.strider_duels duel on duel.id=n.duel_id
 where (n.kind='duel_invite' and duel.status='open' and (duel.invitation_status='pending' or duel.invitation_status is null) and duel.ends_at>now())
 or (n.kind in ('training_due','training_missed') and n.created_at>now()-interval '2 hours');
 update public.strider_push_outbox o set sent_at=now(),last_error='Invitation no longer pending'
 from public.strider_notifications n join public.strider_duels d on d.id=n.duel_id
 where o.notification_id=n.id and o.sent_at is null and (d.status<>'open' or d.invitation_status='declined' or d.ends_at<=now());
 update public.strider_push_outbox o set sent_at=now(),last_error='Training reminder expired'
 from public.strider_notifications n where o.notification_id=n.id and o.sent_at is null
 and n.kind in ('training_due','training_missed') and n.created_at<=now()-interval '2 hours';
 return result;
end $$;

update public.strider_plan_catalog set monthly_cents=1490,duel_limit=3 where id='pro1';
update public.strider_plan_catalog set monthly_cents=2990,duel_limit=5 where id='pro2';
create index strider_duels_week_creator on public.strider_duels(creator_id,accepted_at) where accepted_at is not null;
create index strider_duels_week_opponent on public.strider_duels(opponent_id,accepted_at) where accepted_at is not null;

create function public.strider_duels_accepted_this_week(p_user uuid,p_exclude uuid default null) returns int
language sql stable set search_path='' as $$
 select count(*)::int from public.strider_duels where p_user in (creator_id,opponent_id)
 and id is distinct from p_exclude
 and accepted_at >= date_trunc('week',now() at time zone 'America/Sao_Paulo') at time zone 'America/Sao_Paulo'
 and accepted_at <= clock_timestamp();
$$;
revoke all on function public.strider_duels_accepted_this_week(uuid,uuid) from public,anon,authenticated;

create or replace function public.strider_duel_plan_limit() returns trigger
language plpgsql security definer set search_path='' as $$
declare v_user uuid; v_limit integer; v_count integer; v_plan text; joining boolean:=false;
begin
 if new.status not in ('open','active') or new.ends_at<=now() then return new; end if;
 if tg_op='UPDATE' then
  if old.status is distinct from 'open' or new.status is distinct from 'active' then return new; end if;
  joining:=true;
 end if;
 if tg_op='INSERT' then
  v_user:=new.creator_id;
 else
  v_user:=new.opponent_id;
 end if;
 -- Serializa os aceites de cada participante sem bloquear chaves referenciadas pelo elenco.
 perform 1 from public.strider_profiles
 where user_id=any(case when joining then array[new.creator_id,new.opponent_id] else array[v_user] end)
 order by user_id for no key update;
 for v_user in select distinct participant from unnest(
   case when joining then array[new.creator_id,new.opponent_id] else array[v_user] end
 ) participant where participant is not null order by participant
 loop

  v_plan:=public.strider_effective_plan(v_user);
  select duel_limit into v_limit from public.strider_plan_catalog where id=v_plan;
  if v_plan in ('pro1','pro2') then
   if not joining then
    select count(*) into v_count from public.strider_duels
    where creator_id=v_user and id<>new.id and status='open' and ends_at>now();
    if v_count>=v_limit then raise exception 'Pending duel invitations limit reached'; end if;
    continue;
   end if;
   v_count:=public.strider_duels_accepted_this_week(v_user,new.id);
   if v_count>=v_limit then raise exception 'Weekly duel quota reached'; end if;
  elsif not joining or v_user=new.opponent_id then

   select count(*) into v_count from public.strider_duels where id<>new.id
   and status in ('open','active') and ends_at>now() and v_user in (creator_id,opponent_id);
   if v_count>=v_limit then raise exception 'Duel plan limit reached'; end if;
  end if;
 end loop;
 return new;
end $$;

create or replace function public.strider_clan_challenge_check(p_clan uuid,p_target uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare lim int; used int; plan_id text;
begin
 if not public.strider_clan_member(p_clan) or p_target=auth.uid()
 or not exists(select from public.strider_clan_members where clan_id=p_clan and user_id=p_target)
 or public.strider_is_blocked(auth.uid(),p_target) then raise exception 'Invalid runner'; end if;
 plan_id:=public.strider_effective_plan(auth.uid());
 select duel_limit into lim from public.strider_plan_catalog where id=plan_id;
 if plan_id in ('pro1','pro2') then
  used:=public.strider_duels_accepted_this_week(auth.uid());
 else
  select count(*) into used from public.strider_duels
  where status in ('open','active') and ends_at>now() and auth.uid() in (creator_id,opponent_id);
 end if;
 return jsonb_build_object('allowed',used<coalesce(lim,0),'active',used,'limit',coalesce(lim,0));
end $$;

notify pgrst,'reload schema';
commit;
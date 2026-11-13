begin;
-- Additive migration. Historical balances, receipts and ownership remain intact.
alter table public.strider_plan_catalog drop constraint strider_plan_catalog_id_check;
alter table public.strider_plan_catalog add constraint strider_plan_catalog_id_check check(id in('basic','pro1','pro2','pro3'));
update public.strider_plan_catalog set name='PRO',weekly_boost_limit=3,frame='PRO1' where id='pro1';
update public.strider_plan_catalog set name='ELITE',weekly_boost_limit=5,frame='PRO2' where id='pro2';
insert into public.strider_plan_catalog values('pro3','LEGEND',14990,6,2,7,'PRO3');
alter table public.strider_wallet_ledger drop constraint strider_wallet_ledger_amount_check;
alter table public.strider_wallet_ledger add constraint strider_wallet_ledger_amount_check check(amount>=0);
alter table public.strider_run_boosts drop constraint strider_run_boosts_bonus_check;
alter table public.strider_run_boosts add constraint strider_run_boosts_bonus_check check(bonus>=0);
create table public.strider_frame_catalog(id text primary key, name text not null, price integer not null check(price>=0),rarity text not null);
insert into public.strider_frame_catalog values
('Branco','Largada Polar',500,'basica'),
('Verde','Verde Pista',600,'basica'),
('Azul','Horizonte Azul',750,'basica'),
('Rosa','Ritmo Rosa',900,'basica'),
('Laranja','Laranja Urbano',1000,'basica'),
('Violeta','Volta Violeta',1200,'basica'),
('Prata','Linha de Prata',1500,'basica'),
('Aqua','Pulso Aqua',2500,'especial'),
('Neon','Velocidade Neon',3000,'especial'),
('Cyber','Cyberpunk Sprint',4500,'especial'),
('Cromo','Cromo Noturno',3500,'especial'),
('Aurora','Aurora Runner',4000,'especial'),
('Eletrico','Sprint Elétrico',5000,'especial'),
('Oceano','Oceano Profundo',2750,'especial'),
('Magenta','Magenta Flash',3250,'especial'),
('Ouro','Maratonista Ouro',10000,'rara'),
('Fogo','Chama do Asfalto',12000,'rara'),
('Rubi','Rubi da Vitória',11000,'rara'),
('Titanio','Titânio Endurance',12500,'rara'),
('Solar','Coroa Solar',13500,'rara'),
('Obsidiana','Obsidiana Neon',14000,'rara'),
('Diamante','Diamante 42K',15000,'rara');

alter table public.strider_frame_catalog enable row level security;
grant select on public.strider_frame_catalog to authenticated;
create policy strider_frame_catalog_read on public.strider_frame_catalog for select to authenticated using(true);
create function public.strider_frame_allowed(p_user uuid,p_frame text) returns boolean
language sql stable security definer set search_path='' as $$
 select case when p_frame='PRO1' then public.strider_effective_plan(p_user) in('pro1','pro2','pro3')
 when p_frame='PRO2' then public.strider_effective_plan(p_user) in('pro2','pro3')
 when p_frame='PRO3' then public.strider_effective_plan(p_user)='pro3'
 else exists(select 1 from public.strider_profiles where user_id=p_user and p_frame=any(molduras_compradas))
 or (public.strider_effective_plan(p_user)='pro3' and exists(select 1 from public.strider_frame_catalog where id=p_frame)) end;
$$;
revoke all on function public.strider_frame_allowed(uuid,text) from public,anon,authenticated;
create or replace function public.strider_pro_frame_guard() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_frame_allowed(new.user_id,new.moldura_equipada) then
  raise exception 'Subscription or frame ownership required' using errcode='22023';end if;
 return new;
end; $$;
create function public.strider_equip_frame(p_frame text) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 perform public.strider_ensure_profile();
 perform 1 from public.strider_profiles where user_id=auth.uid() for update;
 if not public.strider_frame_allowed(auth.uid(),p_frame) then raise exception 'Frame unavailable';end if;
 update public.strider_profiles set moldura_equipada=p_frame where user_id=auth.uid();
end; $$;
revoke all on function public.strider_equip_frame(text) from public,anon;
grant execute on function public.strider_equip_frame(text) to authenticated;
create or replace function public.strider_entitlements() returns jsonb language plpgsql security definer set search_path='' as $$
declare p public.strider_plan_catalog;used integer;
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 select * into p from public.strider_plan_catalog where id=public.strider_effective_plan(auth.uid());
 update public.strider_profiles set moldura_equipada='Padrao' where user_id=auth.uid()
 and not public.strider_frame_allowed(auth.uid(),moldura_equipada);
 select count(*) into used from public.strider_run_boosts where user_id=auth.uid()
 and week_start=public.strider_period_start('week') and reason in('weekly_boost','pro1_manual','pro2_auto');
 return jsonb_build_object('plan',p.id,'name',p.name,'duel_limit',p.duel_limit,'multiplier',p.coin_multiplier,
 'boost_remaining',greatest(0,p.weekly_boost_limit-used),'weekly_boost_limit',p.weekly_boost_limit,'frame',p.frame);
end; $$;
create or replace function public.strider_record_run(
  p_id text, p_recorded_at timestamptz, p_distancia_km numeric,
  p_segundos_totais integer, p_rota jsonb
) returns public.strider_profiles
language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_profile public.strider_profiles;
  v_existing public.strider_runs;
  v_xp integer;
  v_level integer;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_id is null or length(p_id) not between 1 and 80
     or p_recorded_at is null or p_recorded_at > now() + interval '5 minutes'
     or p_distancia_km is null or not (p_distancia_km > 0 and p_distancia_km < 1000)
     or p_segundos_totais is null or p_segundos_totais not between 1 and 604800
     or p_rota is null or jsonb_typeof(p_rota) <> 'array'
     or pg_catalog.pg_column_size(p_rota) > 5000000 then
    raise exception 'Invalid run';
  end if;
  insert into public.strider_profiles(user_id) values (v_uid) on conflict do nothing;
  select * into strict v_profile from public.strider_profiles where user_id = v_uid for update;
  select * into v_existing from public.strider_runs where user_id = v_uid and id = p_id;
  if found then
    if v_existing.distancia_km <> p_distancia_km
       or v_existing.segundos_totais <> p_segundos_totais
       or v_existing.recorded_at <> p_recorded_at or v_existing.rota <> p_rota then
      raise exception 'Run id already used with different data';
    end if;
    return v_profile;
  end if;
  insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota)
    values (v_uid,p_id,p_recorded_at,p_distancia_km,p_segundos_totais,p_rota);
  insert into public.strider_wallet_ledger(user_id,run_id,amount) values (v_uid,p_id,floor(p_distancia_km)::integer*50);
  v_xp := v_profile.xp + 180;
  v_level := v_profile.nivel;
  while v_xp >= 500 and v_level < 99 loop
    v_xp := v_xp - 500;
    v_level := v_level + 1;
  end loop;
  update public.strider_profiles set
    moedas = moedas + floor(p_distancia_km)::integer*50, xp = v_xp, nivel = v_level,
    km_total = km_total + p_distancia_km, corridas = corridas + 1, updated_at = now()
    where user_id = v_uid returning * into v_profile;
  return v_profile;
end;
$$;
create or replace function public.strider_apply_operation(p_expected_user uuid, p_id uuid, p_kind text, p_payload jsonb)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_profile public.strider_profiles;
  v_existing public.strider_operations;
  v_price integer;
  v_frame text;
  v_name text;
  v_avatar text;
begin
  if v_uid is null or v_uid is distinct from p_expected_user then raise exception 'Authentication required'; end if;
  if p_id is null or p_kind is null or p_kind not in ('profile','buy_frame')
     or p_payload is null or jsonb_typeof(p_payload) <> 'object' then
    raise exception 'Invalid operation' using errcode = '22023';
  end if;
  perform public.strider_ensure_profile();
  select * into strict v_profile from public.strider_profiles where user_id=v_uid for update;
  select * into v_existing from public.strider_operations where user_id=v_uid and id=p_id;
  if found then
    if v_existing.kind <> p_kind or v_existing.payload <> p_payload then
      raise exception 'Operation id already used' using errcode = '22023';
    end if;
    return;
  end if;
  v_frame := p_payload->>'frame';
  if p_kind = 'buy_frame' then
    select price into v_price from public.strider_frame_catalog where id=v_frame;
    if v_price is null then raise exception 'Invalid frame' using errcode = '22023'; end if;
    if not (v_frame = any(v_profile.molduras_compradas)) and public.strider_effective_plan(v_uid)<>'pro3' then
      if v_profile.moedas < v_price then
        raise exception 'Insufficient coins' using errcode = 'P0001';
      end if;
      update public.strider_profiles set moedas=moedas-v_price,
        molduras_compradas=array_append(molduras_compradas,v_frame) where user_id=v_uid;
    end if;
  else
    v_name := btrim(p_payload->>'name');
    v_avatar := p_payload->>'avatar';
    if v_name is null or length(v_name) not between 1 and 80
       or v_avatar is null or length(v_avatar) not between 1 and 100
       or v_frame is null or not public.strider_frame_allowed(v_uid,v_frame) then
      raise exception 'Invalid profile' using errcode = '22023';
    end if;
    update public.strider_profiles set nome=v_name,avatar=v_avatar,moldura_equipada=v_frame
      where user_id=v_uid;
  end if;
  insert into public.strider_operations(user_id,id,kind,payload) values(v_uid,p_id,p_kind,p_payload);
end;
$$;

create or replace function public.strider_rc_apply(p_user uuid,p_token uuid,p_event text,p_snapshot_ms bigint,p_access jsonb) returns void
language plpgsql security definer set search_path='' as $$
declare s public.strider_rc_sync;plan text:=p_access->>'plan';frame text;start_at timestamptz;end_at timestamptz;provider text;env text;
begin
 if p_snapshot_ms is null or p_snapshot_ms<0 or p_snapshot_ms>extract(epoch from clock_timestamp()+interval '5 minutes')*1000
  or p_event is null or length(p_event) not between 1 and 255 then raise exception 'Invalid snapshot';end if;
 perform 1 from public.strider_profiles where user_id=p_user for update;
 if not found then return;end if;
 select * into s from public.strider_rc_sync where user_id=p_user for update;
 if not found or p_token is null or s.lease_token is null or s.lease_until is null
  or s.lease_token is distinct from p_token or s.lease_until<clock_timestamp() then raise exception 'Stale lease';end if;
 if exists(select 1 from public.strider_rc_events where user_id=p_user and event_id=p_event) then return;end if;
 if p_snapshot_ms<s.snapshot_ms then raise exception 'Stale snapshot';end if;
 if plan in('pro1','pro2','pro3') then
  provider:=p_access->>'provider';env:=p_access->>'environment';
  start_at:=(p_access->>'starts_at')::timestamptz;end_at:=(p_access->>'expires_at')::timestamptz;
  if provider not in('apple','googleplay') or provider is null or env not in('PRODUCTION','SANDBOX') or env is null
   or start_at is null or end_at is null or start_at>clock_timestamp()+interval '5 minutes' or end_at<=clock_timestamp() or end_at<=start_at
   or (env='SANDBOX' and not (select allow_sandbox from public.strider_rc_settings where id)) then raise exception 'Invalid native subscription';end if;
  if not (select enabled from public.strider_rc_settings where id) then raise exception 'Native purchases disabled';end if;
  insert into public.strider_subscriptions(user_id,plan,status,provider,reference,starts_at,expires_at,verified_at,source,environment)
  values(p_user,plan,'active',provider,'rc:'||p_user::text,start_at,end_at,clock_timestamp(),'revenuecat',env)
  on conflict(user_id) do update set plan=excluded.plan,status='active',provider=excluded.provider,reference=excluded.reference,
   starts_at=excluded.starts_at,expires_at=excluded.expires_at,verified_at=excluded.verified_at,source='revenuecat',environment=excluded.environment;
  frame:=case plan when 'pro1' then 'PRO1' when 'pro2' then 'PRO2' else 'PRO3' end;
  update public.strider_profiles set molduras_compradas=array_append(molduras_compradas,frame)
   where user_id=p_user and not(frame=any(molduras_compradas));
 elsif plan='basic' then
  update public.strider_subscriptions set status='expired',verified_at=clock_timestamp() where user_id=p_user and source='revenuecat';
 else raise exception 'Invalid plan';end if;
 update public.strider_profiles set moldura_equipada='Padrao' where user_id=p_user
  and not public.strider_frame_allowed(p_user,moldura_equipada);
 insert into public.strider_rc_events(event_id,user_id) values(p_event,p_user);
 update public.strider_rc_sync set snapshot_ms=p_snapshot_ms,last_fetch=clock_timestamp(),lease_token=null,lease_until=null where user_id=p_user;
end; $$;

-- The weekly budget counts selected, eligible sessions, including sub-km runs.
-- The profile lock serializes concurrent uploads and all plan changes.
create or replace function public.strider_submit_run_v2(p_expected_user uuid,p_id text,p_recorded_at timestamptz,p_distancia_km numeric,
 p_segundos_totais integer,p_rota jsonb,p_use_boost boolean default false) returns public.strider_profiles
language plpgsql security definer set search_path='' as $$
declare existed boolean;receipt public.strider_run_boosts;v_plan text;v_week timestamptz;v_bonus integer:=0;
 v_reason text:='base';used integer;result public.strider_profiles;sub public.strider_subscriptions;catalog public.strider_plan_catalog;
begin
 if auth.uid() is null or auth.uid() is distinct from p_expected_user or not public.strider_account_active() then raise exception 'Authentication required';end if;
 if p_use_boost is null then raise exception 'Invalid run' using errcode='22023';end if;
 perform public.strider_ensure_profile();
 perform 1 from public.strider_profiles where user_id=auth.uid() for update;
 existed:=exists(select 1 from public.strider_runs where user_id=auth.uid() and id=p_id);
 result:=public.strider_record_run(p_id,p_recorded_at,p_distancia_km,p_segundos_totais,p_rota);
 if existed then
  select * into receipt from public.strider_run_boosts where user_id=auth.uid() and run_id=p_id;
  if found and receipt.requested is distinct from p_use_boost then raise exception 'Run id already used with different data' using errcode='22023';end if;
  return result;
 end if;
 v_plan:=public.strider_effective_plan(auth.uid());
 v_week:=date_trunc('week',p_recorded_at at time zone 'America/Sao_Paulo') at time zone 'America/Sao_Paulo';
 select * into sub from public.strider_subscriptions where user_id=auth.uid();
 select * into catalog from public.strider_plan_catalog where id=v_plan;
 if p_use_boost then
  if v_plan<>'basic' and p_recorded_at>=sub.starts_at and p_recorded_at<sub.expires_at then
   select count(*) into used from public.strider_run_boosts where user_id=auth.uid() and week_start=v_week
     and reason in('weekly_boost','pro1_manual','pro2_auto');
   if used<catalog.weekly_boost_limit then
    v_bonus:=floor(floor(p_distancia_km)::integer*50*(catalog.coin_multiplier-1));v_reason:='weekly_boost';
   else v_reason:='weekly_limit';end if;
  else v_reason:='subscription_ineligible';end if;
 end if;
 insert into public.strider_run_boosts(user_id,run_id,requested,plan,week_start,bonus,reason)
 values(auth.uid(),p_id,p_use_boost,v_plan,v_week,v_bonus,v_reason);
 if v_bonus>0 then update public.strider_profiles set moedas=moedas+v_bonus where user_id=auth.uid();end if;
 select * into result from public.strider_profiles where user_id=auth.uid();
 return result;
end; $$;

-- Consumables have a separate activation gate, so subscriptions cannot silently
-- enable untested coin products. Receipts survive account deletion as tombstones.
alter table public.strider_rc_settings add column coins_enabled boolean not null default false;
alter table public.strider_profiles add column coin_debt bigint not null default 0 check(coin_debt>=0);
create table public.strider_store_receipts (
 store text not null check(store in('APP_STORE','PLAY_STORE')), environment text not null check(environment in('PRODUCTION','SANDBOX')),
 transaction_id text not null check(length(transaction_id) between 1 and 255),
 user_id uuid references public.strider_profiles(user_id) on delete set null,
 product_id text not null,amount integer not null check(amount>0),
 status text not null check(status in('granted','refunded')),created_at timestamptz not null default now(),
 primary key(store,environment,transaction_id)
);
alter table public.strider_store_receipts enable row level security;
revoke all on public.strider_store_receipts from public,anon,authenticated;
grant all on public.strider_store_receipts to service_role;
create function public.strider_store_options() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('coins_enabled',public.strider_account_active() and enabled and coins_enabled)
 from public.strider_rc_settings where id;
$$;
revoke all on function public.strider_store_options() from public,anon;
grant execute on function public.strider_store_options() to authenticated;

-- A refund cannot make the spendable balance negative; future earnings repay
-- any already-spent part of the refunded purchase before becoming spendable.
create function public.strider_coin_debt_guard() returns trigger language plpgsql set search_path='' as $$
declare gain bigint;repaid bigint;
begin
 gain:=new.moedas-old.moedas;
 if gain>0 and old.coin_debt>0 then
  repaid:=least(gain,old.coin_debt);new.moedas:=new.moedas-repaid;new.coin_debt:=old.coin_debt-repaid;
 end if;
 return new;
end; $$;
create trigger strider_coin_debt_guard before update of moedas on public.strider_profiles
 for each row execute function public.strider_coin_debt_guard();
revoke all on function public.strider_coin_debt_guard() from public,anon,authenticated;

create function public.strider_store_credit(p_user uuid,p_store text,p_environment text,p_transaction text,p_product text,p_refund boolean default false)
returns void language plpgsql security definer set search_path='' as $$
declare amount integer;receipt public.strider_store_receipts;balance bigint;settings public.strider_rc_settings;
begin
 select * into settings from public.strider_rc_settings where id;
 if not settings.enabled or (p_environment='SANDBOX' and not settings.allow_sandbox) then raise exception 'Billing disabled';end if;
 if p_store is null or p_store not in('APP_STORE','PLAY_STORE') or p_environment is null
 or p_environment not in('PRODUCTION','SANDBOX') or p_transaction is null or length(p_transaction) not between 1 and 255
 or p_refund is null then raise exception 'Invalid store transaction';end if;
 amount:=case p_product when 'strider_coins_150' then 150 when 'strider_coins_500' then 500
 when 'strider_coins_2000' then 2000 when 'strider_coins_5000' then 5000 when 'legend_renewal' then 6000 else null end;
 if amount is null or (p_product<>'legend_renewal' and not settings.coins_enabled) then raise exception 'Product disabled';end if;
 -- Global transaction lock also serializes a transfer to another App User ID.
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_store||':'||p_environment||':'||p_transaction,0));
 select * into receipt from public.strider_store_receipts where store=p_store and environment=p_environment and transaction_id=p_transaction;
 if found then
  if receipt.product_id<>p_product then raise exception 'Transaction product mismatch';end if;
  if receipt.status='refunded' or not p_refund then return;end if;
  p_user:=receipt.user_id;
  update public.strider_store_receipts set status='refunded' where store=p_store and environment=p_environment and transaction_id=p_transaction;
 else
  if not exists(select 1 from public.strider_profiles where user_id=p_user) then return;end if;
  insert into public.strider_store_receipts(store,environment,transaction_id,user_id,product_id,amount,status)
  values(p_store,p_environment,p_transaction,p_user,p_product,amount,case when p_refund then 'refunded' else 'granted' end);
  if p_refund then return;end if;
 end if;
 select moedas into balance from public.strider_profiles where user_id=p_user for update;
 if not found then return;end if;
 if p_refund then
  update public.strider_profiles set moedas=greatest(0,moedas-amount),coin_debt=coin_debt+greatest(0,amount-balance) where user_id=p_user;
 else
  update public.strider_profiles set moedas=moedas+amount where user_id=p_user;
 end if;
end; $$;
revoke all on function public.strider_store_credit(uuid,text,text,text,text,boolean) from public,anon,authenticated;
grant execute on function public.strider_store_credit(uuid,text,text,text,text,boolean) to service_role;
notify pgrst,'reload schema';
commit;

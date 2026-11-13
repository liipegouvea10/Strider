begin;
lock table public.strider_profiles,public.strider_duels in share row exclusive mode;
update public.strider_rc_settings set enabled=false,coins_enabled=false;
alter table public.strider_profiles add column crystals bigint not null default 0 check(crystals>=0), add column crystal_debt bigint not null default 0 check(crystal_debt>=0), add column coins bigint generated always as (moedas) stored;
-- Snapshot retained for audit; no public/client access.
create table public.strider_currency_migration as select user_id,moedas as legacy_balance,coin_debt,now() as migrated_at from public.strider_profiles;
alter table public.strider_currency_migration add foreign key(user_id) references public.strider_profiles(user_id) on delete cascade;
alter table public.strider_currency_migration enable row level security;
revoke all on public.strider_currency_migration from public,anon,authenticated;
-- Return old escrow to the premium wallet, never to new Honra.
update public.strider_profiles p set crystals=p.moedas+coalesce((select sum(d.stake) from public.strider_duels d where d.status in('open','active') and (d.creator_id=p.user_id or d.opponent_id=p.user_id)),0),crystal_debt=coin_debt,moedas=0,coin_debt=0;
update public.strider_duels set status='cancelled' where status in('open','active');
update public.strider_plan_catalog set coin_multiplier=1,weekly_boost_limit=0;
drop trigger strider_coin_debt_guard on public.strider_profiles;

create function public.strider_crystal_debt_guard() returns trigger language plpgsql set search_path='' as $$
declare repaid bigint;begin
 if new.crystals>old.crystals and old.crystal_debt>0 then
 repaid:=least(new.crystals-old.crystals,old.crystal_debt);new.crystals:=new.crystals-repaid;new.crystal_debt:=old.crystal_debt-repaid;end if;return new;end;$$;
create trigger strider_crystal_debt_guard before update of crystals on public.strider_profiles for each row execute function public.strider_crystal_debt_guard();
alter table public.strider_frame_catalog add column currency text not null default 'crystals' check(currency='crystals');
alter table public.strider_plan_catalog add column monthly_crystals integer not null default 0;
update public.strider_plan_catalog set monthly_crystals=case id when 'pro1' then 1000 when 'pro2' then 3000 when 'pro3' then 6000 else 0 end;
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
  if v_uid is null or v_uid is distinct from p_expected_user or not public.strider_account_active() then raise exception 'Authentication required'; end if;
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
    if p_payload->>'currency' is distinct from 'crystals' then raise exception 'Refresh required: crystals shop' using errcode='22023';end if;
    select price into v_price from public.strider_frame_catalog where id=v_frame;
    if p_payload ? 'expected_price' and (p_payload->>'expected_price')::integer is distinct from v_price then raise exception 'Frame price changed; refresh catalog' using errcode='22023';end if;
    if v_price is null then raise exception 'Invalid frame' using errcode = '22023'; end if;
    if not (v_frame = any(v_profile.molduras_compradas)) and public.strider_effective_plan(v_uid)<>'pro3' then
      if v_profile.crystals < v_price then
        raise exception 'Insufficient crystals' using errcode = 'P0001';
      end if;
      update public.strider_profiles set crystals=crystals-v_price,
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


create or replace function public.strider_store_credit(p_user uuid,p_store text,p_environment text,p_transaction text,p_product text,p_refund boolean default false)
returns void language plpgsql security definer set search_path='' as $$
declare amount integer;receipt public.strider_store_receipts;balance bigint;settings public.strider_rc_settings;
begin
 select * into settings from public.strider_rc_settings where id;
 if not settings.enabled or (p_environment='SANDBOX' and not settings.allow_sandbox) then raise exception 'Billing disabled';end if;
 if p_store is null or p_store not in('APP_STORE','PLAY_STORE') or p_environment is null
 or p_environment not in('PRODUCTION','SANDBOX') or p_transaction is null or length(p_transaction) not between 1 and 255
 or p_refund is null then raise exception 'Invalid store transaction';end if;
 amount:=case p_product when 'strider_coins_150' then 150 when 'strider_coins_500' then 500
 when 'strider_coins_2000' then 2000 when 'strider_coins_5000' then 5000 when 'pro1_renewal' then 1000 when 'pro2_renewal' then 3000 when 'legend_renewal' then 6000 else null end;
 if amount is null or (p_product not in('pro1_renewal','pro2_renewal','legend_renewal') and not settings.coins_enabled) then raise exception 'Product disabled';end if;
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
 select crystals into balance from public.strider_profiles where user_id=p_user for update;
 if not found then return;end if;
 if p_refund then
  update public.strider_profiles set crystals=greatest(0,crystals-amount),crystal_debt=crystal_debt+greatest(0,amount-balance) where user_id=p_user;
 else
  update public.strider_profiles set crystals=crystals+amount where user_id=p_user;
 end if;
end; $$;
revoke all on function public.strider_store_credit(uuid,text,text,text,text,boolean) from public,anon,authenticated;
grant execute on function public.strider_store_credit(uuid,text,text,text,text,boolean) to service_role;
notify pgrst,'reload schema';

notify pgrst,'reload schema';
commit;

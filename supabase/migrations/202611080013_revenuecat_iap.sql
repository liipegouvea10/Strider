begin;
-- O checkout legado permanece fechado, inclusive para clientes antigos.
update public.strider_checkout_settings set enabled=false,allow_android=false,allow_ios=false,allow_web=false,pix_enabled=false;
create or replace function public.strider_checkout_options(p_platform text) returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object('enabled',false,'card',false,'pix',false,'provider','native_iap');
$$;
create or replace function public.strider_claim_checkout(p_user uuid,p_request uuid,p_plan text,p_method text) returns jsonb
language plpgsql security definer set search_path='' as $$
begin raise exception 'External checkout disabled; use native purchases';end; $$;
revoke execute on function public.strider_apply_subscription(uuid,text,text,text,timestamptz,timestamptz,text,timestamptz),
 public.strider_revoke_subscription(uuid,text,text,timestamptz),public.strider_claim_checkout(uuid,uuid,text,text) from service_role;

alter table public.strider_subscriptions add column source text not null default 'legacy' check(source in('legacy','revenuecat'));
alter table public.strider_subscriptions add column environment text not null default 'PRODUCTION' check(environment in('PRODUCTION','SANDBOX'));
create table public.strider_rc_settings (
 id boolean primary key default true check(id), enabled boolean not null default false,
 allow_sandbox boolean not null default false
);
insert into public.strider_rc_settings(id) values(true);
create table public.strider_rc_sync (
 user_id uuid primary key references public.strider_profiles(user_id) on delete cascade,
 lease_token uuid,lease_until timestamptz,last_fetch timestamptz,
 snapshot_ms bigint not null default 0
);
create table public.strider_rc_events (
 event_id text not null,user_id uuid not null references public.strider_profiles(user_id) on delete cascade,
 processed_at timestamptz not null default now(),primary key(event_id,user_id)
);
alter table public.strider_rc_settings enable row level security;
alter table public.strider_rc_sync enable row level security;
alter table public.strider_rc_events enable row level security;
revoke all on public.strider_rc_settings,public.strider_rc_sync,public.strider_rc_events from public,anon,authenticated;
grant all on public.strider_rc_settings,public.strider_rc_sync,public.strider_rc_events to service_role;

create function public.strider_iap_options(p_platform text) returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object('enabled',public.strider_account_active() and enabled and p_platform in('android','ios'),'provider','revenuecat')
 from public.strider_rc_settings where id;
$$;
revoke all on function public.strider_iap_options(text) from public,anon;
grant execute on function public.strider_iap_options(text) to authenticated;

-- Serializa a consulta remota por usuário, sem manter transação aberta no HTTP.
create function public.strider_rc_claim(p_user uuid,p_token uuid,p_event text,p_refresh boolean default false) returns text
language plpgsql security definer set search_path='' as $$
declare s public.strider_rc_sync;
begin
 if p_token is null or p_event is null or length(p_event) not between 1 and 255 then raise exception 'Invalid claim';end if;
 perform 1 from public.strider_profiles where user_id=p_user for update;
 if not found then return 'missing';end if;
 if exists(select 1 from public.strider_rc_events where user_id=p_user and event_id=p_event) then return 'done';end if;
 insert into public.strider_rc_sync(user_id) values(p_user) on conflict do nothing;
 select * into s from public.strider_rc_sync where user_id=p_user for update;
 if s.lease_until>clock_timestamp() then return 'busy';end if;
 if p_refresh and s.last_fetch>clock_timestamp()-interval '15 seconds' then return 'cooldown';end if;
 update public.strider_rc_sync set lease_token=p_token,lease_until=clock_timestamp()+interval '45 seconds' where user_id=p_user;
 return 'claimed';
end; $$;
create function public.strider_rc_release(p_user uuid,p_token uuid) returns void
language sql security definer set search_path='' as $$
 update public.strider_rc_sync set lease_token=null,lease_until=null where user_id=p_user and lease_token=p_token;
$$;
create function public.strider_rc_apply(p_user uuid,p_token uuid,p_event text,p_snapshot_ms bigint,p_access jsonb) returns void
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
 if plan in('pro1','pro2') then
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
  frame:=case plan when 'pro1' then 'PRO1' else 'PRO2' end;
  update public.strider_profiles set molduras_compradas=array_append(molduras_compradas,frame)
   where user_id=p_user and not(frame=any(molduras_compradas));
 elsif plan='basic' then
  update public.strider_subscriptions set status='expired',verified_at=clock_timestamp() where user_id=p_user and source='revenuecat';
 else raise exception 'Invalid plan';end if;
 update public.strider_profiles set moldura_equipada='Padrao' where user_id=p_user
  and ((moldura_equipada='PRO2' and public.strider_effective_plan(p_user)<>'pro2')
    or (moldura_equipada='PRO1' and public.strider_effective_plan(p_user)='basic'));
 insert into public.strider_rc_events(event_id,user_id) values(p_event,p_user);
 update public.strider_rc_sync set snapshot_ms=p_snapshot_ms,last_fetch=clock_timestamp(),lease_token=null,lease_until=null where user_id=p_user;
end; $$;
revoke all on function public.strider_rc_claim(uuid,uuid,text,boolean),public.strider_rc_release(uuid,uuid),
 public.strider_rc_apply(uuid,uuid,text,bigint,jsonb) from public,anon,authenticated;
grant execute on function public.strider_rc_claim(uuid,uuid,text,boolean),public.strider_rc_release(uuid,uuid),
 public.strider_rc_apply(uuid,uuid,text,bigint,jsonb) to service_role;
notify pgrst,'reload schema';
commit;

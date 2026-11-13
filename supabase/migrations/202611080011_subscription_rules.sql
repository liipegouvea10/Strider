begin;
-- Somente um backend que verificou o provedor pode alterar direitos PRO.
create function public.strider_apply_subscription(p_user uuid,p_plan text,p_provider text,p_reference text,
 p_starts_at timestamptz,p_expires_at timestamptz,p_event_id text,p_observed_at timestamptz default now()) returns void
language plpgsql security definer set search_path='' as $$
declare v_frame text;v_existing public.strider_subscriptions;
begin
 if p_plan not in('pro1','pro2') or p_provider not in('apple','googleplay','stripe','mercadopago')
 or p_reference is null or length(p_reference)<1 or p_event_id is null or p_expires_at<=p_starts_at
 or p_expires_at<=now() or p_observed_at>now()+interval '1 minute' then raise exception 'Invalid subscription';end if;
 perform 1 from public.strider_profiles where user_id=p_user for update;
 if not found then raise exception 'User missing';end if;
 if exists(select 1 from public.strider_subscriptions where provider=p_provider and reference=p_reference and user_id<>p_user) then raise exception 'Subscription belongs to another user';end if;
 insert into public.strider_billing_events(provider,event_id,user_id) values(p_provider,p_event_id,p_user) on conflict do nothing;
 if not found then return;end if;
 select * into v_existing from public.strider_subscriptions where user_id=p_user;
 if found and v_existing.verified_at>p_observed_at then return;end if;
 insert into public.strider_subscriptions(user_id,plan,status,provider,reference,starts_at,expires_at,verified_at)
 values(p_user,p_plan,'active',p_provider,p_reference,p_starts_at,p_expires_at,p_observed_at)
 on conflict(user_id) do update set plan=excluded.plan,status=excluded.status,provider=excluded.provider,
 reference=excluded.reference,starts_at=excluded.starts_at,expires_at=excluded.expires_at,verified_at=excluded.verified_at;
 v_frame:=case when p_plan='pro1' then 'PRO1' else 'PRO2' end;
 update public.strider_profiles set molduras_compradas=array_append(molduras_compradas,v_frame)
 where user_id=p_user and not(v_frame=any(molduras_compradas));
end; $$;
create function public.strider_revoke_subscription(p_user uuid,p_reference text,p_event_id text,p_observed_at timestamptz default now()) returns void
language plpgsql security definer set search_path='' as $$
begin
 perform 1 from public.strider_profiles where user_id=p_user for update;
 insert into public.strider_billing_events(provider,event_id,user_id) values('stripe',p_event_id,p_user) on conflict do nothing;
 if not found then return;end if;
 update public.strider_subscriptions set status='revoked',verified_at=p_observed_at
 where user_id=p_user and reference=p_reference and verified_at<=p_observed_at;
 update public.strider_profiles set moldura_equipada='Padrao' where user_id=p_user
 and moldura_equipada in('PRO1','PRO2') and public.strider_effective_plan(p_user)='basic';
end; $$;
revoke all on function public.strider_apply_subscription(uuid,text,text,text,timestamptz,timestamptz,text,timestamptz),
 public.strider_revoke_subscription(uuid,text,text,timestamptz) from public,anon,authenticated;
grant execute on function public.strider_apply_subscription(uuid,text,text,text,timestamptz,timestamptz,text,timestamptz),
 public.strider_revoke_subscription(uuid,text,text,timestamptz) to service_role;

create function public.strider_pro_frame_guard() returns trigger language plpgsql security definer set search_path='' as $$
declare plan text:=public.strider_effective_plan(new.user_id);
begin
 if (new.moldura_equipada='PRO1' and plan not in('pro1','pro2')) or (new.moldura_equipada='PRO2' and plan<>'pro2') then
  raise exception 'Subscription required' using errcode='22023';end if;
 return new;
end; $$;
revoke all on function public.strider_pro_frame_guard() from public,anon,authenticated;
create trigger strider_pro_frame_guard before update of moldura_equipada on public.strider_profiles
for each row execute function public.strider_pro_frame_guard();

create function public.strider_duel_plan_limit() returns trigger language plpgsql security definer set search_path='' as $$
declare v_user uuid;v_limit integer;v_count integer;
begin
 if new.status not in('open','active') or new.ends_at<=now() then return new;end if;
 if tg_op='INSERT' then v_user:=new.creator_id;
 elsif old.status='open' and new.status='active' then v_user:=new.opponent_id;
 else return new;end if;
 perform 1 from public.strider_profiles where user_id=v_user for update;
 select duel_limit into v_limit from public.strider_plan_catalog where id=public.strider_effective_plan(v_user);
 select count(*) into v_count from public.strider_duels where id<>new.id and status in('open','active') and ends_at>now()
 and v_user in(creator_id,opponent_id);
 if v_count>=v_limit then raise exception 'Duel plan limit reached';end if;
 return new;
end; $$;
revoke all on function public.strider_duel_plan_limit() from public,anon,authenticated;
create trigger strider_duel_plan_limit before insert or update of status,opponent_id on public.strider_duels
for each row execute function public.strider_duel_plan_limit();

create function public.strider_submit_run_v2(p_expected_user uuid,p_id text,p_recorded_at timestamptz,p_distancia_km numeric,
 p_segundos_totais integer,p_rota jsonb,p_use_boost boolean default false) returns public.strider_profiles
language plpgsql security definer set search_path='' as $$
declare existed boolean;receipt public.strider_run_boosts;v_plan text;v_week timestamptz;v_bonus integer:=0;
 v_reason text:='base';used integer;result public.strider_profiles;s public.strider_subscriptions;
begin
 if auth.uid() is null or auth.uid() is distinct from p_expected_user or not public.strider_account_active() then raise exception 'Authentication required';end if;
 if p_use_boost is null then raise exception 'Invalid run' using errcode='22023';end if;
 perform public.strider_ensure_profile();
 perform 1 from public.strider_profiles where user_id=auth.uid() for update;
 existed:=exists(select 1 from public.strider_runs where user_id=auth.uid() and id=p_id);
 -- A função original mantém a validação, o XP e a recompensa base de 120 moedas.
 result:=public.strider_record_run(p_id,p_recorded_at,p_distancia_km,p_segundos_totais,p_rota);
 if existed then
  select * into receipt from public.strider_run_boosts where user_id=auth.uid() and run_id=p_id;
  if found and receipt.requested is distinct from p_use_boost then raise exception 'Run id already used with different data' using errcode='22023';end if;
  return result;
 end if;
 v_plan:=public.strider_effective_plan(auth.uid());
 v_week:=date_trunc('week',p_recorded_at at time zone 'America/Sao_Paulo') at time zone 'America/Sao_Paulo';
 select * into s from public.strider_subscriptions where user_id=auth.uid();
 if v_plan<>'basic' and p_recorded_at>=s.starts_at and p_recorded_at<s.expires_at and p_recorded_at<=now()+interval '5 minutes' then
  if v_plan='pro2' then v_bonus:=120;v_reason:='pro2_auto';
  elsif p_use_boost then
   select count(*) into used from public.strider_run_boosts where user_id=auth.uid() and week_start=v_week and bonus=60;
   if used<2 then v_bonus:=60;v_reason:='pro1_manual';else v_reason:='weekly_limit';end if;
  end if;
 elsif p_use_boost then v_reason:='subscription_ineligible';end if;
 insert into public.strider_run_boosts(user_id,run_id,requested,plan,week_start,bonus,reason)
 values(auth.uid(),p_id,p_use_boost,v_plan,v_week,v_bonus,v_reason);
 if v_bonus>0 then update public.strider_profiles set moedas=moedas+v_bonus where user_id=auth.uid();end if;
 select * into result from public.strider_profiles where user_id=auth.uid();
 return result;
end; $$;
revoke all on function public.strider_submit_run_v2(uuid,text,timestamptz,numeric,integer,jsonb,boolean) from public,anon;
grant execute on function public.strider_submit_run_v2(uuid,text,timestamptz,numeric,integer,jsonb,boolean) to authenticated;

create or replace function public.strider_sync_page(p_before_date timestamptz default null,p_before_id text default null,p_limit integer default 25)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('profile',(select to_jsonb(p) from public.strider_profiles p where p.user_id=auth.uid()),
 'runs',coalesce((select jsonb_agg(to_jsonb(r) order by r.recorded_at desc,r.id desc) from (
  select a.*,b.requested as boost_requested,b.bonus as coin_bonus from public.strider_runs a
  left join public.strider_run_boosts b on b.user_id=a.user_id and b.run_id=a.id
  where a.user_id=auth.uid() and (p_before_date is null or (a.recorded_at,a.id)<(p_before_date,p_before_id))
  order by a.recorded_at desc,a.id desc limit greatest(1,least(coalesce(p_limit,25),50))
 )r),'[]'::jsonb));
$$;

create table public.strider_checkout_settings (
 id boolean primary key default true check(id),enabled boolean not null default false,
 stripe_pro1_product text,stripe_pro1_price text,stripe_pro2_product text,stripe_pro2_price text,
 allow_android boolean not null default false,allow_ios boolean not null default false,allow_web boolean not null default false,
 pix_enabled boolean not null default false
);
insert into public.strider_checkout_settings(id) values(true);
alter table public.strider_checkout_settings enable row level security;
revoke all on public.strider_checkout_settings from public,anon,authenticated;
create function public.strider_checkout_options(p_platform text) returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('enabled',public.strider_account_active() and enabled and case p_platform when 'android' then allow_android when 'ios' then allow_ios when 'web' then allow_web else false end,
 'card',true,'pix',pix_enabled,'provider','stripe') from public.strider_checkout_settings where id;
$$;
revoke all on function public.strider_checkout_options(text) from public,anon;
grant execute on function public.strider_checkout_options(text) to authenticated;
create table public.strider_billing_customers(
 user_id uuid primary key references public.strider_profiles(user_id) on delete cascade,customer_id text not null unique
);
create table public.strider_checkout_requests(
 id uuid primary key,user_id uuid not null references public.strider_profiles(user_id) on delete cascade,
 plan text not null check(plan in('pro1','pro2')),method text not null check(method in('card','pix')),
 state text not null default 'pending' check(state in('pending','completed','expired')),
 session_id text unique,created_at timestamptz not null default now(),expires_at timestamptz not null default now()+interval '30 minutes'
);
create unique index strider_pending_checkout on public.strider_checkout_requests(user_id) where state='pending';
alter table public.strider_billing_customers enable row level security;
alter table public.strider_checkout_requests enable row level security;
revoke all on public.strider_billing_customers,public.strider_checkout_requests from public,anon,authenticated;
create function public.strider_claim_checkout(p_user uuid,p_request uuid,p_plan text,p_method text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare v_request public.strider_checkout_requests;
begin
 if p_plan not in('pro1','pro2') or p_method not in('card','pix') then raise exception 'Invalid checkout';end if;
 perform 1 from public.strider_profiles where user_id=p_user for update;
 if not found then raise exception 'User missing';end if;
 if public.strider_effective_plan(p_user)<>'basic' then raise exception 'Manage existing subscription';end if;
 update public.strider_checkout_requests set state='expired' where user_id=p_user and state='pending' and expires_at<=now();
 select * into v_request from public.strider_checkout_requests where user_id=p_user and state='pending';
 if found then
  if v_request.plan<>p_plan or v_request.method<>p_method then raise exception 'Checkout already in progress';end if;
  return to_jsonb(v_request);
 end if;
 insert into public.strider_checkout_requests(id,user_id,plan,method) values(p_request,p_user,p_plan,p_method) returning * into v_request;
 return to_jsonb(v_request);
end; $$;
revoke all on function public.strider_claim_checkout(uuid,uuid,text,text) from public,anon,authenticated;
grant execute on function public.strider_claim_checkout(uuid,uuid,text,text) to service_role;
grant all on public.strider_checkout_settings,public.strider_checkout_requests,public.strider_billing_customers,
 public.strider_subscriptions,public.strider_billing_events,public.strider_run_boosts to service_role;
update public.strider_checkout_settings set
 stripe_pro1_product='prod_ValQzCdcaJLd88',stripe_pro1_price='price_1UZZtq6Wclkq0yOXwC7UDLTj',
 stripe_pro2_product='prod_ValT8FQfHYkBNa',stripe_pro2_price='price_1UZZw46Wclkq0yOXTGSSnxdn'
where id;
notify pgrst,'reload schema';
commit;

begin;
create table public.strider_plan_catalog (
 id text primary key check(id in('basic','pro1','pro2')),name text not null,
 monthly_cents integer not null,duel_limit integer not null,coin_multiplier numeric not null,
 weekly_boost_limit integer,frame text
);
insert into public.strider_plan_catalog values
 ('basic','Básico',0,1,1,0,null),('pro1','PRO 1',3990,3,1.5,2,'PRO1'),('pro2','PRO 2',7990,6,2,null,'PRO2');
create table public.strider_subscriptions (
 user_id uuid primary key references public.strider_profiles(user_id) on delete cascade,
 plan text not null references public.strider_plan_catalog(id),status text not null check(status in('active','expired','revoked')),
 provider text not null check(provider in('apple','googleplay','stripe','mercadopago')),
 reference text not null,starts_at timestamptz not null,expires_at timestamptz not null,
 verified_at timestamptz not null default now(),unique(provider,reference),check(expires_at>starts_at)
);
create table public.strider_billing_events (
 provider text not null,event_id text not null,user_id uuid references public.strider_profiles(user_id) on delete cascade,
 received_at timestamptz not null default now(),primary key(provider,event_id)
);
create table public.strider_run_boosts (
 user_id uuid not null,run_id text not null,requested boolean not null,plan text not null,
 week_start timestamptz not null,bonus integer not null check(bonus in(0,60,120)),
 reason text not null,created_at timestamptz not null default now(),primary key(user_id,run_id),
 foreign key(user_id,run_id) references public.strider_runs(user_id,id) on delete cascade
);
create index strider_boost_week on public.strider_run_boosts(user_id,week_start) where bonus>0;
alter table public.strider_plan_catalog enable row level security;
alter table public.strider_subscriptions enable row level security;
alter table public.strider_billing_events enable row level security;
alter table public.strider_run_boosts enable row level security;
revoke all on public.strider_plan_catalog,public.strider_subscriptions,public.strider_billing_events,public.strider_run_boosts from public,anon,authenticated;
grant select on public.strider_plan_catalog,public.strider_subscriptions,public.strider_run_boosts to authenticated;
create policy strider_plan_read on public.strider_plan_catalog for select to authenticated using(true);
create policy strider_sub_read on public.strider_subscriptions for select to authenticated using(user_id=auth.uid());
create policy strider_boost_read on public.strider_run_boosts for select to authenticated using(user_id=auth.uid());

create function public.strider_effective_plan(p_user uuid) returns text
language sql stable security definer set search_path='' as $$
 select coalesce((select plan from public.strider_subscriptions where user_id=p_user and status='active'
 and starts_at<=now() and expires_at>now()),'basic');
$$;
revoke all on function public.strider_effective_plan(uuid) from public,anon,authenticated;
create function public.strider_entitlements() returns jsonb
language plpgsql security definer set search_path='' as $$
declare p public.strider_plan_catalog;used integer;v_week timestamptz;
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 select * into p from public.strider_plan_catalog where id=public.strider_effective_plan(auth.uid());
 update public.strider_profiles set moldura_equipada='Padrao' where user_id=auth.uid()
 and ((moldura_equipada='PRO1' and p.id='basic') or (moldura_equipada='PRO2' and p.id<>'pro2'));
 v_week:=public.strider_period_start('week');
 select count(*) into used from public.strider_run_boosts where user_id=auth.uid() and week_start=v_week and bonus=60;
 return jsonb_build_object('plan',p.id,'name',p.name,'duel_limit',p.duel_limit,'multiplier',p.coin_multiplier,
 'boost_remaining',case when p.id='pro1' then greatest(0,2-used) else 0 end,'weekly_boost_limit',p.weekly_boost_limit,
 'frame',p.frame,'expires_at',(select expires_at from public.strider_subscriptions where user_id=auth.uid()));
end; $$;
revoke all on function public.strider_entitlements() from public,anon;
grant execute on function public.strider_entitlements() to authenticated;

create function public.strider_ranking(p_scope text default 'global',p_period text default 'week',p_metric text default 'distance',p_clan uuid default null) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare v_clan uuid:=p_clan;result jsonb;
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 if p_scope not in('friends','clan','global','pro') or p_period not in('day','week','month','all')
 or p_metric not in('distance','pace','time','runs') then raise exception 'Invalid ranking';end if;
 if p_scope='clan' then
  if v_clan is null then select clan_id into v_clan from public.strider_clan_members where user_id=auth.uid() order by joined_at,clan_id limit 1;end if;
  if v_clan is not null and not exists(select 1 from public.strider_clan_members where user_id=auth.uid() and clan_id=v_clan) then raise exception 'Clan membership required';end if;
 end if;
 with totals as (
  select p.user_id,p.nome as name,p.avatar,p.moldura_equipada as frame,
  sum(r.distancia_km) km,sum(r.segundos_totais) seconds,count(*) runs,
  sum(r.segundos_totais)/sum(r.distancia_km) pace
  from public.strider_profiles p join public.strider_runs r on r.user_id=p.user_id
  and r.recorded_at>=public.strider_period_start(p_period) and r.recorded_at<=now()
  where (p_scope='global'
   or (p_scope='friends' and (p.user_id=auth.uid() or public.strider_are_friends(p.user_id,auth.uid())))
   or (p_scope='clan' and exists(select 1 from public.strider_clan_members m where m.user_id=p.user_id and m.clan_id=v_clan))
   or (p_scope='pro' and public.strider_effective_plan(p.user_id)<>'basic'))
  group by p.user_id,p.nome,p.avatar,p.moldura_equipada
 ), ranked as (
  select *,row_number() over(order by case when p_metric='distance' then km end desc,
   case when p_metric='pace' then pace end asc,case when p_metric='time' then seconds end desc,
   case when p_metric='runs' then runs end desc,user_id) as position,user_id=auth.uid() as is_me from totals
 ) select jsonb_build_object('items',coalesce((select jsonb_agg(to_jsonb(ranked) order by position) from ranked where position<=10),'[]'::jsonb),
  'me',(select to_jsonb(ranked) from ranked where user_id=auth.uid()),'clan_id',v_clan,
  'clans',coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'name',c.name) order by c.name,c.id)
   from public.strider_clans c join public.strider_clan_members m on m.clan_id=c.id where m.user_id=auth.uid()),'[]'::jsonb)) into result;
 return result;
end; $$;
revoke all on function public.strider_ranking(text,text,text,uuid) from public,anon;
grant execute on function public.strider_ranking(text,text,text,uuid) to authenticated;
notify pgrst,'reload schema';
commit;

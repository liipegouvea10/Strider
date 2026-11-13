begin;
create table public.strider_promotional_access (
 user_id uuid primary key references public.strider_profiles(user_id) on delete cascade,
 plan text not null references public.strider_plan_catalog(id) check(plan in ('pro1','pro2','pro3')),
 starts_at timestamptz not null default now(),expires_at timestamptz not null,
 reason text not null,check(expires_at>starts_at)
);
alter table public.strider_promotional_access enable row level security;
revoke all on public.strider_promotional_access from public,anon,authenticated;
grant select on public.strider_promotional_access to authenticated;
create policy promo_self on public.strider_promotional_access for select to authenticated using(user_id=auth.uid());
grant all on public.strider_promotional_access to service_role;
create or replace function public.strider_effective_plan(p_user uuid) returns text language sql stable security definer set search_path='' as $$
 select coalesce((select c.id from public.strider_plan_catalog c join (
  select plan from public.strider_subscriptions where user_id=p_user and status='active' and starts_at<=now() and expires_at>now()
  union all select plan from public.strider_promotional_access where user_id=p_user and starts_at<=now() and expires_at>now()
 ) a on a.plan=c.id order by c.monthly_cents desc limit 1),'basic');
$$;
revoke all on function public.strider_effective_plan(uuid) from public,anon,authenticated;
notify pgrst,'reload schema';
commit;

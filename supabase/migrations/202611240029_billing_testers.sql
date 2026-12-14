begin;
create table public.strider_billing_testers (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table public.strider_billing_testers enable row level security;
revoke all on public.strider_billing_testers from public, anon, authenticated;
grant select on public.strider_billing_testers to service_role;
alter table public.strider_rc_settings add column testers_only boolean not null default false;

create or replace function public.strider_frame_sales_enabled() returns boolean
language sql stable security definer set search_path='' as $$
  select enabled and frame_sales_enabled and public.strider_account_active()
    and (not testers_only or exists (
      select from public.strider_billing_testers where user_id=auth.uid()
    ))
  from public.strider_rc_settings where id;
$$;

create or replace function public.strider_iap_options(p_platform text) returns jsonb
language sql stable security definer set search_path='' as $$
  select jsonb_build_object('provider','revenuecat','enabled',
    public.strider_account_active() and enabled and p_platform in ('android','ios')
    and (not testers_only or (p_platform='android' and exists (
      select from public.strider_billing_testers where user_id=auth.uid()
    ))))
  from public.strider_rc_settings where id;
$$;
notify pgrst,'reload schema';
commit;

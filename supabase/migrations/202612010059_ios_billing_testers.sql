begin;

create or replace function public.strider_iap_options(p_platform text) returns jsonb
language sql stable security definer set search_path='' as $$
  select jsonb_build_object(
    'provider', 'revenuecat',
    'enabled', public.strider_account_active() and enabled
      and p_platform in ('android', 'ios')
      and (not testers_only or exists (
        select from public.strider_billing_testers where user_id = auth.uid()
      ))
  )
  from public.strider_rc_settings where id;
$$;

notify pgrst, 'reload schema';
commit;

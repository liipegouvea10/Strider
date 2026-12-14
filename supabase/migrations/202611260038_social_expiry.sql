begin;
create function public.strider_social_expiry() returns void language plpgsql security definer set search_path='' as $$
begin
 delete from public.strider_contact_watches where expires_at<=now();
 delete from public.strider_push_devices where updated_at<now()-interval '90 days';
end $$;
revoke all on function public.strider_social_expiry() from public,anon,authenticated;
grant execute on function public.strider_social_expiry() to service_role;
select cron.schedule('strider-social-expiry','17 * * * *','select public.strider_social_expiry()');
commit;

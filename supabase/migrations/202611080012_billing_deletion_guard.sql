begin;
-- A exclusão usa a rotina existente, mas uma renovação Stripe precisa ser
-- cancelada e confirmada pelo backend antes de remover sua referência.
create function public.strider_billing_deletion_guard() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if exists(select 1 from public.strider_subscriptions where user_id=old.id
  and provider='stripe' and status='active' and reference like 'sub\_%' escape '\') then
  raise exception 'Cancel subscription renewal before deleting account';
 end if;
 return old;
end; $$;
revoke all on function public.strider_billing_deletion_guard() from public,anon,authenticated;
create trigger strider_billing_deletion_guard before delete on auth.users
for each row execute function public.strider_billing_deletion_guard();
notify pgrst,'reload schema';
commit;

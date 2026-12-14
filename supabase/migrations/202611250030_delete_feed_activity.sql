begin;
create function public.strider_delete_feed_activity(p_id uuid) returns void
language plpgsql security definer set search_path='' as $$
declare owner_id uuid;
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 select user_id into owner_id from public.strider_posts where id=p_id for update;
 if not found then return;end if;
 if owner_id is distinct from auth.uid() then raise exception 'Not activity owner';end if;
 delete from public.strider_posts where id=p_id and user_id=auth.uid();
end;$$;
revoke all on function public.strider_delete_feed_activity(uuid) from public,anon;
grant execute on function public.strider_delete_feed_activity(uuid) to authenticated;
commit;

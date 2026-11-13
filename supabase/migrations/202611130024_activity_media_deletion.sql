begin;
create function public.strider_activity_media_paths() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(name),'[]'::jsonb) from (select name from storage.objects where bucket_id='strider-activities' and public.strider_account_active() and split_part(name,'/',1)=auth.uid()::text order by name limit 100) s;
$$;
revoke all on function public.strider_activity_media_paths() from public,anon;
grant execute on function public.strider_activity_media_paths() to authenticated;
-- Prevent account erasure leaving new private attachments behind.
create function public.strider_activity_media_delete_guard() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if exists(select 1 from storage.objects where bucket_id='strider-activities' and split_part(name,'/',1)=old.id::text) then raise exception 'Remove activity media first'; end if;
 return old;
end;$$;
revoke all on function public.strider_activity_media_delete_guard() from public,anon,authenticated;
create trigger strider_activity_media_delete_guard before delete on auth.users for each row execute function public.strider_activity_media_delete_guard();
commit;

begin;

-- Traçado aproximado e mapa geográfico são escolhas independentes na leitura.
do $$
declare
 target regprocedure;
 original text;
 patched text;
begin
 foreach target in array array[
  'public.strider_public_activity(uuid)'::regprocedure,
  'public.strider_public_runs(uuid,integer)'::regprocedure
 ] loop
  original := pg_get_functiondef(target);
  patched := replace(original,
   'case when p.share_route then public.strider_public_route(',
   'case when p.share_map then public.strider_public_route('
  );
  if patched = original then
   raise exception 'Unexpected route sharing structure: %', target;
  end if;
  execute patched;
 end loop;
end;
$$;

create function public.strider_my_run_post(p_expected_user uuid, p_run text)
returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
  'id', p.id, 'visibility', p.visibility, 'region', p.region,
  'share_route', p.share_route, 'share_map', p.share_map
 )
 from public.strider_posts p
 where auth.uid() = p_expected_user and public.strider_account_active()
   and p.user_id = auth.uid() and p.run_id = p_run and p.post_type = 'activity';
$$;

create function public.strider_update_run_post_sharing(
 p_expected_user uuid, p_post uuid, p_visibility text, p_region text,
 p_share_route boolean, p_share_map boolean
) returns void
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or auth.uid() is distinct from p_expected_user
  or not public.strider_account_active() then
  raise exception 'Authentication required';
 end if;
 if coalesce(p_visibility, '') not in ('public','friends','clan')
  or p_region is null or length(p_region) > 80
  or p_share_route is null or p_share_map is null
  or (p_share_map and not p_share_route) then
  raise exception 'Invalid post' using errcode='22023';
 end if;
 update public.strider_posts
 set visibility = p_visibility, region = btrim(p_region),
     share_route = p_share_route, share_map = p_share_map
 where id = p_post and user_id = auth.uid()
   and post_type = 'activity' and run_id is not null;
 if not found then
  raise exception 'Publication unavailable';
 end if;
end;
$$;

revoke all on function public.strider_my_run_post(uuid,text),
 public.strider_update_run_post_sharing(uuid,uuid,text,text,boolean,boolean)
 from public,anon;
grant execute on function public.strider_my_run_post(uuid,text),
 public.strider_update_run_post_sharing(uuid,uuid,text,text,boolean,boolean)
 to authenticated;

notify pgrst,'reload schema';
commit;

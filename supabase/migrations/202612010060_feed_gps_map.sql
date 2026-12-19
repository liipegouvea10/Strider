begin;

alter table public.strider_posts
 add column share_map boolean not null default false,
 add constraint strider_posts_map_requires_route check (not share_map or share_route);

create function public.strider_publish_post_with_map(
 p_expected_user uuid, p_id uuid, p_run text, p_caption text, p_photo text,
 p_visibility text, p_region text, p_share_route boolean, p_share_map boolean
) returns uuid
language plpgsql security definer set search_path='' as $$
declare existing public.strider_posts;
begin
 if auth.uid() is null or auth.uid() is distinct from p_expected_user or not public.strider_account_active() then
  raise exception 'Authentication required';
 end if;
 if p_id is null or p_caption is null or length(p_caption)>1000 or p_visibility not in('public','friends')
 or p_region is null or length(p_region)>80 or p_share_route is null or p_share_map is null
 or (p_share_map and not p_share_route) then
  raise exception 'Invalid post';
 end if;
 if not exists(select 1 from public.strider_runs where user_id=auth.uid() and id=p_run) then
  raise exception 'Sync run first';
 end if;
 if p_photo is not null and not exists(
  select 1 from public.strider_media where path=p_photo and owner_id=auth.uid() and kind='post'
 ) then
  raise exception 'Invalid photo';
 end if;
 insert into public.strider_posts(id,user_id,run_id,caption,photo_path,visibility,region,share_route,share_map)
 values(p_id,auth.uid(),p_run,btrim(p_caption),p_photo,p_visibility,btrim(p_region),p_share_route,p_share_map)
 on conflict (id) do nothing;
 if not found then
  select * into existing from public.strider_posts where id=p_id;
  if not found or existing.user_id<>auth.uid() or existing.run_id is distinct from p_run
   or existing.caption<>btrim(p_caption) or existing.photo_path is distinct from p_photo
   or existing.visibility is distinct from p_visibility or existing.region<>btrim(p_region)
   or existing.share_route<>p_share_route or existing.share_map<>p_share_map then
   raise exception 'Conflicting post';
  end if;
 end if;
 return p_id;
end;
$$;

revoke all on function public.strider_publish_post_with_map(uuid,uuid,text,text,text,text,text,boolean,boolean)
 from public,anon;
grant execute on function public.strider_publish_post_with_map(uuid,uuid,text,text,text,text,text,boolean,boolean)
 to authenticated;

create or replace function public.strider_publish_post(
 p_expected_user uuid, p_id uuid, p_run text, p_caption text, p_photo text,
 p_visibility text, p_region text, p_share_route boolean
) returns uuid
language sql security definer set search_path='' as $$
 select public.strider_publish_post_with_map(
  p_expected_user,p_id,p_run,p_caption,p_photo,p_visibility,p_region,p_share_route,false
 );
$$;

-- As versões anteriores não enviam esta preferência ao salvar uma atividade.
do $$
declare original text; patched text;
begin
 original := pg_get_functiondef('public.strider_save_activity_details(uuid,text,jsonb)'::regprocedure);
 patched := replace(original,
  'insert into public.strider_posts(id,user_id,run_id,activity_id,caption,visibility,share_route)',
  'insert into public.strider_posts(id,user_id,run_id,activity_id,caption,visibility,share_route,share_map)'
 );
 if patched = original then raise exception 'Unexpected activity publication structure'; end if;
 original := patched;
 patched := replace(original, ',v_visibility,true);',
  ',v_visibility,true,coalesce(p_data->''details''->''share_map'' = ''true''::jsonb,false));'
 );
 if patched = original then raise exception 'Unexpected activity publication values'; end if;
 execute patched;
end;
$$;

do $$
declare original text; patched text;
begin
 original := pg_get_functiondef('public.strider_feed(text,text,jsonb)'::regprocedure);
 patched := replace(original,
  'case when p.share_route then public.strider_feed_route(coalesce(r.rota,a.route)) else ''[]''::jsonb end route,',
  'case when p.share_route then public.strider_feed_route(coalesce(r.rota,a.route)) else ''[]''::jsonb end route,
   case when p.share_map then (
    select jsonb_agg(jsonb_build_object(''lat'',point->''lat'',''lng'',point->''lng'') order by position)
    from jsonb_array_elements(public.strider_public_route(coalesce(r.rota,a.route)))
      with ordinality as route_point(point,position)
   ) end feed_map,'
 );
 if patched = original then raise exception 'Unexpected feed structure'; end if;
 execute patched;
end;
$$;

notify pgrst,'reload schema';
commit;

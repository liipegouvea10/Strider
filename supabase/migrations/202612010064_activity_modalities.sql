begin;

create or replace function public.strider_publish_post_with_map(
 p_expected_user uuid, p_id uuid, p_run text, p_caption text, p_photo text,
 p_visibility text, p_region text, p_share_route boolean, p_share_map boolean
) returns uuid
language plpgsql security definer set search_path='' as $$
declare existing public.strider_posts; v_run boolean;
begin
 if auth.uid() is null or auth.uid() is distinct from p_expected_user or not public.strider_account_active() then
  raise exception 'Authentication required';
 end if;
 if p_id is null or p_caption is null or length(p_caption)>1000 or p_visibility not in('public','friends')
 or p_region is null or length(p_region)>80 or p_share_route is null or p_share_map is null
 or (p_share_map and not p_share_route) then
  raise exception 'Invalid post';
 end if;
 v_run := exists(select 1 from public.strider_runs where user_id=auth.uid() and id=p_run);
 if not v_run and not exists(
  select 1 from public.strider_activity_details
  where user_id=auth.uid() and run_id=p_run and details->>'activity_type' in ('walk','cycle')
 ) then
  raise exception 'Sync activity first';
 end if;
 if p_photo is not null and not exists(
  select 1 from public.strider_media where path=p_photo and owner_id=auth.uid() and kind='post'
 ) then
  raise exception 'Invalid photo';
 end if;
 insert into public.strider_posts(id,user_id,run_id,activity_id,caption,photo_path,visibility,region,share_route,share_map)
 values(p_id,auth.uid(),case when v_run then p_run end,case when not v_run then p_run end,btrim(p_caption),p_photo,p_visibility,btrim(p_region),p_share_route,p_share_map)
 on conflict (id) do nothing;
 if not found then
  select * into existing from public.strider_posts where id=p_id;
  if not found or existing.user_id<>auth.uid() or coalesce(existing.run_id,existing.activity_id) is distinct from p_run
   or existing.caption<>btrim(p_caption) or existing.photo_path is distinct from p_photo
   or existing.visibility is distinct from p_visibility or existing.region<>btrim(p_region)
   or existing.share_route<>p_share_route or existing.share_map<>p_share_map then
   raise exception 'Conflicting post';
  end if;
 end if;
 return p_id;
end;
$$;

create or replace function public.strider_my_run_post(p_expected_user uuid, p_run text)
returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
  'id', p.id, 'visibility', p.visibility, 'region', p.region,
  'share_route', p.share_route, 'share_map', p.share_map
 )
 from public.strider_posts p
 where auth.uid() = p_expected_user and public.strider_account_active()
   and p.user_id = auth.uid() and coalesce(p.run_id,p.activity_id) = p_run and p.post_type = 'activity';
$$;

create or replace function public.strider_update_run_post_sharing(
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
   and post_type = 'activity' and coalesce(run_id,activity_id) is not null;
 if not found then
  raise exception 'Publication unavailable';
 end if;
end;
$$;

-- Preserve privacy, route sharing and field validation from earlier migrations.
do $$
declare original text; patched text;
begin
 original := pg_get_functiondef('public.strider_save_activity_details(uuid,text,jsonb)'::regprocedure);
 patched := replace(original,'if v_type<>''cycle'' then','if v_type=''run'' then');
 if patched=original then raise exception 'Unexpected activity scoring branch'; end if;
 original := patched;
 patched := replace(original,
  'case when v_type<>''cycle'' then p_run end,case when v_type=''cycle'' then p_run end',
  'case when v_type=''run'' then p_run end,case when v_type in (''walk'',''cycle'') then p_run end');
 if patched=original then raise exception 'Unexpected activity publication branches'; end if;
 original := patched;
 patched := replace(original,
  ' select * into old from public.strider_activity_details',
  $body$ if v_type='cycle' and p_data->'details' ? 'moving_seconds' then
  if jsonb_typeof(p_data#>'{details,moving_seconds}') is distinct from 'number' then
   raise exception 'Invalid moving time' using errcode='22023';
  end if;
  if (p_data#>>'{details,moving_seconds}') !~ '^[0-9]{1,6}$'
   or (p_data#>>'{details,moving_seconds}')::numeric
       not between 1 and (p_data->>'seconds')::integer then
   raise exception 'Invalid moving time' using errcode='22023';
  end if;
  d:=d || jsonb_build_object('moving_seconds',p_data#>'{details,moving_seconds}');
 end if;
 select * into old from public.strider_activity_details$body$);
 if patched=original then raise exception 'Unexpected activity fields'; end if;
 execute patched;

 original := pg_get_functiondef('public.strider_feed(text,text,jsonb)'::regprocedure);
 patched := replace(original,'a.details->>''activity_type'' activity_type,',
  'a.details->>''activity_type'' activity_type,a.details->''moving_seconds'' moving_seconds,');
 if patched=original then raise exception 'Unexpected feed activity fields'; end if;
 execute patched;

 original := pg_get_functiondef('public.strider_public_activity(uuid)'::regprocedure);
 patched := replace(original,'''kcal'',a.details->''kcal'',',
  '''kcal'',a.details->''kcal'',''activity_type'',a.details->>''activity_type'',''moving_seconds'',a.details->''moving_seconds'',');
 if patched=original then raise exception 'Unexpected public activity fields'; end if;
 execute patched;

 original := pg_get_functiondef('public.strider_public_runs(uuid,integer)'::regprocedure);
 patched := replace(original,'p.id,p.caption,p.created_at,',
  'p.id,p.caption,p.created_at,a.details->>''activity_type'' activity_type,a.details->''moving_seconds'' moving_seconds,');
 if patched=original then raise exception 'Unexpected public history fields'; end if;
 execute patched;
end;
$$;

notify pgrst,'reload schema';
commit;

begin;
insert into auth.users(id,email,email_confirmed_at) values
 ('60710000-0000-4000-8000-000000000001','rp-owner@example.invalid',now()),
 ('60710000-0000-4000-8000-000000000002','rp-viewer@example.invalid',now());
insert into public.strider_profiles(user_id,nome)
 select id,'RP test' from auth.users where email in ('rp-owner@example.invalid','rp-viewer@example.invalid');

do $$
declare
 owner uuid := '60710000-0000-4000-8000-000000000001';
 viewer uuid := '60710000-0000-4000-8000-000000000002';
 post uuid;
 result jsonb;
 route jsonb;
 marks jsonb;
begin
 perform set_config('request.jwt.claim.sub',owner::text,true);
 for round in 1..2 loop
  select jsonb_agg(jsonb_build_object('lat',0,'lng',round((i*10/111194.93)::numeric,12),
    't_ms',1600000000000+i*case when round=1 then 3000 else 2500 end) order by i)
  into route from generate_series(0,80)i;
  marks:=jsonb_build_array(jsonb_build_object(
    'distance_m',400,'elapsed_ms',case when round=1 then 120000 else 100000 end,
    'start_index',10,'end_index',50));
  insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota)
   values(owner,'rp-'||round,now()-make_interval(days=>3-round),0.8,240,route);
  perform public.strider_save_activity_details(owner,'rp-'||round,jsonb_build_object(
   'details',jsonb_build_object('title','RP test','activity_type','run','effort','Fácil',
    'tag','Treino leve','visibility','private','muted',false,'media','[]'::jsonb,'best_efforts',marks)));
  if jsonb_array_length((select details->'best_efforts' from public.strider_activity_details
    where user_id=owner and run_id='rp-'||round)) is distinct from 1 then
   raise exception 'Valid GPS effort was not saved';
  end if;
 end loop;
 if public.strider_activity_rps(owner,'rp-1',true)<>'[]'::jsonb then
  raise exception 'First effort was incorrectly celebrated';
 end if;
 if public.strider_validate_best_efforts(
      route, jsonb_set(marks,'{0,elapsed_ms}','50000')
     )<>'[]'::jsonb then raise exception 'Falsified effort time accepted'; end if;
 if public.strider_validate_best_efforts(
      jsonb_set(route,'{20,segment_start}','1'), marks
     )<>'[]'::jsonb then raise exception 'Effort crosses a gap'; end if;

 result:=public.strider_activity_rps(owner,'rp-2',true);
 if (result->0->>'elapsed_ms')::integer is distinct from 100000
  or (result->0->>'previous_ms')::integer is distinct from 120000
  or jsonb_array_length(result->0->'section')<2 then
  raise exception 'Missing faster RP or clipped route: %',result;
 end if;
 insert into public.strider_posts(id,user_id,run_id,caption,visibility,share_route,share_map)
   values(gen_random_uuid(),owner,'rp-2','RP test','public',true,false) returning id into post;
 perform set_config('request.jwt.claim.sub',viewer::text,true);
 result:=public.strider_post_detail(post)->'personal_records'->0;
 if (result->>'elapsed_ms')::integer is distinct from 100000
  or result ? 'section' or result->>'previous_ms' is not null then
  raise exception 'Incorrect public RP or exposure of private detail: %',result;
 end if;
 result:=public.strider_feed('community','',null)->'items'->0->'personal_records';
 if (result->0->>'elapsed_ms')::integer is distinct from 100000 then
  raise exception 'RP missing on feed: %',result;
 end if;
 update public.strider_posts set share_map=true where id=post;
 result:=public.strider_post_detail(post)->'personal_records'->0->'section';
 if jsonb_array_length(result)<2 or result->0 ? 't_ms' then
  raise exception 'Shared RP route missing or raw GPS clock exposed';
 end if;
 if has_function_privilege('authenticated','public.strider_activity_rps(uuid,text,boolean)','EXECUTE') then
  raise exception 'Private helper exposed';
 end if;
end $$;
rollback;

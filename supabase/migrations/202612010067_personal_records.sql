begin;

create function public.strider_validate_best_efforts(p_route jsonb,p_efforts jsonb)
returns jsonb language plpgsql immutable set search_path='' as $$
declare effort jsonb; result jsonb := '[]'; n integer;
 first_index numeric; last_index numeric; distance integer; elapsed integer;
 points_ok boolean; measured numeric; measured_ms numeric;
begin
 if jsonb_typeof(p_route) is distinct from 'array'
  or jsonb_typeof(p_efforts) is distinct from 'array'
  or jsonb_array_length(p_efforts) not between 1 and 4 then return result; end if;
 n := jsonb_array_length(p_route);
 if n not between 2 and 100000 then return result; end if;
 for effort in select value from jsonb_array_elements(p_efforts) loop
  if coalesce(effort->>'distance_m','') not in ('400','1000','5000','10000')
   or coalesce(effort->>'elapsed_ms','') !~ '^[0-9]{1,9}$'
   or coalesce(effort->>'start_index','') !~ '^[0-9]{1,6}([.][0-9]{1,20})?$'
   or coalesce(effort->>'end_index','') !~ '^[0-9]{1,6}([.][0-9]{1,20})?$' then continue; end if;
  distance := (effort->>'distance_m')::integer;
  elapsed := (effort->>'elapsed_ms')::integer;
  first_index := (effort->>'start_index')::numeric;
  last_index := (effort->>'end_index')::numeric;
  if first_index >= last_index or last_index>n-1 or distance::bigint*3600>elapsed::bigint*22
   or result @> jsonb_build_array(jsonb_build_object('distance_m',distance)) then continue; end if;

  with fixes as (
   select i,
    case when coalesce(v->>'lat','') ~ '^-?[0-9]{1,3}([.][0-9]{1,20})?$' then (v->>'lat')::double precision end lat,
    case when coalesce(v->>'lng','') ~ '^-?[0-9]{1,3}([.][0-9]{1,20})?$' then (v->>'lng')::double precision end lng,
    case when coalesce(v->>'t_ms','') ~ '^[0-9]{1,15}([.]0)?$' then (v->>'t_ms')::numeric end t,
    (v->>'segment_start')='1' starts
   from generate_series(floor(first_index)::int,ceil(last_index)::int) i
   cross join lateral (select p_route->i v) fix
  ), pairs as (
   select *,lag(t) over w prev,lag(lat) over w la,lag(lng) over w ln from fixes window w as (order by i)
  ), steps as (
   select *,
    12742000*asin(sqrt(least(1.0,power(sin(radians(lat-la)/2),2)
     +cos(radians(lat))*cos(radians(la))*power(sin(radians(lng-ln)/2),2)))) meters,
    least(last_index,i)-greatest(first_index,i-1) fraction
   from pairs where i>floor(first_index)
  )
  select bool_and(t-prev between 1 and 30000 and lat between -90 and 90 and la between -90 and 90
    and lng between -180 and 180 and ln between -180 and 180 and not coalesce(starts,false)
    and meters*3600 <= (t-prev)*45 and t is not null and prev is not null
    and lat is not null and la is not null and lng is not null and ln is not null),
   sum(meters*fraction),sum((t-prev)*fraction)
  into points_ok,measured,measured_ms from steps;
  if points_ok is true and abs(measured-distance)<=greatest(3,distance*.01)
   and abs(measured_ms-elapsed)<=2 then
   result:=result||jsonb_build_object(
    'distance_m',distance,'elapsed_ms',elapsed,'start_index',first_index,'end_index',last_index);
  end if;
 end loop;
 return result;
end $$;
revoke all on function public.strider_validate_best_efforts(jsonb,jsonb) from public,anon,authenticated;

-- Validate submitted efforts against the same timed route stored with the run.
do $$
declare original text; patched text;
begin
 original := pg_get_functiondef('public.strider_save_activity_details(uuid,text,jsonb)'::regprocedure);
 patched := replace(original, ' select * into old from public.strider_activity_details',
 $body$ if v_type='run' and p_data->'details' ? 'best_efforts' then
  d := d || jsonb_build_object('best_efforts',public.strider_validate_best_efforts(
   (select rota from public.strider_runs where user_id=auth.uid() and id=p_run),
   p_data#>'{details,best_efforts}'));
 end if;
 select * into old from public.strider_activity_details$body$);
 if original=patched then raise exception 'Unexpected activity details body'; end if;
 execute patched;
end $$;

create index strider_rp_history on public.strider_activity_details(user_id,recorded_at)
 where details ? 'best_efforts';

create function public.strider_activity_rps(p_user uuid,p_run text,p_mapped boolean)
returns jsonb language sql stable security definer set search_path='' as $$
 with current_activity as (
  select a.details,a.route,a.recorded_at
  from public.strider_activity_details a where a.user_id=p_user and a.run_id=p_run and a.details ? 'best_efforts'
   and not exists(select from public.strider_hidden_runs h where h.user_id=p_user and h.run_id=p_run)
 ), efforts as (
  select e, (e->>'elapsed_ms')::integer elapsed, (e->>'distance_m')::integer distance,
   (e->>'start_index')::numeric start_index,(e->>'end_index')::numeric end_index,
   c.recorded_at,c.route,jsonb_array_length(c.route) n
  from current_activity c cross join jsonb_array_elements(c.details->'best_efforts') e
 ), compared as (
  select c.*, (
   select min((prior->>'elapsed_ms')::integer)
   from public.strider_activity_details a cross join jsonb_array_elements(a.details->'best_efforts') prior
   where a.user_id=p_user and a.recorded_at<c.recorded_at and a.details ? 'best_efforts'
    and prior->>'distance_m'=c.e->>'distance_m'
    and not exists(select from public.strider_hidden_runs h where h.user_id=a.user_id and h.run_id=a.run_id)
  ) previous
  from efforts c
 )
 select coalesce(jsonb_agg(jsonb_build_object('distance_m',distance,'elapsed_ms',elapsed,'previous_ms',case when auth.uid()=p_user then previous end)
  || case when p_mapped then jsonb_build_object('section',(
   select coalesce(jsonb_agg(jsonb_build_object('lat',point->'lat','lng',point->'lng') order by i),'[]')
   from generate_series(
    greatest(ceil(start_index)::integer, greatest(1,n/10)),
    least(floor(end_index)::integer,n-greatest(1,n/10)-1),
    greatest(1,ceil(n/100.0)::integer)
   ) i cross join lateral (select route->i point) f
  )) else '{}'::jsonb end order by distance),'[]')
 from compared where elapsed<previous;
$$;
revoke all on function public.strider_activity_rps(uuid,text,boolean) from public,anon,authenticated;

do $$
declare original text; patched text;
begin
 original:=pg_get_functiondef('public.strider_feed(text,text,jsonb)'::regprocedure);
 patched:=replace(original, 'a.details->''splits'' splits,',
 'case when a.details ? ''best_efforts'' then public.strider_activity_rps(p.user_id,coalesce(p.run_id,p.activity_id),false) end personal_records,
 a.details->''splits'' splits,');
 if original=patched then raise exception 'Unexpected feed structure'; end if;
 execute patched;

 original:=pg_get_functiondef('public.strider_post_detail(uuid)'::regprocedure);
 patched:=replace(original,'return r||jsonb_build_object(',
 'return r||jsonb_build_object(''personal_records'',
 case when p.post_type=''activity'' then public.strider_activity_rps(p.user_id,coalesce(p.run_id,p.activity_id),p.share_route and p.share_map) end,');
 if original=patched then raise exception 'Unexpected post detail structure'; end if;
 execute patched;
end $$;

notify pgrst,'reload schema';
commit;

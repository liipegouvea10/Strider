begin;

-- Mark the first retained point after a break, even when sampling skips its fix.
create or replace function public.strider_public_route(p_route jsonb)
returns jsonb language sql immutable set search_path='' as $$
 with raw as (
  select v,n,jsonb_array_length(p_route) total,
   count(*) filter (where v->'segment_start' = '1'::jsonb) over (order by n) segment
  from jsonb_array_elements(p_route) with ordinality t(v,n)
 ), sampled as (
  select v,n,segment is distinct from lag(segment,1,segment) over (order by n) new_segment
  from raw where jsonb_typeof(v->'lat')='number' and jsonb_typeof(v->'lng')='number'
   and n>greatest(1,total/10) and n<=total-greatest(1,total/10)
   and mod(n,greatest(1,ceil(total/100.0)::integer))=0
 )
 select coalesce(jsonb_agg(jsonb_build_object('lat',v->'lat','lng',v->'lng') ||
   case when new_segment then '{"segment_start":1}'::jsonb else '{}'::jsonb end order by n),'[]'::jsonb)
 from sampled;
$$;

create or replace function public.strider_feed_route(p_route jsonb)
returns jsonb language sql immutable set search_path='' as $$
 with coords as (
  select (v->>'lat')::numeric lat,(v->>'lng')::numeric lng,n,v->'segment_start' new_segment
  from jsonb_array_elements(public.strider_public_route(p_route)) with ordinality t(v,n)
 ), bounds as (
  select *,min(lat) over() a,max(lat) over() b,min(lng) over() c,max(lng) over() d from coords
 )
 select coalesce(jsonb_agg(jsonb_build_object(
   'x',case when d=c then .5 else (lng-c)/(d-c) end,
   'y',case when a=b then .5 else (b-lat)/(b-a) end
  ) || case when new_segment is not null then '{"segment_start":1}'::jsonb else '{}'::jsonb end order by n),'[]'::jsonb)
 from bounds;
$$;

do $$
declare original text; patched text;
begin
 original := pg_get_functiondef('public.strider_feed(text,text,jsonb)'::regprocedure);
 patched := replace(original,
  'jsonb_agg(jsonb_build_object(''lat'',point->''lat'',''lng'',point->''lng'') order by position)',
  'jsonb_agg(point order by position)');
 if original=patched then raise exception 'Unexpected feed map projection'; end if;
 execute patched;

 original := pg_get_functiondef('public.strider_save_activity_details(uuid,text,jsonb)'::regprocedure);
 patched := replace(original, ' if v_visibility<>''private'' then',
  $body$
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(auth.uid()::text || ':' || p_run,0));
 if v_visibility<>'private' and not exists(
  select from public.strider_hidden_runs where user_id=auth.uid() and run_id=p_run
 ) then$body$);
 if original=patched then raise exception 'Unexpected automatic activity publication'; end if;
 execute patched;
end;
$$;

create or replace function public.strider_hide_activity(p_run text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if p_run is null or length(p_run) not between 1 and 80 then
  raise exception 'Invalid activity' using errcode='22023';
 end if;
 -- Newly recorded activities have a UUID before their first sync.
 if p_run !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
 and not exists(select from public.strider_runs where user_id=auth.uid() and id=p_run)
 and not exists(select from public.strider_activity_details where user_id=auth.uid() and run_id=p_run)
 then raise exception 'Activity unavailable' using errcode='22023'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(auth.uid()::text || ':' || p_run,0));
 insert into public.strider_hidden_runs values(auth.uid(),p_run) on conflict do nothing;
 delete from public.strider_posts where user_id=auth.uid() and (run_id=p_run or activity_id=p_run);
end;
$$;

create function public.strider_reject_hidden_activity_post() returns trigger
language plpgsql security definer set search_path='' as $$
declare activity text := coalesce(new.run_id,new.activity_id);
begin
 if activity is null then return new; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.user_id::text || ':' || activity,0));
 if exists(select from public.strider_hidden_runs where user_id=new.user_id and run_id=activity) then
  raise exception 'Activity unavailable' using errcode='22023';
 end if;
 return new;
end;
$$;
revoke all on function public.strider_reject_hidden_activity_post() from public,anon,authenticated;

create trigger strider_reject_hidden_activity_post
before insert on public.strider_posts
for each row execute function public.strider_reject_hidden_activity_post();

notify pgrst,'reload schema';
commit;

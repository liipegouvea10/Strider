begin;
insert into auth.users(id,email) values('eeeeeeee-aaaa-4111-8111-aaaaaaaaaaaa','watch@example.invalid'),('eeeeeeee-bbbb-4111-8111-bbbbbbbbbbbb','other-watch@example.invalid');
insert into public.strider_profiles(user_id) select id from auth.users where email in('watch@example.invalid','other-watch@example.invalid');
do $$begin
 if has_function_privilege('authenticated','public.strider_import_watch_run(uuid,uuid,text,text,text,text,jsonb)','execute') then raise exception 'Client can mint watch rewards';end if;
 if has_table_privilege('authenticated','public.strider_watch_receipts','insert') then raise exception 'Client can forge receipt';end if;
end $$;

do $$declare u uuid:='eeeeeeee-aaaa-4111-8111-aaaaaaaaaaaa';device uuid:='dddddddd-aaaa-4111-8111-aaaaaaaaaaaa'; r text:='ffffffff-aaaa-4111-8111-aaaaaaaaaaaa';data jsonb; before_xp bigint;after_xp bigint;
 team uuid:='dddddddd-aaaa-4111-8111-aaaaaaaaaaa1'; score jsonb;
begin
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform public.strider_save_clan('Watch test clan',null,'Neon',team);
 data:=jsonb_build_object('km',1.3,'seconds',400,'route','[]'::jsonb,'started_at',now()-interval '400 seconds','recorded_at',now(),'offset_minutes',-180,'details','{"title":"Corrida no Strider Watch","activity_type":"run","visibility":"private","muted":true,"media":[],"effort":"Moderado","tag":"Treino leve","splits":[{"m":1000,"s":300,"e":3},{"m":300,"s":100,"e":null}],"pace_series":[300],"kcal":90}'::jsonb,'telemetry','{"hr":[{"bpm":130}],"intervals":[]}'::jsonb);
 perform public.strider_import_watch_run(u,device,'watchos',repeat('K',100),r,repeat('a',64),data);
 if (select count(*) from public.strider_runs where user_id=u and id=r)<>1 then raise exception 'Missing run';end if;
 if (select watch_platform from public.strider_runs where user_id=u and id=r)<>'watchos' then raise exception 'Missing source';end if;
 select xp into before_xp from public.strider_profiles where user_id=u;
 perform public.strider_import_watch_run(u,device,'watchos',repeat('K',100),r,repeat('a',64),data);
 select xp into after_xp from public.strider_profiles where user_id=u;
 if before_xp<>after_xp then raise exception 'Duplicate rewards';end if;
 begin
  perform public.strider_import_watch_run(u,device,'watchos',repeat('K',100),r,repeat('b',64),data);
  raise exception 'Conflicting digest accepted';
 exception when raise_exception then if sqlerrm='Conflicting digest accepted' then raise;end if;end;
 if public.strider_watch_source(u,r)->>'kind'<>'paired_watch' then raise exception 'Missing authoritative source';end if;
 perform set_config('request.jwt.claim.sub','eeeeeeee-bbbb-4111-8111-bbbbbbbbbbbb',true);
 if jsonb_array_length(public.strider_public_runs(u)->'items')<>0
  or exists(select from public.strider_posts where user_id=u and coalesce(run_id,activity_id)=r) then
  raise exception 'Private watch activity leaked';
 end if;
 select item into score
 from jsonb_array_elements(public.strider_ranking_by_activity('global','all','distance','run')->'items') item
 where item->>'user_id'=u::text;
 if (score->>'km')::numeric is distinct from 1.3 or (score->>'runs')::int is distinct from 1 then
  raise exception 'Watch activity not ranked exactly once: %',score;
 end if;
 if jsonb_array_length(public.strider_ranking_by_activity('global','all','distance','walk')->'items')<>0 then
  raise exception 'Watch run was ranked as walking';
 end if;
 select item into score
 from jsonb_array_elements(public.strider_clans_ranking_by_activity('all','distance','all',0)->'items') item
 where item->>'id'=team::text;
 if (score->>'km')::numeric is distinct from 1.3 then
  raise exception 'Watch activity missing from clan ranking: %',score;
 end if;
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform public.strider_hide_activity(r);
 if (public.strider_ranking_by_activity('global','all','distance','all')->'me') is distinct from 'null'::jsonb then
  raise exception 'Hidden watch activity remained in ranking';
 end if;
 select item into score
 from jsonb_array_elements(public.strider_clans_ranking_by_activity('all','distance','all',0)->'items') item
 where item->>'id'=team::text;
 if (score->>'km')::numeric is distinct from 0 then
  raise exception 'Hidden watch activity remained in clan ranking';
 end if;
 delete from public.strider_runs where user_id=u and id=r;
 if (select telemetry from public.strider_watch_receipts where user_id=u and run_id=r)<>'{}'::jsonb then raise exception 'Deleted telemetry retained';end if;
 perform public.strider_import_watch_run(u,device,'watchos',repeat('K',100),r,repeat('a',64),data);
 if exists(select from public.strider_runs where user_id=u and id=r) then raise exception 'Deleted run replayed';end if;
 update public.strider_watch_devices set revoked_at=now() where user_id=u and device_id=device;
 begin
  perform public.strider_import_watch_run(u,device,'watchos',repeat('K',100),'ffffffff-bbbb-4111-8111-aaaaaaaaaaaa',repeat('c',64),data);
  raise exception 'Revoked device accepted';
 exception when raise_exception then if sqlerrm='Revoked device accepted' then raise;end if;end;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','eeeeeeee-bbbb-4111-8111-bbbbbbbbbbbb',true);
do $$begin
 if exists(select from public.strider_watch_receipts) or exists(select from public.strider_watch_devices) then raise exception 'Other account telemetry leaked';end if;
end $$;
reset role;
rollback;

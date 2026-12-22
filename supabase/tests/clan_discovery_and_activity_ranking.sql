begin;

insert into auth.users(id,email,email_confirmed_at) values
 ('60700000-0000-4000-8000-000000000001','directory-viewer@example.invalid',now()),
 ('60700000-0000-4000-8000-000000000002','directory-following@example.invalid',now()),
 ('60700000-0000-4000-8000-000000000003','directory-follower@example.invalid',now());
insert into public.strider_profiles(user_id,nome)
 select id,'Directory test' from auth.users where email like 'directory-%@example.invalid';

set local role authenticated;
select set_config('request.jwt.claim.sub','60700000-0000-4000-8000-000000000002',true);
select public.strider_secure_action(auth.uid(),'strider_save_clan_profile',
 '{"p_id":"60700000-0000-4000-8000-000000000010","p_name":"Equipe Ágil",
   "p_city":"Rio de Janeiro","p_neighborhood":"Leblon","p_description":"Corridas na orla","p_frame":"Neon"}');
select public.strider_follow(auth.uid(),'60700000-0000-4000-8000-000000000003',true);
select set_config('request.jwt.claim.sub','60700000-0000-4000-8000-000000000003',true);
select public.strider_secure_action(auth.uid(),'strider_save_clan_profile',
 '{"p_id":"60700000-0000-4000-8000-000000000020","p_name":"Equipe Barra",
   "p_city":"Rio de Janeiro","p_neighborhood":"Barra","p_description":"","p_frame":"Cyber"}');
select public.strider_follow(auth.uid(),'60700000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claim.sub','60700000-0000-4000-8000-000000000001',true);
select public.strider_follow(auth.uid(),'60700000-0000-4000-8000-000000000002',true);

do $$
declare page jsonb;
 team uuid := '60700000-0000-4000-8000-000000000010';
begin
 page := public.strider_explore_clans('equipe','all','nearby','rio de janeiro','barra',0);
 if page->'items'->0->>'neighborhood' is distinct from 'Barra' then
  raise exception 'Matching city and neighborhood must come first'; end if;
 page := public.strider_explore_clans('agil','following','name','','',0);
 if jsonb_array_length(page->'items')<>1
  or (page->'items'->0->>'id')::uuid is distinct from team then
  raise exception 'Following or accent-insensitive search failed'; end if;
 page := public.strider_explore_clans('equipe','followers','members','','',0);
 if jsonb_array_length(page->'items')<>1 or page->'items'->0->>'name' is distinct from 'Equipe Barra' then
  raise exception 'Followers scope mixed both directions'; end if;
 if public.strider_public_clan(team)->>'description' is distinct from 'Corridas na orla' then
  raise exception 'Public clan is missing directory details'; end if;
 begin
  perform public.strider_secure_action(auth.uid(),'strider_save_clan_profile',
   jsonb_build_object('p_id',team,'p_name','Changed','p_city','','p_neighborhood','','p_description','','p_frame','Neon'));
  raise exception 'Directory allowed unauthorized edit';
 exception when raise_exception then
  if sqlerrm<>'Manager required' then raise; end if;
 end;
 perform public.strider_request_clan(team);
 if public.strider_public_clan(team)->>'request_status' is distinct from 'pending' then
  raise exception 'Clan request was not reflected on detail screen'; end if;
end;
$$;

reset role;
update public.strider_clan_members set joined_at=now()-interval '1 day'
 where clan_id='60700000-0000-4000-8000-000000000010';
update public.strider_clans set equipped_clan_frame='clan_uniao'
 where id='60700000-0000-4000-8000-000000000010';
insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota)
 select '60700000-0000-4000-8000-000000000002',a.id,
  now()-case when a.id='before-joining' then interval '2 days' else interval '2 hours' end,
  a.km,1800,'[]'
 from (values ('free-run',5),('old-walk',3),('guided',7),('old-guided',7),('hidden',6),('before-joining',1)) a(id,km);
insert into public.strider_hidden_runs values('60700000-0000-4000-8000-000000000002','hidden');
insert into public.strider_training_plans(user_id,id,payload,archived)
 values('60700000-0000-4000-8000-000000000002','60700000-0000-4000-8000-000000000099',
  '{"sessions":[{"run_id":"old-guided"}]}',true);

set local role authenticated;
select set_config('request.jwt.claim.sub','60700000-0000-4000-8000-000000000002',true);
select public.strider_save_activity_details(auth.uid(),a.id,jsonb_build_object(
 'details',jsonb_build_object('activity_type',a.sport,'title',a.id,'visibility',a.visibility,
  'muted',true,'media','[]'::jsonb,'tag','Treino leve','effort','Fácil','guided_training',a.guided),
 'km',a.km,'seconds',1800,'route','[]'::jsonb,'recorded_at',now()-interval '2 hours'
))
from (values ('old-walk','walk','public',3,false),('walk','walk','public',2,false),
 ('guided','run','public',7,true),('cycle','cycle','public',9,false),
 ('private-walk','walk','private',3,false),('too-fast','walk','public',20,false)
) a(id,sport,visibility,km,guided);

do $$
declare row jsonb;
begin
 row := public.strider_ranking_by_activity('global','all','distance','all')->'me';
 if (row->>'km')::numeric is distinct from 11 or (row->>'runs')::int is distinct from 4 then
  raise exception 'Combined ranking counted the wrong activities: %',row; end if;
 if (public.strider_ranking_by_activity('global','all','distance','run')->'me'->>'km')::numeric
  is distinct from 6 then raise exception 'Free-run filter failed'; end if;
 if (public.strider_ranking_by_activity('global','all','distance','walk')->'me'->>'km')::numeric
  is distinct from 5 then raise exception 'Walk filter or legacy deduplication failed'; end if;
 select item into row
 from jsonb_array_elements(public.strider_clans_ranking_by_activity('all','distance','all',0)->'items') item
 where item->>'id'='60700000-0000-4000-8000-000000000010';
 if (row->>'km')::numeric is distinct from 10 or row->>'equipped_clan_frame' is distinct from 'clan_uniao' then
  raise exception 'Clan ranking ignored membership start or frame: %',row; end if;
 if has_function_privilege('anon','public.strider_explore_clans(text,text,text,text,text,integer)','EXECUTE')
  or has_function_privilege('authenticated','public.strider_ranking_activities(timestamptz,text)','EXECUTE') then
  raise exception 'Directory or raw ranking rows exposed'; end if;
end;
$$;

rollback;

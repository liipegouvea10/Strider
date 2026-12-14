begin;
insert into auth.users(id,email) values('cccccccc-aaaa-4111-8111-aaaaaaaaaaaa','calories@example.invalid');
insert into public.strider_profiles(user_id) values('cccccccc-aaaa-4111-8111-aaaaaaaaaaaa');
insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota)
values('cccccccc-aaaa-4111-8111-aaaaaaaaaaaa','calories',now(),1,300,'[]');
set local role authenticated;
do $$declare u uuid:='cccccccc-aaaa-4111-8111-aaaaaaaaaaaa'; p jsonb;
begin
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform public.strider_save_activity_details(u,'calories','{"details":{"title":"Corrida","activity_type":"run","visibility":"public","muted":false,"media":[],"effort":"Moderado","tag":"Treino leve","kcal":436,"splits":[{"m":1000,"s":300,"e":3}],"pace_series":[300]}}');
 p:=public.strider_public_runs(u)->'items'->0;
 if p->'kcal' is distinct from '436'::jsonb then raise exception 'Public calories lost: %',p;end if;
 if (public.strider_feed('community')->'items'->0->'kcal') is distinct from '436'::jsonb then raise exception 'Feed calories lost';end if;
 if p->'splits' is distinct from '[{"m":1000,"s":300,"e":3}]'::jsonb then raise exception 'Splits lost';end if;
end $$;
reset role;
do $$
begin
 if public.strider_calorie_data('{}') <> '{}'::jsonb then raise exception 'Legacy calories invented';end if;
 if public.strider_calorie_data('{"kcal":436}') <> '{"kcal":436}'::jsonb then raise exception 'Calories lost';end if;
 begin
  perform public.strider_calorie_data('{"kcal":-1}');
  raise exception 'Negative accepted';
 exception when invalid_parameter_value then null;end;
 begin
  perform public.strider_calorie_data('{"kcal":"436"}');
  raise exception 'String accepted';
 exception when invalid_parameter_value then null;end;
 if position('strider_calorie_data' in pg_get_functiondef('public.strider_save_activity_details(uuid,text,jsonb)'::regprocedure))=0 then raise exception 'Missing persistence';end if;
 if position('strider_split_data' in pg_get_functiondef('public.strider_save_activity_details(uuid,text,jsonb)'::regprocedure))=0 then raise exception 'Existing splits removed';end if;
 if position('as kcal' in pg_get_functiondef('public.strider_feed(text,text,jsonb)'::regprocedure))=0 then raise exception 'Missing public calories';end if;
end $$;
rollback;

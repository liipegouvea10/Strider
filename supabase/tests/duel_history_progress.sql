begin;
insert into auth.users(id,email,email_confirmed_at) values
('cccccccc-2222-4222-8222-000000000001','duel-history-a@example.invalid',now()),
('cccccccc-2222-4222-8222-000000000002','duel-history-b@example.invalid',now()),
('cccccccc-2222-4222-8222-000000000003','duel-history-c@example.invalid',now());
insert into public.strider_profiles(user_id,nome) select id,'Histórico teste' from auth.users where id::text like 'cccccccc-2222%';
insert into public.strider_duels(id,creator_id,opponent_id,stake,period,status,starts_at,ends_at) values
('cccccccc-3333-4333-8333-000000000001','cccccccc-2222-4222-8222-000000000001','cccccccc-2222-4222-8222-000000000002',0,'day','active',now()-interval '1 day',now()-interval '1 hour'),
('cccccccc-3333-4333-8333-000000000002','cccccccc-2222-4222-8222-000000000001','cccccccc-2222-4222-8222-000000000002',0,'week','active',now()-interval '2 days',now()-interval '1 day');
insert into public.strider_duel_roster(duel_id,user_id,side)select d.id,p.user_id,case when p.user_id=d.creator_id then 0 else 1 end from public.strider_duels d cross join public.strider_profiles p where d.id::text like 'cccccccc-3333%' and p.user_id in(d.creator_id,d.opponent_id);
insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota,created_at) values
('cccccccc-2222-4222-8222-000000000001','duel-run-private',now()-interval '2 hours',3,900,'[]',now()-interval '2 hours'),
('cccccccc-2222-4222-8222-000000000002','duel-run-public',now()-interval '2 hours',2,660,'[]',now()-interval '2 hours');
insert into public.strider_activity_details(user_id,run_id,details,km,seconds,route,recorded_at)select user_id,id,'{"title":"Corrida do duelo","kcal":200,"splits":[]}',distancia_km,segundos_totais,rota,recorded_at from public.strider_runs where id like 'duel-run-%';
insert into public.strider_posts(id,user_id,run_id,caption,visibility) values(gen_random_uuid(),'cccccccc-2222-4222-8222-000000000002','duel-run-public','Public run','public');
update public.strider_duels set status='finished',creator_km=3,opponent_km=2,winner_side=0 where id='cccccccc-3333-4333-8333-000000000001';
update public.strider_duels set status='draw' where id='cccccccc-3333-4333-8333-000000000002';
set local role authenticated;
do $$declare a uuid:='cccccccc-2222-4222-8222-000000000001';b uuid:='cccccccc-2222-4222-8222-000000000002';c uuid:='cccccccc-2222-4222-8222-000000000003';d uuid:='cccccccc-3333-4333-8333-000000000001';x jsonb;begin
 perform set_config('request.jwt.claim.sub',c::text,true);
 x:=public.strider_duel_history(a);
 if jsonb_array_length(x->'items')<>2 or x->'items'->0->>'id'<>d::text then raise exception 'History ordering/total failed';end if;
 if (x->'items'->0->>'profile_side')::int<>0 then raise exception 'History side missing';end if;
 if jsonb_array_length(public.strider_duel_history(a,'week')->'items')<>1 or jsonb_array_length(public.strider_duel_history(a,'month')->'items')<>0 then raise exception 'Period filter failed';end if;
 if jsonb_array_length(public.strider_duel_history(a,'all',now()-interval '1 hour',d)->'items')<>1 then raise exception 'History cursor duplicated';end if;
 x:=public.strider_duel_progress(d);
 if jsonb_array_length(x->'runs')<>1 or x->'runs'->0->>'run_id'<>'duel-run-public' then raise exception 'Private run leaked or public run missing';end if;
 if (x->'metrics'->0->>'seconds')::int<>900 or (x->'metrics'->0->>'kcal')::int<>200 or (x->'metrics'->0->>'runs')::int<>1 then raise exception 'Metrics inconsistent';end if;
 if public.strider_duel_list(d)->0->'creator_card'->>'rank'<>'Aspirante' then raise exception 'Arena rank missing';end if;
 if has_function_privilege('authenticated','public.strider_duel_metrics(uuid)','EXECUTE') then raise exception 'Metrics bypass permission';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);
 if jsonb_array_length(public.strider_duel_progress(d)->'runs')<>2 then raise exception 'Owner cannot see own private run';end if;
end $$;
reset role;
-- Result metrics remain frozen even when an underlying run is removed.
delete from public.strider_runs where id='duel-run-private';
set local role authenticated;
do $$begin
 perform set_config('request.jwt.claim.sub','cccccccc-2222-4222-8222-000000000003',true);
 if (public.strider_duel_progress('cccccccc-3333-4333-8333-000000000001')->'metrics'->0->>'seconds')::int<>900 then raise exception 'Result metrics changed after deletion';end if;
end $$;
reset role;
update public.strider_duels set invited_user=opponent_id,invitation_status='accepted' where id='cccccccc-3333-4333-8333-000000000001';
set local role authenticated;
do $$declare d uuid:='cccccccc-3333-4333-8333-000000000001';begin
 perform set_config('request.jwt.claim.sub','cccccccc-2222-4222-8222-000000000003',true);
 if jsonb_array_length(public.strider_duel_history('cccccccc-2222-4222-8222-000000000001')->'items')<>1 then raise exception 'Private invitation leaked';end if;
 begin perform public.strider_duel_progress(d);raise exception 'Private progress exposed';exception when raise_exception then if sqlerrm='Private progress exposed' then raise;end if;end;
end $$;
reset role;
rollback;

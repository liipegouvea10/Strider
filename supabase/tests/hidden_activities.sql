begin;
insert into auth.users(id,email) values('cccccccc-1111-4111-8111-111111111111','hide-a@example.invalid'),('cccccccc-1111-4111-8111-111111111112','hide-b@example.invalid');
insert into public.strider_profiles(user_id) select id from auth.users where email like 'hide-%@example.invalid';
insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota) values('cccccccc-1111-4111-8111-111111111111','hide-test',now(),1,300,'[]');
insert into public.strider_posts(id,user_id,run_id,visibility) values('cccccccc-2222-4222-8222-111111111111','cccccccc-1111-4111-8111-111111111111','hide-test','public');
set local role authenticated;
do $$begin
 perform set_config('request.jwt.claim.sub','cccccccc-1111-4111-8111-111111111112',true);
 begin perform public.strider_hide_activity('hide-test');raise exception 'Owner check failed';
 exception when others then if sqlerrm<>'Activity unavailable' then raise;end if;end;
 perform set_config('request.jwt.claim.sub','cccccccc-1111-4111-8111-111111111111',true);
 perform public.strider_hide_activity('hide-test');
 perform public.strider_hide_activity('hide-test');
 if public.strider_hidden_activities() <> '["hide-test"]' then raise exception 'Missing tombstone';end if;
 perform set_config('request.jwt.claim.sub','cccccccc-1111-4111-8111-111111111112',true);
 if public.strider_hidden_activities() <> '[]' then raise exception 'Other account data leaked';end if;
end;$$;
reset role;
do $$begin
 if exists(select from public.strider_posts where run_id='hide-test') then raise exception 'Post still visible';end if;
 if not exists(select from public.strider_runs where id='hide-test') then raise exception 'Run receipt lost';end if;
end;$$;
rollback;

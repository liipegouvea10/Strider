begin;
insert into auth.users(id,email,email_confirmed_at) values
('dddddddd-1111-4111-8111-000000000001','notify-a@example.invalid',now()),
('dddddddd-1111-4111-8111-000000000002','notify-b@example.invalid',now()),
('dddddddd-1111-4111-8111-000000000003','notify-c@example.invalid',now());
insert into public.strider_profiles(user_id,nome) select id,'Corredor teste' from auth.users where id::text like 'dddddddd-%';
set local role authenticated;
do $$declare a uuid:='dddddddd-1111-4111-8111-000000000001';b uuid:='dddddddd-1111-4111-8111-000000000002';c uuid:='dddddddd-1111-4111-8111-000000000003';d uuid:='eeeeeeee-1111-4111-8111-000000000001';n jsonb;begin
 perform set_config('request.jwt.claim.sub',b::text,true);
 perform public.strider_follow(b,a,true);
 perform set_config('request.jwt.claim.sub',a::text,true);
 if (public.strider_notification_list()->>'unread')::int<>1 then raise exception 'Follow event missing';end if;
 perform public.strider_create_direct_duel(b,'day',d);
 perform public.strider_create_direct_duel(b,'day',d);
 if (public.strider_duel_list(d)->0->>'opponent_name') is distinct from 'Corredor teste' then raise exception 'Private recipient name missing';end if;
 if (select count(*) from public.strider_notifications where kind='arena')<>0 then raise exception 'Private invite leaked to arena';end if;
 perform set_config('request.jwt.claim.sub',c::text,true);
 if public.strider_can_view_duel(d) then raise exception 'Private duel visible';end if;
 if public.strider_duel_list(d)<>'[]'::jsonb then raise exception 'Private RPC leak';end if;
 if exists(select from public.strider_duels where id=d) then raise exception 'RLS leaked private duel';end if;
 begin perform public.strider_accept_duel(d);raise exception 'Stranger accepted';exception when raise_exception then if sqlerrm='Stranger accepted' then raise;end if;end;
 begin perform public.strider_hide_duel(d);raise exception 'Stranger hid duel';exception when raise_exception then if sqlerrm='Stranger hid duel' then raise;end if;end;
 perform set_config('request.jwt.claim.sub',b::text,true);
 n:=public.strider_notification_list('invites');
 if jsonb_array_length(n->'items')<>1 then raise exception 'Invite not idempotent';end if;
 if has_table_privilege('authenticated','public.strider_push_devices','SELECT') or has_table_privilege('authenticated','public.strider_notifications','INSERT') then raise exception 'Unsafe grants';end if;
 perform public.strider_accept_duel(d);
 begin perform public.strider_hide_duel(d);raise exception 'Active duel deleted';exception when raise_exception then if sqlerrm='Active duel deleted' then raise;end if;end;
 perform set_config('request.jwt.claim.sub',a::text,true);
 if not exists(select from public.strider_notifications where kind='duel_accepted' and duel_id=d) then raise exception 'Acceptance event missing';end if;
 perform public.strider_notification_read();
 if (public.strider_notification_list()->>'unread')::int<>0 then raise exception 'Read state failed';end if;
 if jsonb_array_length(public.strider_public_trophies(b)->'items')<36 then raise exception 'Public catalog incomplete';end if;
end $$;
reset role;
update public.strider_duels set status='finished' where id='eeeeeeee-1111-4111-8111-000000000001';
set local role authenticated;
do $$declare a uuid:='dddddddd-1111-4111-8111-000000000001';b uuid:='dddddddd-1111-4111-8111-000000000002';d uuid:='eeeeeeee-1111-4111-8111-000000000002';begin
 perform set_config('request.jwt.claim.sub',a::text,true);
 begin perform public.strider_hide_duel('eeeeeeee-1111-4111-8111-000000000001');raise exception 'Finished deleted';exception when raise_exception then if sqlerrm='Finished deleted' then raise;end if;end;
 perform public.strider_create_direct_duel(b,'week',d);
 perform set_config('request.jwt.claim.sub',b::text,true);
 perform public.strider_decline_duel(d);
 perform public.strider_hide_duel(d);
 if public.strider_duel_list(d)<>'[]'::jsonb then raise exception 'Hidden duel still in recipient list';end if;
 perform public.strider_watch_contacts(array[encode(sha256(convert_to('notify-c@example.invalid','UTF8')),'hex')],true);
 perform set_config('request.jwt.claim.sub','dddddddd-1111-4111-8111-000000000003',true);
 perform public.strider_contact_preference(true);
 perform set_config('request.jwt.claim.sub',b::text,true);
 if not exists(select from public.strider_notifications where kind='contact_joined') then raise exception 'Contact event missing';end if;
 perform public.strider_watch_contacts('{}',true);
 if public.strider_contact_alerts_enabled() then raise exception 'Contact consent not revoked';end if;
end $$;
reset role;
do $$begin
 if (select count(*) from public.strider_push_outbox)<>2 then raise exception 'Push events not queued exactly once';end if;
 if not exists(select from public.strider_duels where id='eeeeeeee-1111-4111-8111-000000000002' and invitation_status='declined') then raise exception 'Shared history destroyed';end if;
end $$;
insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota)
values('dddddddd-1111-4111-8111-000000000001','notify-run',now(),1,300,
 (select jsonb_agg(jsonb_build_object('lat',-22.9+n*0.0001,'lng',-43.2+n*0.0001) order by n) from generate_series(1,20)n));
set local role authenticated;
do $$declare a uuid:='dddddddd-1111-4111-8111-000000000001';b uuid:='dddddddd-1111-4111-8111-000000000002';p uuid;r jsonb;begin
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform public.strider_save_activity_details(a,'notify-run','{"details":{"title":"Corrida social","activity_type":"run","visibility":"public","muted":false,"media":[],"effort":"Moderado","tag":"Treino leve","kcal":100,"splits":[{"m":1000,"s":300,"e":3}],"pace_series":[300]}}');
 p:=(public.strider_public_runs(a)->'items'->0->>'id')::uuid;
 perform set_config('request.jwt.claim.sub',b::text,true);
 if not exists(select from public.strider_notifications where kind='run' and post_id=p) then raise exception 'Public run notification missing';end if;
 r:=public.strider_public_activity(p);
 if jsonb_array_length(r->'rota')<>16 then raise exception 'Private route endpoints exposed or public route lost';end if;
 if r->'splits' is distinct from '[{"m":1000,"s":300,"e":3}]'::jsonb then raise exception 'Public details lost splits';end if;
 perform public.strider_register_push('strider-test-device-00000000000000000001','android');
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform public.strider_register_push('strider-test-device-00000000000000000001','android',false);
end $$;
reset role;
do $$begin
 if (select count(*)
     from public.strider_push_outbox o join public.strider_notifications n on n.id=o.notification_id
     where n.kind='run' and n.recipient='dddddddd-1111-4111-8111-000000000002')<>1
 then raise exception 'Public activity push not queued exactly once';end if;
end $$;
update public.strider_posts set visibility='clan' where run_id='notify-run';
set local role authenticated;
do $$declare p uuid;begin
 perform set_config('request.jwt.claim.sub','dddddddd-1111-4111-8111-000000000002',true);
 if exists(select from public.strider_notifications where kind='run') then raise exception 'Private activity leaked via notification RLS';end if;
 -- O UUID vem de um resultado antes público; agora a mesma URL precisa falhar.
 select (value->>'post_id')::uuid into p from jsonb_array_elements(public.strider_notification_list('social')->'items') value where value->>'kind'='run';
 if p is not null then raise exception 'Private activity leaked via RPC';end if;
end $$;
reset role;
do $$declare p uuid;begin
 select id into p from public.strider_posts where run_id='notify-run';
 perform set_config('request.jwt.claim.sub','dddddddd-1111-4111-8111-000000000002',true);
 begin perform public.strider_public_activity(p);raise exception 'Private details leaked';exception when raise_exception then if sqlerrm='Private details leaked' then raise;end if;end;
 if not exists(select from public.strider_push_devices where token='strider-test-device-00000000000000000001') then raise exception 'Other user revoked device';end if;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','dddddddd-1111-4111-8111-000000000001',true);
select public.strider_create_direct_duel('dddddddd-1111-4111-8111-000000000002','day','eeeeeeee-1111-4111-8111-000000000003');
reset role;
set local role service_role;
do $$declare batch jsonb;id uuid;begin
 batch:=public.strider_claim_push();
 if jsonb_array_length(batch)<>1 or jsonb_array_length(batch->0->'tokens')<>1
 or batch->0->>'kind' is distinct from 'duel_invite' then
  raise exception 'Push claim invalid or private activity push leaked';
 end if;
 if public.strider_claim_push()<>'[]'::jsonb then raise exception 'Concurrent push claim duplicated';end if;
 id:=(batch->0->>'id')::uuid;
 perform public.strider_finish_push(id,'Temporary test failure');
 if public.strider_claim_push()<>'[]'::jsonb then raise exception 'Retry backoff ignored';end if;
end $$;
reset role;
rollback;

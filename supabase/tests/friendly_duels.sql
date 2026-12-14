begin;
do $$ declare ids uuid[]:=array[gen_random_uuid(),gen_random_uuid(),gen_random_uuid()];u uuid; begin
 perform set_config('strider.friendly.ids',array_to_json(ids)::text,true);
 foreach u in array ids loop
  insert into auth.users(id) values(u);
  insert into public.strider_profiles(user_id,moedas,crystals) values(u,0,1234);
 end loop;
end;$$;
set local role authenticated;
do $$ declare ids uuid[];a uuid;b uuid;c uuid;d uuid:=gen_random_uuid();blocked boolean;period text; begin
 select array_agg(value::uuid) into ids from jsonb_array_elements_text(current_setting('strider.friendly.ids')::jsonb);
 a:=ids[1];b:=ids[2];c:=ids[3];
 perform set_config('request.jwt.claim.sub',a::text,true);
 foreach period in array array['day','weekend','week'] loop
  d:=gen_random_uuid();
  perform public.strider_secure_action(a,'strider_create_duel',jsonb_build_object('p_period',period,'p_stake',0,'p_id',d));
  perform public.strider_create_duel(period,0,null,d);
  perform public.strider_cancel_duel(d);perform public.strider_cancel_duel(d);
 end loop;
 blocked:=false;
 begin perform public.strider_create_duel('day',50);exception when sqlstate '22023' then blocked:=true;end;
 if not blocked then raise exception 'FAIL wager accepted';end if;
 d:=gen_random_uuid();perform public.strider_create_duel('day',0,null,d);
 blocked:=false;begin perform public.strider_accept_duel(d);exception when others then blocked:=true;end;
 if not blocked then raise exception 'FAIL self accept';end if;
 perform set_config('request.jwt.claim.sub',b::text,true);
 perform public.strider_accept_duel(d);perform public.strider_accept_duel(d);
 perform set_config('request.jwt.claim.sub',c::text,true);
 blocked:=false;begin perform public.strider_accept_duel(d);exception when others then blocked:=true;end;
 if not blocked then raise exception 'FAIL second opponent accepted';end if;
 perform set_config('strider.friendly.duel',d::text,true);
end;$$;
reset role;
do $$ declare ids uuid[];d uuid:=current_setting('strider.friendly.duel')::uuid;stats jsonb;begin
 select array_agg(value::uuid) into ids from jsonb_array_elements_text(current_setting('strider.friendly.ids')::jsonb);
 insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota,created_at)
 values(ids[1],'friendly-win',now()-interval '10 minutes',5,1500,'[]',now()-interval '10 minutes');
 update public.strider_duels set starts_at=now()-interval '20 minutes',ends_at=now()-interval '5 minutes' where id=d;
 perform public.strider_settle_duels();perform public.strider_settle_duels();
 if not exists(select 1 from public.strider_duels where id=d and status='finished' and winner_side=0 and creator_km=5) then raise exception 'FAIL victory';end if;
 if exists(select 1 from public.strider_profiles where user_id=any(ids) and (moedas<>0 or crystals<>1234)) then raise exception 'FAIL currency changed';end if;
 if exists(select 1 from public.strider_arena_ledger where user_id=any(ids)) then raise exception 'FAIL ledger created';end if;
 if exists(select 1 from public.strider_wager_totals where user_id=any(ids)) then raise exception 'FAIL wager trophies counted';end if;
 perform set_config('request.jwt.claim.sub',ids[1]::text,true);
 stats:=public.strider_achievements();
 if not exists(select 1 from jsonb_array_elements(stats->'items') e where e->>'id'='du2' and (e->>'unlocked')::boolean) then raise exception 'FAIL victory trophy';end if;
end;$$;
rollback;
select 'PASS: duração, zero saldo, rejeição de apostas, aceite exclusivo, retries, vitória e troféus preservados; cristais intactos' as resultado;

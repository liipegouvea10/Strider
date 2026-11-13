begin;
do $$declare ids uuid[]:=array[gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid()];u uuid;begin
 perform set_config('strider.test.ids',array_to_json(ids)::text,true);
 foreach u in array ids loop insert into auth.users(id) values(u);insert into public.strider_profiles(user_id,moedas) values(u,1000);end loop;
end;$$;
set local role authenticated;
do $$declare ids uuid[];a uuid;b uuid;c uuid;g uuid:=gen_random_uuid();d uuid:=gen_random_uuid();t uuid:=gen_random_uuid();v int;denied boolean;begin
 select array_agg(value::uuid) into ids from jsonb_array_elements_text(current_setting('strider.test.ids')::jsonb);
 a:=ids[1];b:=ids[2];c:=ids[3];
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform public.strider_save_clan('Teste transacional',null,'Neon',g);
 perform set_config('strider.test.clan',g::text,true);
 denied:=false;begin perform public.strider_secure_action(b,'strider_join_clan',jsonb_build_object('p_clan',g));exception when others then denied:=true;end;
 if not denied then raise exception 'FAIL session owner mismatch accepted';end if;
 perform public.strider_secure_action(a,'strider_join_clan',jsonb_build_object('p_clan',g));
 for v in 2..5 loop perform set_config('request.jwt.claim.sub',ids[v]::text,true);perform public.strider_join_clan(g);end loop;
 perform set_config('request.jwt.claim.sub',a::text,true);
 for v in 2..4 loop perform public.strider_manage_member(g,ids[v],'promote');end loop;
 denied:=false;begin perform public.strider_manage_member(g,ids[5],'promote');exception when others then denied:=true;end;
 if not denied then raise exception 'FAIL fourth manager accepted';end if;
 perform set_config('request.jwt.claim.sub',b::text,true);
 denied:=false;begin perform public.strider_manage_member(g,c,'promote');exception when others then denied:=true;end;
 if not denied then raise exception 'FAIL non-owner changes governance';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform public.strider_create_duel('day',100,null,d);perform public.strider_create_duel('day',100,null,d);
 select moedas into v from public.strider_profiles where user_id=a;if v<>900 then raise exception 'FAIL escrow creator %',v;end if;
 perform set_config('request.jwt.claim.sub',b::text,true);
 perform public.strider_accept_duel(d);perform public.strider_accept_duel(d);
 select moedas into v from public.strider_profiles where user_id=b;if v<>900 then raise exception 'FAIL duplicate accept %',v;end if;
 perform set_config('request.jwt.claim.sub',c::text,true);
 denied:=false;begin perform public.strider_accept_duel(d);exception when others then denied:=true;end;
 if not denied then raise exception 'FAIL third opponent accepted';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform public.strider_create_duel('day',50,null,t);perform public.strider_cancel_duel(t);perform public.strider_cancel_duel(t);
 select moedas into v from public.strider_profiles where user_id=a;if v<>900 then raise exception 'FAIL cancel refund';end if;
 denied:=false;begin perform public.strider_create_duel('day',10000);exception when others then denied:=true;end;
 if not denied then raise exception 'FAIL overdraft accepted';end if;
 perform set_config('strider.test.duel',d::text,true);
end;$$;
reset role;
do $$declare ids uuid[];d uuid:=current_setting('strider.test.duel')::uuid;g uuid:=current_setting('strider.test.clan')::uuid;v int;ranking jsonb;h jsonb;t uuid;g2 uuid;begin
 select array_agg(value::uuid) into ids from jsonb_array_elements_text(current_setting('strider.test.ids')::jsonb);
 insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota,created_at) values(ids[1],'arena-score-test',now()-interval '10 minutes',5,1500,'[]',now()-interval '10 minutes');
 update public.strider_duels set starts_at=now()-interval '20 minutes',ends_at=now()-interval '5 minutes' where id=d;
 perform public.strider_settle_duels();perform public.strider_settle_duels();
 select moedas into v from public.strider_profiles where user_id=ids[1];if v<>1100 then raise exception 'FAIL winner payout %',v;end if;
 select moedas into v from public.strider_profiles where user_id=ids[2];if v<>900 then raise exception 'FAIL loser balance';end if;
 perform set_config('request.jwt.claim.sub',ids[1]::text,true);
 ranking:=public.strider_clan_ranking(g,'all');
 if (ranking->0->>'km')::numeric<>5 or (ranking->0->>'pace')::numeric<>300 or (ranking->0->>'seconds')::numeric<>1500 then raise exception 'FAIL ranking';end if;
 insert into public.strider_media(path,owner_id,kind,expires_at) values(ids[1]::text||'/expired.png',ids[1],'story',now()-interval '1 minute'),(ids[1]::text||'/active.png',ids[1],'story',now()+interval '24 hours');
 h:=public.strider_hub();if not exists(select 1 from jsonb_array_elements(h->'stories')s where s->>'path'=ids[1]::text||'/active.png') or exists(select 1 from jsonb_array_elements(h->'stories')s where s->>'path'=ids[1]::text||'/expired.png') then raise exception 'FAIL story expiration';end if;
 -- Empate: devolução para ambos, uma única vez.
 perform set_config('request.jwt.claim.sub',ids[3]::text,true);
 t:=public.strider_create_duel('day',25);
 perform set_config('request.jwt.claim.sub',ids[4]::text,true);perform public.strider_accept_duel(t);
 update public.strider_duels set starts_at=now()-interval '20 minutes',ends_at=now()-interval '5 minutes' where id=t;
 perform public.strider_settle_duels();perform public.strider_settle_duels();
 if exists(select 1 from public.strider_profiles where user_id in(ids[3],ids[4]) and moedas<>1000) then raise exception 'FAIL tie refund';end if;
 -- Vaga sem aceite: expiração devolve o depósito.
 perform set_config('request.jwt.claim.sub',ids[5]::text,true);t:=public.strider_create_duel('day',50);
 update public.strider_duels set starts_at=now()-interval '20 minutes',ends_at=now()-interval '5 minutes' where id=t;
 perform public.strider_settle_duels();
 select moedas into v from public.strider_profiles where user_id=ids[5];if v<>1000 then raise exception 'FAIL open expiry refund';end if;
 -- Escalações são congeladas no aceite; membros em comum impedem outro duelo.
 perform set_config('request.jwt.claim.sub',ids[6]::text,true);g2:=public.strider_save_clan('Equipe adversária',null,'Cyber');
 perform set_config('request.jwt.claim.sub',ids[1]::text,true);t:=public.strider_create_duel('day',0,g);
 perform set_config('request.jwt.claim.sub',ids[6]::text,true);perform public.strider_accept_duel(t,g2);
 perform set_config('request.jwt.claim.sub',ids[7]::text,true);perform public.strider_join_clan(g);
 if exists(select 1 from public.strider_duel_roster where duel_id=t and user_id=ids[7]) then raise exception 'FAIL roster changed after acceptance';end if;
 perform set_config('request.jwt.claim.sub',ids[2]::text,true);perform public.strider_join_clan(g2);
 perform set_config('request.jwt.claim.sub',ids[1]::text,true);t:=public.strider_create_duel('day',0,g);
 perform set_config('request.jwt.claim.sub',ids[6]::text,true);
 begin perform public.strider_accept_duel(t,g2);raise exception 'FAIL shared roster accepted';exception when raise_exception then
  if sqlerrm='FAIL shared roster accepted' then raise;end if;
 end;

end;$$;
set local role authenticated;
do $$declare ids uuid[];n int;denied boolean:=false;begin
 select array_agg(value::uuid) into ids from jsonb_array_elements_text(current_setting('strider.test.ids')::jsonb);
 perform set_config('request.jwt.claim.sub',ids[1]::text,true);
 select count(*) into n from public.strider_media where path=ids[1]::text||'/expired.png';
 if n<>0 then raise exception 'FAIL expired story visible via RLS';end if;
 begin perform public.strider_expired_story_paths();exception when insufficient_privilege then denied:=true;end;
 if not denied then raise exception 'FAIL cleanup paths accessible to app user';end if;
end;$$;
rollback;
select 'PASS: dono, limite de 3 co-gestores, escrow, aceite exclusivo, retries, estorno, liquidação, ranking e expiração de stories. Dados sintéticos revertidos.' as resultado;

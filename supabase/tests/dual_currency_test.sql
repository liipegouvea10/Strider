begin;
do $$declare u uuid:=gen_random_uuid();denied boolean:=false;txn text:=gen_random_uuid()::text;begin
 insert into auth.users(id) values(u);insert into public.strider_profiles(user_id,moedas,crystals) values(u,100,1000);
 perform set_config('request.jwt.claim.sub',u::text,true);
 begin perform public.strider_create_duel('day',200);exception when others then denied:=true;end;
 if not denied then raise exception 'FAIL crystals covered duel';end if;
 perform public.strider_apply_operation(u,gen_random_uuid(),'buy_frame','{"frame":"Branco","expected_price":500,"currency":"crystals"}');
 if (select coins from public.strider_profiles where user_id=u)<>100 or (select crystals from public.strider_profiles where user_id=u)<>500 then raise exception 'FAIL cosmetic currency';end if;
 update public.strider_rc_settings set enabled=true;
 perform public.strider_store_credit(u,'PLAY_STORE','PRODUCTION',txn,'pro1_renewal');
 perform public.strider_store_credit(u,'PLAY_STORE','PRODUCTION',txn,'pro1_renewal');
 if (select crystals from public.strider_profiles where user_id=u)<>1500 then raise exception 'FAIL duplicate credit';end if;
 perform public.strider_store_credit(u,'PLAY_STORE','PRODUCTION',txn,'pro1_renewal',true);
 if (select coins from public.strider_profiles where user_id=u)<>100 or (select crystals from public.strider_profiles where user_id=u)<>500 then raise exception 'FAIL refund isolation';end if;
end;$$;
rollback;
select 'PASS: duelo só Honra; moldura só cristais; crédito único; reembolso isolado' as resultado;

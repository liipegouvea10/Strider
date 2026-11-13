-- Run after migration 014, inside a transaction. All fixtures are rolled back.
begin;
do $$
declare u uuid:=gen_random_uuid();other_user uuid:=gen_random_uuid();op uuid:=gen_random_uuid();n integer;data jsonb;balance bigint;stamp timestamptz:=now();
begin
 insert into auth.users(id,email) values(u,'store-fixture-'||u||'@example.invalid'),(other_user,'store-fixture-'||other_user||'@example.invalid');
 insert into public.strider_profiles(user_id) values(u),(other_user) on conflict do nothing;
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform public.strider_submit_run_v2(u,'base',stamp,1.99,600,'[]',false);
 perform public.strider_submit_run_v2(u,'base',stamp,1.99,600,'[]',false);
 select moedas into balance from public.strider_profiles where user_id=u;
 if balance<>50 then raise exception 'Base/idempotency failed: %',balance;end if;
 perform public.strider_submit_run_v2(u,'fraction',stamp,.99,300,'[]',false);
 select moedas into balance from public.strider_profiles where user_id=u;
 if balance<>50 then raise exception 'Fractional kilometre rewarded';end if;
 insert into public.strider_subscriptions(user_id,plan,status,provider,reference,starts_at,expires_at,source)
 values(u,'pro1','active','googleplay','fixture:'||u,stamp-interval '1 day',stamp+interval '1 month','revenuecat');
 for n in 1..4 loop
  perform public.strider_submit_run_v2(u,'boost-'||n,stamp,1,360,'[]',true);
 end loop;
 select moedas into balance from public.strider_profiles where user_id=u;
 if balance<>275 then raise exception 'PRO weekly budget failed: %',balance;end if;
 data:=public.strider_entitlements();
 if (data->>'boost_remaining')::integer<>0 then raise exception 'PRO quota failed';end if;
 update public.strider_subscriptions set plan='pro2' where user_id=u;
 for n in 5..7 loop perform public.strider_submit_run_v2(u,'boost-'||n,stamp,1,360,'[]',true);end loop;
 select moedas into balance from public.strider_profiles where user_id=u;
 if balance<>525 then raise exception 'ELITE shared weekly quota failed: %',balance;end if;
 update public.strider_profiles set moedas=10000 where user_id=u;
 begin
  perform public.strider_apply_operation(u,gen_random_uuid(),'buy_frame','{"frame":"Neon","expected_price":1}');
  raise exception 'Stale price accepted';
 exception when sqlstate '22023' then null;end;
 perform public.strider_apply_operation(u,op,'buy_frame','{"frame":"Neon"}');
 perform public.strider_apply_operation(u,op,'buy_frame','{"frame":"Neon"}');
 select moedas into balance from public.strider_profiles where user_id=u;
 if balance<>7000 then raise exception 'Frame double-debit';end if;
 update public.strider_subscriptions set plan='pro3' where user_id=u;
 perform public.strider_equip_frame('Diamante');
 if exists(select 1 from public.strider_profiles where user_id=u and 'Diamante'=any(molduras_compradas)) then raise exception 'LEGEND rented frame became permanent';end if;
 update public.strider_subscriptions set expires_at=stamp-interval '1 second' where user_id=u;
 data:=public.strider_entitlements();
 if exists(select 1 from public.strider_profiles where user_id=u and moldura_equipada<>'Padrao') then raise exception 'Expired access retained';end if;
 if not exists(select 1 from public.strider_profiles where user_id=u and 'Neon'=any(molduras_compradas)) then raise exception 'Purchased frame lost';end if;
 update public.strider_rc_settings set enabled=true,allow_sandbox=false,coins_enabled=true where id;
 update public.strider_profiles set moedas=0 where user_id=u;
 perform public.strider_store_credit(u,'PLAY_STORE','PRODUCTION','fixture-tx-'||u,'strider_coins_500',false);
 perform public.strider_store_credit(u,'PLAY_STORE','PRODUCTION','fixture-tx-'||u,'strider_coins_500',false);
 perform public.strider_store_credit(other_user,'PLAY_STORE','PRODUCTION','fixture-tx-'||u,'strider_coins_500',false);
 select moedas into balance from public.strider_profiles where user_id=u;
 if balance<>500 or (select moedas from public.strider_profiles where user_id=other_user)<>0 then raise exception 'Purchase duplicated/transferred';end if;
 update public.strider_profiles set moedas=100 where user_id=u;
 perform public.strider_store_credit(u,'PLAY_STORE','PRODUCTION','fixture-tx-'||u,'strider_coins_500',true);
 perform public.strider_store_credit(u,'PLAY_STORE','PRODUCTION','fixture-tx-'||u,'strider_coins_500',true);
 if (select coin_debt from public.strider_profiles where user_id=u)<>400 then raise exception 'Refund debt wrong';end if;
 perform public.strider_store_credit(u,'PLAY_STORE','PRODUCTION','fixture-tx2-'||u,'strider_coins_500',false);
 select moedas into balance from public.strider_profiles where user_id=u;
 if balance<>100 or (select coin_debt from public.strider_profiles where user_id=u)<>0 then raise exception 'Refund debt repayment failed';end if;
 perform public.strider_store_credit(u,'PLAY_STORE','PRODUCTION','fixture-refund-first-'||u,'strider_coins_150',true);
 perform public.strider_store_credit(u,'PLAY_STORE','PRODUCTION','fixture-refund-first-'||u,'strider_coins_150',false);
 if (select moedas from public.strider_profiles where user_id=u)<>100 then raise exception 'Out-of-order refund failed';end if;
 perform public.strider_store_credit(u,'PLAY_STORE','PRODUCTION','fixture-legend-'||u,'legend_renewal',false);
 perform public.strider_store_credit(u,'PLAY_STORE','PRODUCTION','fixture-legend-'||u,'legend_renewal',false);
 if (select moedas from public.strider_profiles where user_id=u)<>6100 then raise exception 'LEGEND renewal duplicated';end if;
 if has_function_privilege('authenticated','public.strider_store_credit(uuid,text,text,text,text,boolean)','EXECUTE')
 or has_function_privilege('anon','public.strider_store_credit(uuid,text,text,text,text,boolean)','EXECUTE') then raise exception 'Client can credit money';end if;
 if not exists(select 1 from pg_class where oid='public.strider_store_receipts'::regclass and relrowsecurity) then raise exception 'Missing RLS';end if;
end; $$;
select 'OK — base, boosts, inventário, LEGEND, idempotência, transferência, reembolso, RLS e permissões' as resultado;
rollback;

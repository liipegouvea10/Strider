-- Fixtures isoladas, sem e-mails ou pagamentos; nenhuma alteração é mantida.
begin;
do $$ begin
 if exists(select 1 from auth.users where id::text like '00000000-0000-4000-8000-0000000b90%') then raise exception 'Fixture exists';end if;
end $$;
insert into auth.users(id,aud,role,email,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
select ('00000000-0000-4000-8000-0000000b90'||lpad(n::text,2,'0'))::uuid,'authenticated','authenticated',
 'strider-plans-'||n||'@example.invalid','{}','{}',now(),now() from generate_series(1,13)n;
insert into public.strider_profiles(user_id,nome)
select ('00000000-0000-4000-8000-0000000b90'||lpad(n::text,2,'0'))::uuid,'Fixture plans '||n from generate_series(1,13)n;
select public.strider_apply_subscription('00000000-0000-4000-8000-0000000b9001','pro1','stripe','fixture-pro1',now()-interval '1 day',now()+interval '30 days','fixture-pro1-event');
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-0000000b9001","role":"authenticated"}',true);
set local role authenticated;
select public.strider_submit_run_v2(auth.uid(),'boost1',now(),5,1500,'[]',true);
select public.strider_submit_run_v2(auth.uid(),'boost1',now(),5,1500,'[]',true);
select public.strider_submit_run_v2(auth.uid(),'boost2',now(),5,1200,'[]',true);
select public.strider_submit_run_v2(auth.uid(),'boost3',now(),5,1800,'[]',true);
do $$ declare a jsonb;begin
 if (select moedas from public.strider_profiles where user_id=auth.uid())<>480 then raise exception 'Boost quota/idempotency failed';end if;
 if (public.strider_entitlements()->>'boost_remaining')::int<>0 then raise exception 'Remaining boost failed';end if;
 if jsonb_array_length(public.strider_achievements()->'items')<>37 then raise exception 'Catalog lost trophies';end if;
 if not exists(select 1 from public.strider_achievement_unlocks where user_id=auth.uid() and code='v4') then raise exception 'Pace trophy missing';end if;
 begin
  perform public.strider_submit_run_v2(auth.uid(),'boost1',now(),5,1500,'[]',false);
  raise exception 'Changed boost accepted';
 exception when sqlstate '22023' then null;end;
 if has_function_privilege('authenticated','public.strider_apply_subscription(uuid,text,text,text,timestamptz,timestamptz,text,timestamptz)','execute') then raise exception 'Self upgrade allowed';end if;
 if has_table_privilege('authenticated','public.strider_subscriptions','insert') then raise exception 'Subscription writable';end if;
 if (public.strider_checkout_options('android')->>'enabled')::boolean then raise exception 'Payments unexpectedly enabled';end if;
 a:=public.strider_ranking('friends','all','pace');
 if jsonb_array_length(a->'items')<>1 or (a->'me'->>'pace')::numeric<>300 then raise exception 'Weighted pace/friends failed';end if;
end $$;
reset role;
update public.strider_profiles set moedas=0 where user_id='00000000-0000-4000-8000-0000000b9001';
insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota)
select ('00000000-0000-4000-8000-0000000b90'||lpad(n::text,2,'0'))::uuid,'rank',now(),20+n,9000,'[]' from generate_series(2,13)n;
set local role authenticated;
do $$ declare a jsonb;begin
 a:=public.strider_ranking('global','all','distance');
 if jsonb_array_length(a->'items')<>10 or (a->'me'->>'position')::int<=10 then raise exception 'Own ranking outside top10 missing';end if;
 perform public.strider_achievements();
 if not exists(select 1 from public.strider_achievement_unlocks where code='m2' and user_id=auth.uid()) then raise exception 'Spending relocked trophy';end if;
end $$;
reset role;
select public.strider_apply_subscription('00000000-0000-4000-8000-0000000b9002','pro2','stripe','fixture-pro2',now()-interval '1 day',now()+interval '30 days','fixture-pro2-event');
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-0000000b9002","role":"authenticated"}',true);
set local role authenticated;
select public.strider_submit_run_v2(auth.uid(),'auto',now(),5,1500,'[]',false);
do $$ begin
 if (select moedas from public.strider_profiles where user_id=auth.uid())<>240 then raise exception 'PRO2 automatic boost failed';end if;
end $$;
reset role;
-- Limites são aplicados também no banco; inserir fixtures não movimenta moedas.
update public.strider_subscriptions set reference='sub_fixture_guard' where user_id='00000000-0000-4000-8000-0000000b9001';
do $$ begin
 begin
  delete from auth.users where id='00000000-0000-4000-8000-0000000b9001';
  raise exception 'Recurring subscription orphaned';
 exception when others then
  if sqlerrm<>'Cancel subscription renewal before deleting account' then raise;end if;
 end;
end $$;
do $$ declare u uuid; lim int; i int;begin
 for u,lim in select user_id,case nome when 'Fixture plans 1' then 3 when 'Fixture plans 2' then 6 else 1 end
 from public.strider_profiles where user_id in('00000000-0000-4000-8000-0000000b9001','00000000-0000-4000-8000-0000000b9002','00000000-0000-4000-8000-0000000b9003') loop
  for i in 1..lim loop
   insert into public.strider_duels(creator_id,stake,period,starts_at,ends_at) values(u,0,'day',now(),now()+interval '1 hour');
  end loop;
  begin
   insert into public.strider_duels(creator_id,stake,period,starts_at,ends_at) values(u,0,'day',now(),now()+interval '1 hour');
   raise exception 'Duel limit bypassed';
  exception when others then if sqlerrm<>'Duel plan limit reached' then raise;end if;end;
 end loop;
end $$;
rollback;
select 'PASSOU: catálogo 37, ranking, pace ponderado, quota PRO1, retry, PRO2 automático, limites 1/3/6, direitos privados e checkout desativado. Fixtures revertidas.' as resultado;

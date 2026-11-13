-- Testes de integração transacionais: usuários e treinos sintéticos desaparecem com ROLLBACK.
begin;
do $$
declare a uuid := gen_random_uuid(); b uuid := gen_random_uuid();
begin
  perform set_config('strider.test.a',a::text,true);
  perform set_config('strider.test.b',b::text,true);
  perform set_config('strider.test.op',gen_random_uuid()::text,true);
  perform set_config('strider.test.dt',(now()-interval '10 minutes')::text,true);
  insert into auth.users(id) values(a),(b);
  perform set_config('request.jwt.claim.sub',a::text,true);
  perform set_config('request.jwt.claims',json_build_object('sub',a,'role','authenticated')::text,true);
end;
$$;
set local role authenticated;
do $$
declare
  v record;
  v_coins bigint;
  v_count integer;
  v_page jsonb;
  v_refused boolean := false;
begin
  select current_setting('strider.test.a')::uuid as a, current_setting('strider.test.b')::uuid as b, current_setting('strider.test.op')::uuid as op, current_setting('strider.test.dt')::timestamptz as dt into v;
  perform public.strider_ensure_profile();
  perform public.strider_submit_run(v.a,'smoke-run',v.dt,5,1500,'[]');
  perform public.strider_submit_run(v.a,'smoke-run',v.dt,5,1500,'[]');
  select moedas,corridas into v_coins,v_count from public.strider_profiles where user_id=v.a;
  if v_coins <> 120 or v_count <> 1 then raise exception 'FAIL duplicate run rewards'; end if;
  begin
    perform public.strider_submit_run(v.a,'smoke-run',v.dt,6,1500,'[]');
  exception when others then v_refused := true; end;
  if not v_refused then raise exception 'FAIL mismatched run accepted'; end if;
  perform public.strider_apply_operation(v.a,v.op,'buy_frame','{"frame":"Neon"}');
  perform public.strider_apply_operation(v.a,v.op,'buy_frame','{"frame":"Neon"}');
  select moedas into v_coins from public.strider_profiles where user_id=v.a;
  if v_coins <> 0 then raise exception 'FAIL purchase balance'; end if;
  perform public.strider_apply_operation(v.a,gen_random_uuid(),'profile','{"name":"Teste transacional","avatar":"🏃","frame":"Neon"}');
  v_page := public.strider_sync_page();
  if v_page->'profile'->>'nome' <> 'Teste transacional' or jsonb_array_length(v_page->'runs') <> 1 then
    raise exception 'FAIL profile snapshot';
  end if;
  v_refused := false;
  begin
    update public.strider_profiles set moedas=99999 where user_id=v.a;
  exception when insufficient_privilege then v_refused := true; end;
  if not v_refused then raise exception 'FAIL direct wallet write allowed'; end if;
  perform set_config('request.jwt.claim.sub',v.b::text,true);
  perform set_config('request.jwt.claims',json_build_object('sub',v.b,'role','authenticated')::text,true);
  perform public.strider_ensure_profile();
  select count(*) into v_count from public.strider_profiles where user_id=v.a;
  if v_count <> 0 then raise exception 'FAIL RLS profile isolation'; end if;
  select count(*) into v_count from public.strider_runs where user_id=v.a;
  if v_count <> 0 then raise exception 'FAIL RLS run isolation'; end if;
  select count(*) into v_count from public.strider_wallet_ledger where user_id=v.a;
  if v_count <> 0 then raise exception 'FAIL RLS ledger isolation'; end if;
  v_refused := false;
  begin
    perform public.strider_submit_run(v.a,'other-account-run',v.dt,5,1500,'[]');
  exception when others then v_refused := true; end;
  if not v_refused then raise exception 'FAIL account switch accepted'; end if;
  v_page := public.strider_sync_page();
  if v_page->'profile'->>'user_id' <> v.b::text or jsonb_array_length(v_page->'runs') <> 0 then
    raise exception 'FAIL second account snapshot';
  end if;
end;
$$;
rollback;
select 'PASS: idempotência, compras, perfil, bloqueio de saldo direto, RLS entre contas e troca de sessão. Testes revertidos.' as resultado;

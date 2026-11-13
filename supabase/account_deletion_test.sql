-- Apenas fixtures criadas nesta transação; ROLLBACK não deixa contas ou alterações.
begin;
do $$ begin
 if exists(select 1 from auth.users where id in (
 '00000000-0000-4000-8000-0000000f7001','00000000-0000-4000-8000-0000000f7002','00000000-0000-4000-8000-0000000f7003')) then
 raise exception 'Fixture already exists; abort'; end if;
end $$;
insert into auth.users(id,aud,role,email,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
select ('00000000-0000-4000-8000-0000000f700'||n)::uuid,'authenticated','authenticated',
 'strider-delete-fixture-'||n||'@example.invalid','{}','{}',now(),now() from generate_series(1,3)n;
insert into public.strider_profiles(user_id,nome,moedas)
select ('00000000-0000-4000-8000-0000000f700'||n)::uuid,'Fixture exclusão '||n,500 from generate_series(1,3)n;
insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota)
values('00000000-0000-4000-8000-0000000f7001','fixture-run',now(),5,1500,'[]');
insert into public.strider_wallet_ledger values('00000000-0000-4000-8000-0000000f7001','fixture-run',120,now());
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-0000000f7001","role":"authenticated"}',true);
select public.strider_save_clan('Fixture exclusão',null,'Neon','00000000-0000-4000-8000-0000000f7100');
insert into public.strider_clan_members(clan_id,user_id,role)
values('00000000-0000-4000-8000-0000000f7100','00000000-0000-4000-8000-0000000f7003','manager');
select public.strider_create_duel('day',50,null,'00000000-0000-4000-8000-0000000f7200');
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-0000000f7002","role":"authenticated"}',true);
select public.strider_accept_duel('00000000-0000-4000-8000-0000000f7200');

-- Metadado sintético: não é feito upload nem removido arquivo físico algum.
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-0000000f7001","role":"authenticated"}',true);
do $$ begin
 begin
  insert into storage.objects(bucket_id,name,owner_id) values
   ('strider-media','00000000-0000-4000-8000-0000000f7001/fixture.png','00000000-0000-4000-8000-0000000f7001');
  if jsonb_array_length(public.strider_delete_media_paths())<>1 then raise exception 'Missing own media'; end if;
  begin
   perform public.strider_delete_account();
   raise exception 'Media guard did not block deletion';
  exception when others then
   if sqlerrm <> 'Remove account media first' then raise; end if;
  end;
  raise exception 'ROLLBACK_STORAGE_FIXTURE';
 exception when others then
  if sqlerrm <> 'ROLLBACK_STORAGE_FIXTURE' then raise; end if;
 end;
end $$;
set local role authenticated;
select public.strider_delete_account();
reset role;
do $$ begin
 if exists(select 1 from auth.users where id='00000000-0000-4000-8000-0000000f7001') then raise exception 'Auth survived'; end if;
 if exists(select 1 from public.strider_profiles where user_id='00000000-0000-4000-8000-0000000f7001') then raise exception 'Profile survived'; end if;
 if exists(select 1 from public.strider_runs where user_id='00000000-0000-4000-8000-0000000f7001') then raise exception 'Runs survived'; end if;
 if exists(select 1 from public.strider_duel_roster where user_id='00000000-0000-4000-8000-0000000f7001') then raise exception 'Roster survived'; end if;
 if (select moedas from public.strider_profiles where user_id='00000000-0000-4000-8000-0000000f7002')<>500 then raise exception 'Opponent refund failed'; end if;
 if (select owner_id from public.strider_clans where id='00000000-0000-4000-8000-0000000f7100')<>'00000000-0000-4000-8000-0000000f7003'::uuid then raise exception 'Clan transfer failed'; end if;
 if not exists(select 1 from public.strider_duels where id='00000000-0000-4000-8000-0000000f7200' and creator_id is null and status='cancelled') then raise exception 'Duel anonymization failed'; end if;
 if public.strider_account_active() then raise exception 'Deleted account still active'; end if;
 if has_function_privilege('anon','public.strider_delete_account()','EXECUTE') then raise exception 'Anonymous access allowed'; end if;
 if (select count(*) from auth.users where id in ('00000000-0000-4000-8000-0000000f7002','00000000-0000-4000-8000-0000000f7003'))<>2 then raise exception 'Other users changed'; end if;
end $$;
rollback;
select 'PASSOU: exclusão própria, autenticação, cascatas, proteção de mídia, estorno, liderança e anonimização; fixtures desfeitas.' as resultado;

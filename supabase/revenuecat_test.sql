-- Fixtures de assinaturas; nenhuma compra, nenhuma conta real; ROLLBACK final.
begin;
do $$ begin
 if exists(select 1 from auth.users where id::text like '00000000-0000-4000-8000-0000000c13%') then raise exception 'Fixture exists';end if;
end $$;
insert into auth.users(id,aud,role,email,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
select ('00000000-0000-4000-8000-0000000c130'||n)::uuid,'authenticated','authenticated','rc-'||n||'@example.invalid','{}','{}',now(),now() from generate_series(1,2)n;
insert into public.strider_profiles(user_id,nome) select ('00000000-0000-4000-8000-0000000c130'||n)::uuid,'RC Fixture '||n from generate_series(1,2)n;
update public.strider_rc_settings set enabled=true;
do $$
declare u uuid:='00000000-0000-4000-8000-0000000c1301'; t uuid:=gen_random_uuid();t2 uuid:=gen_random_uuid();access jsonb;
begin
 access:=jsonb_build_object('plan','pro2','provider','apple','environment','PRODUCTION','starts_at',now()-interval '1 day','expires_at',now()+interval '30 days');
 if public.strider_rc_claim(u,t,'fixture-initial')<>'claimed' then raise exception 'Claim failed';end if;
 if public.strider_rc_claim(u,t2,'fixture-renewal')<>'busy' then raise exception 'Concurrent claim allowed';end if;
 begin
  perform public.strider_rc_apply(u,t2,'fixture-initial',1,access);raise exception 'Wrong lease accepted';
 exception when others then if sqlerrm<>'Stale lease' then raise;end if;end;
 perform public.strider_rc_apply(u,t,'fixture-initial',100,access);
 if public.strider_effective_plan(u)<>'pro2' then raise exception 'PRO2 missing';end if;
 if public.strider_rc_claim(u,t,'fixture-initial')<>'done' then raise exception 'Replay not deduplicated';end if;
 update public.strider_profiles set moldura_equipada='PRO2' where user_id=u;
 if public.strider_rc_claim(u,t2,'fixture-downgrade')<>'claimed' then raise exception 'Next claim failed';end if;
 begin
  perform public.strider_rc_apply(u,t2,'fixture-downgrade',99,access);raise exception 'Stale snapshot accepted';
 exception when others then if sqlerrm<>'Stale snapshot' then raise;end if;end;
 access:=access||'{"plan":"pro1"}'::jsonb;
 perform public.strider_rc_apply(u,t2,'fixture-downgrade',200,access);
 if public.strider_effective_plan(u)<>'pro1' or (select moldura_equipada from public.strider_profiles where user_id=u)<>'Padrao' then raise exception 'Downgrade frame failed';end if;
 if public.strider_rc_claim(u,t,'fixture-sandbox')<>'claimed' then raise exception 'Claim sandbox failed';end if;
 begin
  perform public.strider_rc_apply(u,t,'fixture-sandbox',300,access||'{"environment":"SANDBOX"}');raise exception 'Sandbox granted in production';
 exception when others then if sqlerrm<>'Invalid native subscription' then raise;end if;end;
 perform public.strider_rc_release(u,t);
 begin
  perform public.strider_rc_apply(u,null,'fixture-unleased',300,'{"plan":"basic"}');raise exception 'Null lease accepted';
 exception when others then if sqlerrm<>'Stale lease' then raise;end if;end;
 if public.strider_rc_claim(u,t,'fixture-expiration')<>'claimed' then raise exception 'Claim expiration failed';end if;
 perform public.strider_rc_apply(u,t,'fixture-expiration',300,'{"plan":"basic"}');
 if public.strider_effective_plan(u)<>'basic' then raise exception 'Expiration retained PRO';end if;
 if not exists(select 1 from public.strider_profiles where user_id=u and 'PRO2'=any(molduras_compradas)) then raise exception 'Inventory erased';end if;
 if public.strider_rc_claim('00000000-0000-4000-8000-0000000c1399',t,'fixture-deleted')<>'missing' then raise exception 'Deleted account resurrected';end if;
 if has_function_privilege('authenticated','public.strider_rc_apply(uuid,uuid,text,bigint,jsonb)','execute') then raise exception 'Client can grant PRO';end if;
 if has_function_privilege('service_role','public.strider_apply_subscription(uuid,text,text,text,timestamptz,timestamptz,text,timestamptz)','execute') then raise exception 'Legacy gateway can grant PRO';end if;
 if has_table_privilege('authenticated','public.strider_rc_events','select') then raise exception 'Private events exposed';end if;
end $$;
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-0000000c1301","role":"authenticated"}',true);
set local role authenticated;
do $$ begin
 if (public.strider_checkout_options('android')->>'enabled')::boolean then raise exception 'Legacy checkout enabled';end if;
 if not (public.strider_iap_options('android')->>'enabled')::boolean then raise exception 'Native gate failed';end if;
 if (public.strider_iap_options('web')->>'enabled')::boolean then raise exception 'Web checkout enabled';end if;
end $$;
reset role;
rollback;
select 'PASSOU: RevenueCat, PRO2/PRO1, expiração, inventário, idempotência, concorrência, snapshot obsoleto, sandbox isolado, usuário excluído, RLS e checkout externo bloqueado. Fixtures revertidas.' as resultado;

-- Rollback fixtures: never changes a real runner's progression.
begin;
do $$
declare u uuid:=gen_random_uuid();r uuid:=gen_random_uuid();n integer;data jsonb;blocked boolean;
begin
 insert into auth.users(id,email) values(u,'prestige-fixture-'||u||'@example.invalid');
 insert into public.strider_profiles(user_id) values(u) on conflict do nothing;
 perform set_config('request.jwt.claim.sub',u::text,true);
 update public.strider_profiles set km_total=999.999,moedas=1234,molduras_compradas=array['Padrao','Neon'] where user_id=u;
 blocked:=false;
 begin perform public.strider_activate_prestige(r,0);exception when others then blocked:=true;end;
 if not blocked then raise exception 'Early prestige accepted';end if;
 update public.strider_profiles set km_total=1250 where user_id=u;
 data:=public.strider_activate_prestige(r,0);
 if data->>'prestige'<>'1' or (data->>'prestige_base_km')::numeric<>1250 then raise exception 'Visual reset failed';end if;
 if public.strider_activate_prestige(r,0)<>data then raise exception 'Receipt not idempotent';end if;
 blocked:=false;
 begin perform public.strider_activate_prestige(gen_random_uuid(),0);exception when others then blocked:=true;end;
 if not blocked then raise exception 'Stale expected prestige accepted';end if;
 blocked:=false;
 begin perform public.strider_activate_prestige(gen_random_uuid(),1);exception when others then blocked:=true;end;
 if not blocked then raise exception 'Same distance counted twice';end if;
 insert into public.strider_subscriptions(user_id,plan,status,provider,reference,starts_at,expires_at,source)
 values(u,'pro3','active','googleplay','prestige-fixture:'||u,now()-interval '1 day',now()+interval '1 month','revenuecat');
 if public.strider_frame_allowed(u,'Imortal') then raise exception 'LEGEND bypasses prestige';end if;
 for n in 1..4 loop
  update public.strider_profiles set km_total=km_total+1000 where user_id=u;
  data:=public.strider_activate_prestige(gen_random_uuid(),n);
 end loop;
 if (select prestige from public.strider_profiles where user_id=u)<>5 then raise exception 'Fifth prestige failed';end if;
 update public.strider_subscriptions set expires_at=now()-interval '1 second' where user_id=u;
 perform public.strider_equip_frame('Imortal');
 data:=public.strider_entitlements();
 if not exists(select 1 from public.strider_profiles where user_id=u and km_total=5250 and prestige_base_km=5250 and moedas=1234 and 'Neon'=any(molduras_compradas) and 'Imortal'=any(molduras_compradas) and moldura_equipada='Imortal') then raise exception 'Lifetime, coins or permanent ownership lost';end if;
 update public.strider_profiles set km_total=6250 where user_id=u;
 blocked:=false;
 begin perform public.strider_activate_prestige(gen_random_uuid(),5);exception when others then blocked:=true;end;
 if not blocked then raise exception 'Sixth prestige accepted';end if;
 if (select count(*) from public.strider_prestige_receipts where user_id=u)<>5 then raise exception 'Duplicate receipts';end if;
 if has_table_privilege('authenticated','public.strider_prestige_receipts','INSERT') or has_function_privilege('anon','public.strider_activate_prestige(uuid,integer)','EXECUTE') then raise exception 'Unsafe prestige grants';end if;
 if (select weekly_boost_limit from public.strider_plan_catalog where id='pro1')<>1 or (select weekly_boost_limit from public.strider_plan_catalog where id='pro2')<>3 or (select weekly_boost_limit from public.strider_plan_catalog where id='pro3')<>5 then raise exception 'Quota mismatch';end if;
end; $$;
select 'OK — patentes, 5 prestígios, idempotência, histórico, Imortal e cotas 1/3/5' as resultado;
rollback;

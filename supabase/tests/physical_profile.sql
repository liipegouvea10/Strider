begin;
do $$
declare u uuid:=gen_random_uuid();v uuid:=gen_random_uuid();data jsonb;bad boolean;
begin
 insert into auth.users(id,email) values(u,'physical-fixture-'||u||'@example.invalid'),(v,'physical-fixture-'||v||'@example.invalid');
 perform set_config('strider.test_physical_user',u::text,true);
 perform set_config('request.jwt.claim.sub',u::text,true);
 data:=public.strider_save_physical_profile(70.5,175,35,'nao_informado');
 if data->>'weight_kg'<>'70.5' or (data->>'age_years')::integer<>35 then raise exception 'Physical save failed';end if;
 data:=public.strider_sync_page();
 if data->'physical_profile'->>'gender'<>'nao_informado' then raise exception 'Physical sync missing';end if;
 perform public.strider_save_physical_profile(71,175,36,'masculino');
 if (select count(*) from public.strider_physical_profiles where user_id=u)<>1 then raise exception 'Duplicated onboarding';end if;
 if (select moedas from public.strider_profiles where user_id=u)<>0 then raise exception 'Health save changed economy';end if;
 bad:=false;begin perform public.strider_save_physical_profile('NaN',175,36,'masculino');exception when sqlstate '22023' then bad:=true;end;
 if not bad then raise exception 'NaN accepted';end if;
 bad:=false;begin perform public.strider_save_physical_profile(0,175,36,'masculino');exception when sqlstate '22023' then bad:=true;end;
 if not bad then raise exception 'Invalid weight accepted';end if;
 bad:=false;begin perform public.strider_save_physical_profile(70,175,0,'masculino');exception when sqlstate '22023' then bad:=true;end;
 if not bad then raise exception 'Invalid age accepted';end if;
 perform set_config('request.jwt.claim.sub',v::text,true);
 if public.strider_get_physical_profile() is not null then raise exception 'Foreign profile leaked';end if;
 perform public.strider_save_physical_profile(80,180,60,'feminino');
 if has_table_privilege('authenticated','public.strider_physical_profiles','UPDATE') or has_table_privilege('anon','public.strider_physical_profiles','SELECT') or has_function_privilege('anon','public.strider_save_physical_profile(numeric,numeric,integer,text)','EXECUTE') then raise exception 'Unsafe grants';end if;
 perform set_config('request.jwt.claim.sub',u::text,true);
end; $$;
set local role authenticated;
do $$ begin
 if (select count(*) from public.strider_physical_profiles)<>1 then raise exception 'RLS not private';end if;
 if exists(select 1 from public.strider_physical_profiles where user_id<>auth.uid()) then raise exception 'RLS leaked other user';end if;
 if (public.strider_get_physical_profile()->>'weight_kg')::numeric<>71 then raise exception 'Own read failed';end if;
end; $$;
reset role;
select 'OK — dados físicos privados, validação, edição, sincronização, RLS e economia preservada' as resultado;
rollback;

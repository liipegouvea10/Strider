begin;
insert into auth.users(id,email) values('dddddddd-1111-4111-8111-111111111111','public-owner@example.invalid'),('dddddddd-1111-4111-8111-111111111112','public-viewer@example.invalid');
insert into public.strider_profiles(user_id,km_total,corridas) select id,25,2 from auth.users where email like 'public-%@example.invalid';
insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota)
 select 'dddddddd-1111-4111-8111-111111111111',id,now(),1,300,'[]' from unnest(array['visible','secret']) id;
insert into public.strider_activity_details(user_id,run_id,details,km,seconds,route,recorded_at)
 select 'dddddddd-1111-4111-8111-111111111111',id,
 jsonb_build_object('media',jsonb_build_array(jsonb_build_object('kind','photo','storage',id||'.png')),'private_notes','never publish this','splits','[]'::jsonb,'pace_series','[]'::jsonb),1,300,'[]',now() from unnest(array['visible','secret']) id;
insert into public.strider_posts(id,user_id,run_id,visibility)
select gen_random_uuid(),'dddddddd-1111-4111-8111-111111111111',id,case when id='visible' then 'public' else 'friends' end from unnest(array['visible','secret']) id;
set local role authenticated;
do $$
declare d jsonb; p jsonb;
begin
 perform set_config('request.jwt.claim.sub','dddddddd-1111-4111-8111-111111111112',true);
 d:=public.strider_public_gallery('dddddddd-1111-4111-8111-111111111111');
 if d->>'count'<>'1' or d::text like '%secret.png%' or d::text like '%never publish%' then raise exception 'Private media leaked: %',d;end if;
 if d->'items'->0->'media'->0->>'storage'<>'visible.png' then raise exception 'Public photo missing';end if;
 d:=public.strider_public_profile_details('dddddddd-1111-4111-8111-111111111111');
 if d->>'km_total'<>'25' or d->>'seconds'<>'600' or d::text like '%private_notes%' or d::text like '%email%' then raise exception 'Wrong public metrics';end if;
 p:=public.strider_public_runs('dddddddd-1111-4111-8111-111111111111');
 if p->>'count'<>'1' then raise exception 'Private run leaked';end if;
 if has_function_privilege('anon','public.strider_public_profile_details(uuid)','EXECUTE') then raise exception 'Anonymous access';end if;
end;$$;
rollback;


begin;
do $$
declare u uuid:=gen_random_uuid();b uuid:=gen_random_uuid();rain_run text:=gen_random_uuid()::text;stamp timestamptz:=now();n integer;j jsonb;before_count integer;
begin
 insert into auth.users(id,email) values(u,'rpg-fixture-'||u||'@example.invalid'),(b,'rpg-fixture-'||b||'@example.invalid');
 insert into public.strider_profiles(user_id) values(u),(b) on conflict do nothing;
 perform set_config('request.jwt.claim.sub',u::text,true);
 -- Monday through Sunday: duplicate runs on one date are not extra streak days.
 for n in 0..5 loop
  perform public.strider_submit_run_v3(u,'day-'||n,'2026-11-02 09:30Z'::timestamptz+n*interval '1 day',5,1800,'[]',false,-180,null);
 end loop;
 perform public.strider_submit_run_v3(u,'same-day','2026-11-02 09:40Z',1,600,'[]',false,-180,null);
 if exists(select 1 from public.strider_achievement_unlocks where user_id=u and code='rpg_streak') then raise exception 'Duplicate date counted';end if;
 perform public.strider_submit_run_v3(u,'day-6','2026-11-08 09:30Z',5,1800,'[]',false,-180,null);
 perform public.strider_submit_run_v3(u,'night','2026-11-09 01:05Z',3,810,'[]',false,-180,null);
 if (select count(*) from public.strider_achievement_unlocks where user_id=u and code in('rpg_sunrise','rpg_night','rpg_weekend','rpg_streak','rpg_wind'))<>5 then raise exception 'RPG milestones missing';end if;
 -- Exact 07:00 is outside sunrise; 4:30/km only qualifies at >=3km.
 perform set_config('request.jwt.claim.sub',b::text,true);
 perform public.strider_submit_run_v3(b,'boundary','2026-11-08 10:00Z',2.99,800,'[]',false,-180,null);
 if exists(select 1 from public.strider_achievement_unlocks where user_id=b and code in('rpg_sunrise','rpg_wind')) then raise exception 'Boundary condition failed';end if;
 perform public.strider_submit_run_v3(b,'friday','2026-11-06 16:00Z',6,2400,'[]',false,-180,null);
 perform public.strider_submit_run_v3(b,'saturday','2026-11-07 16:00Z',4,1800,'[]',false,-180,null);
 if exists(select 1 from public.strider_achievement_unlocks where user_id=b and code='rpg_weekend') then raise exception 'Weekday distance included';end if;
 perform public.strider_submit_run_v3(b,rain_run,stamp,3,900,'[{"lat":-22.9,"lng":-43.2,"weather":"Rain"}]',false,-180,stamp-interval '20 minutes');
 if exists(select 1 from public.strider_achievement_unlocks where user_id=b and code='rpg_storm') then raise exception 'Client forged weather';end if;
 j:=public.strider_weather_claim(b,rain_run,'end',-22.9,-43.2);
 perform public.strider_weather_commit(b,rain_run,'end','["Rain"]',stamp);
 if not exists(select 1 from public.strider_achievement_unlocks where user_id=b and code='rpg_storm') then raise exception 'Confirmed rain missing';end if;
 select count(*) into before_count from public.strider_achievement_unlocks where user_id=b;
 perform public.strider_submit_run_v3(b,rain_run,stamp,3,900,'[{"lat":-22.9,"lng":-43.2,"weather":"Rain"}]',false,-180,stamp-interval '20 minutes');
 if (select count(*) from public.strider_achievement_unlocks where user_id=b)<>before_count then raise exception 'Duplicate medal';end if;
 begin
  perform public.strider_submit_run_v3(b,rain_run,stamp,3,900,'[{"lat":-22.9,"lng":-43.2,"weather":"Rain"}]',false,120,stamp-interval '20 minutes');
  raise exception 'Timezone changed on retry';
 exception when sqlstate '22023' then null;end;
 if has_function_privilege('authenticated','public.strider_weather_commit(uuid,text,text,jsonb,timestamptz)','EXECUTE')
 or has_function_privilege('anon','public.strider_rpg_evaluate(uuid)','EXECUTE') then raise exception 'Medal escalation';end if;
end; $$;
select 'OK — horários, fuso, fim de semana, sequência, pace, clima confirmado, retry e permissões' as resultado;
rollback;

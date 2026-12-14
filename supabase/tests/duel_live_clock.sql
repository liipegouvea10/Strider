begin;
do $$begin
 if exists(select from public.strider_duels where id='99999999-6666-4666-8666-000000000001') and not exists(select from public.strider_duels where id='99999999-6666-4666-8666-000000000001' and starts_at='2026-11-20T10:00:00Z' and ends_at='2026-12-01T10:00:00Z' and started_at='2026-11-20T10:00:00Z' and not start_on_accept) then raise exception 'Active legacy clock changed';end if;
 if public.strider_duel_end('2026-11-28T15:00:00-03','weekend') is distinct from '2026-11-29T23:59:59.999999-03'::timestamptz then raise exception 'Weekend boundary incorrect';end if;
end $$;

insert into auth.users(id,email,email_confirmed_at) select ('99999999-1111-4111-8111-'||lpad(n::text,12,'0'))::uuid,'duel-clock-'||n||'@example.invalid',now() from generate_series(1,4)n;
insert into public.strider_profiles(user_id,nome) select id,'Clock test' from auth.users where id::text like '99999999-1111-%';
set local role authenticated;
do $$declare a uuid:='99999999-1111-4111-8111-000000000001';b uuid:='99999999-1111-4111-8111-000000000002';g uuid:='99999999-2222-4222-8222-000000000001';h uuid:='99999999-2222-4222-8222-000000000002';v_duel uuid;d public.strider_duels;first_start timestamptz;p text;begin
 perform set_config('request.jwt.claim.sub',a::text,true);perform public.strider_save_clan('Clock clan A',null,'Neon',g);
 perform set_config('request.jwt.claim.sub',b::text,true);perform public.strider_save_clan('Clock clan B',null,'Neon',h);
 foreach p in array array['day','weekend','week','month'] loop
  perform set_config('request.jwt.claim.sub',a::text,true);v_duel:=gen_random_uuid();perform public.strider_create_duel(p,0,null,v_duel);
  select * into d from public.strider_duels where strider_duels.id=v_duel;
  if d.started_at is not null then raise exception 'Clock started before accept';end if;
  perform set_config('request.jwt.claim.sub',b::text,true);perform public.strider_accept_duel(v_duel);
  select * into d from public.strider_duels where strider_duels.id=v_duel;
  if d.started_at is null or d.started_at<>d.starts_at or d.accepted_at<>d.started_at or d.ends_at<=d.started_at then raise exception 'Acceptance timestamp inconsistent';end if;
  if p='day' and d.ends_at-d.started_at<>interval '24 hours' then raise exception 'Daily not 24h';end if;
  if p='week' and d.ends_at-d.started_at<>interval '168 hours' then raise exception 'Weekly not 7 days';end if;
  if p='month' and d.ends_at-d.started_at<>interval '720 hours' then raise exception 'Monthly not 30 days';end if;
  if p='weekend' and (extract(isodow from d.ends_at at time zone 'America/Sao_Paulo')<>7 or (d.ends_at at time zone 'America/Sao_Paulo')::time<time '23:59:59') then raise exception 'Weekend not Sunday evening';end if;
  first_start:=d.started_at;perform public.strider_accept_duel(v_duel);
  if (select started_at from public.strider_duels where strider_duels.id=v_duel)<>first_start then raise exception 'Retry restarted clock';end if;
  perform public.strider_finalize_duel(v_duel);
  if (select status from public.strider_duels where strider_duels.id=v_duel)<>'active' then raise exception 'Finalized early';end if;
  -- Fixture expires only this duel to free the existing Basic plan slot.
  execute 'reset role';update public.strider_duels set starts_at=now()-interval '2 days',ends_at=now()-interval '1 second' where strider_duels.id=v_duel;execute 'set local role authenticated';
  perform public.strider_finalize_duel(v_duel);
  if (select status from public.strider_duels where strider_duels.id=v_duel)<>'draw' then raise exception 'Expiry did not settle';end if;
 end loop;
 perform set_config('request.jwt.claim.sub',a::text,true);v_duel:=gen_random_uuid();perform public.strider_create_duel('month',0,g,v_duel);
 perform set_config('request.jwt.claim.sub',b::text,true);perform public.strider_accept_duel(v_duel,h);
 select * into d from public.strider_duels where strider_duels.id=v_duel;
 if d.ends_at-d.started_at<>interval '720 hours' or (select count(*) from public.strider_duel_roster where duel_id=v_duel)<>2 then raise exception 'Clan acceptance clock/roster broken';end if;
end $$;
reset role;
rollback;

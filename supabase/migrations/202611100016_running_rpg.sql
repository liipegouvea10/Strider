begin;
alter table public.strider_runs add column local_utc_offset_minutes integer check(local_utc_offset_minutes between -840 and 840);
alter table public.strider_runs add column started_at timestamptz;
insert into public.strider_achievement_catalog(code,title,description,category,rarity,metric,threshold) values
 ('rpg_sunrise','Despertar do Sol','Conclua um treino entre 05h00 e 06h59, no horário local.','RPG de corrida','incomum','rpg_sunrise',1),
 ('rpg_night','Sombra da Noite','Conclua um treino a partir das 22h00, no horário local.','RPG de corrida','incomum','rpg_night',1),
 ('rpg_storm','Senhor da Tempestade','Conclua um treino com chuva ou trovoada confirmada pela OpenWeather.','RPG de corrida','epico','rpg_storm',1),
 ('rpg_weekend','Guerreiro de Fim de Semana','Some 10 km no sábado e domingo de um mesmo fim de semana.','RPG de corrida','raro','rpg_weekend',1),
 ('rpg_streak','A Máquina','Registre corridas em 7 dias locais consecutivos.','RPG de corrida','raro','rpg_streak',1),
 ('rpg_wind','Pé de Vento','Complete pelo menos 3 km com pace médio de até 4:30/km.','RPG de corrida','epico','rpg_wind',1);

create table public.strider_weather_observations (
 user_id uuid not null references public.strider_profiles(user_id) on delete cascade,
 run_id text not null check(length(run_id) between 1 and 80),phase text not null check(phase in('start','end')),
 lat numeric not null check(lat between -90 and 90),lon numeric not null check(lon between -180 and 180),
 requested_at timestamptz not null default now(),status text not null default 'pending' check(status in('pending','complete')),
 conditions jsonb,observed_at timestamptz,primary key(user_id,run_id,phase)
);
create index strider_weather_user_time on public.strider_weather_observations(user_id,requested_at desc);
create table public.strider_weather_cache(grid text primary key,conditions jsonb not null,observed_at timestamptz not null,fetched_at timestamptz not null default now());
create table public.strider_weather_budget(kind text primary key check(kind in('minute','day')),period timestamptz not null,requests integer not null);
alter table public.strider_weather_observations enable row level security;
alter table public.strider_weather_cache enable row level security;
alter table public.strider_weather_budget enable row level security;
revoke all on public.strider_weather_observations,public.strider_weather_cache,public.strider_weather_budget from public,anon,authenticated;
grant all on public.strider_weather_observations,public.strider_weather_cache,public.strider_weather_budget to service_role;

create function public.strider_rpg_storm_run(p_user uuid,p_run text) returns boolean
language plpgsql stable security definer set search_path='' as $$
declare r public.strider_runs;w record;point jsonb;
begin
 select * into r from public.strider_runs where user_id=p_user and id=p_run;
 if not found or r.started_at is null or jsonb_array_length(r.rota)=0 then return false;end if;
 for w in select * from public.strider_weather_observations where user_id=p_user and run_id=p_run
  and status='complete' and (conditions ? 'Rain' or conditions ? 'Thunderstorm')
  and requested_at between r.started_at-interval '10 minutes' and r.recorded_at+interval '10 minutes' loop
  point:=case when w.phase='start' then r.rota->0 else r.rota->(jsonb_array_length(r.rota)-1) end;
  if jsonb_typeof(point->'lat')='number' and jsonb_typeof(point->'lng')='number' then
   if abs((point->>'lat')::numeric-w.lat)<=0.04 and abs((point->>'lng')::numeric-w.lon)<=0.04 then return true;end if;
  end if;
 end loop;
 return false;
end; $$;

create function public.strider_rpg_evaluate(p_user uuid) returns void
language plpgsql security definer set search_path='' as $$
begin
 perform 1 from public.strider_profiles where user_id=p_user for update;
 if not found then return;end if;
 with runs as (
  select *, (recorded_at at time zone 'UTC')+local_utc_offset_minutes*interval '1 minute' as local_end
  from public.strider_runs where user_id=p_user
 ), days as (
  select distinct local_end::date as day from runs where local_utc_offset_minutes is not null
 ), streak as (
  select day, day-(row_number() over(order by day))::integer as island from days
 ), earned as (
  select 'rpg_sunrise' as code where exists(select 1 from runs where local_end::time>=time '05:00' and local_end::time<time '07:00')
  union all select 'rpg_night' where exists(select 1 from runs where local_end::time>=time '22:00')
  union all select 'rpg_storm' where exists(select 1 from runs where public.strider_rpg_storm_run(p_user,id))
  union all select 'rpg_weekend' where exists(select 1 from runs where extract(isodow from local_end) in(6,7)
   group by date_trunc('week',local_end) having sum(distancia_km)>=10)
  union all select 'rpg_streak' where exists(select 1 from streak group by island having count(*)>=7)
  union all select 'rpg_wind' where exists(select 1 from runs where distancia_km>=3 and segundos_totais/distancia_km<=270)
 ) insert into public.strider_achievement_unlocks(user_id,code) select p_user,code from earned on conflict do nothing;
end; $$;
revoke all on function public.strider_rpg_evaluate(uuid),public.strider_rpg_storm_run(uuid,text) from public,anon,authenticated;

create function public.strider_rpg_trophies() returns jsonb language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 perform public.strider_rpg_evaluate(auth.uid());
 return jsonb_build_object('items',(select jsonb_agg(jsonb_build_object('id',c.code,'title',c.title,'description',c.description,
  'rarity',c.rarity,'category',c.category,'unlocked',u.code is not null,'unlocked_at',u.unlocked_at) order by c.code)
 from public.strider_achievement_catalog c left join public.strider_achievement_unlocks u on u.user_id=auth.uid() and u.code=c.code
 where c.category='RPG de corrida'));
end; $$;
revoke all on function public.strider_rpg_trophies() from public,anon;
grant execute on function public.strider_rpg_trophies() to authenticated;

create function public.strider_submit_run_v3(p_expected_user uuid,p_id text,p_recorded_at timestamptz,p_distancia_km numeric,
 p_segundos_totais integer,p_rota jsonb,p_use_boost boolean default false,p_offset_minutes integer default null,p_started_at timestamptz default null)
returns public.strider_profiles language plpgsql security definer set search_path='' as $$
declare result public.strider_profiles;existing public.strider_runs;
begin
 if p_offset_minutes is not null and p_offset_minutes not between -840 and 840 then raise exception 'Invalid timezone' using errcode='22023';end if;
 if p_started_at is not null and (p_started_at>p_recorded_at or p_started_at<p_recorded_at-interval '8 days') then raise exception 'Invalid start time' using errcode='22023';end if;
 result:=public.strider_submit_run_v2(p_expected_user,p_id,p_recorded_at,p_distancia_km,p_segundos_totais,p_rota,p_use_boost);
 select * into existing from public.strider_runs where user_id=auth.uid() and id=p_id;
 if existing.local_utc_offset_minutes is not null and (existing.local_utc_offset_minutes is distinct from p_offset_minutes
  or existing.started_at is distinct from coalesce(p_started_at,p_recorded_at-p_segundos_totais*interval '1 second')) then
  raise exception 'Run metadata already recorded' using errcode='22023';end if;
 if existing.local_utc_offset_minutes is null and p_offset_minutes is not null then
  update public.strider_runs set local_utc_offset_minutes=p_offset_minutes,
   started_at=coalesce(p_started_at,p_recorded_at-p_segundos_totais*interval '1 second') where user_id=auth.uid() and id=p_id;
 end if;
 perform public.strider_rpg_evaluate(auth.uid());
 return result;
end; $$;
revoke all on function public.strider_submit_run_v3(uuid,text,timestamptz,numeric,integer,jsonb,boolean,integer,timestamptz) from public,anon;
grant execute on function public.strider_submit_run_v3(uuid,text,timestamptz,numeric,integer,jsonb,boolean,integer,timestamptz) to authenticated;

create function public.strider_weather_claim(p_user uuid,p_run text,p_phase text,p_lat numeric,p_lon numeric) returns jsonb
language plpgsql security definer set search_path='' as $$
declare w public.strider_weather_observations;cache public.strider_weather_cache;key text;period_at timestamptz;kind_name text;limit_count integer;counter integer;
begin
 if not exists(select 1 from public.strider_profiles where user_id=p_user) then raise exception 'Profile required';end if;
 if p_run is null or p_run !~ '^[0-9a-f-]{36}$' or p_phase is null or p_phase not in('start','end')
 or p_lat is null or p_lon is null or not(p_lat between -90 and 90) or not(p_lon between -180 and 180) then raise exception 'Invalid observation';end if;
 perform 1 from public.strider_profiles where user_id=p_user for update;
 select * into w from public.strider_weather_observations where user_id=p_user and run_id=p_run and phase=p_phase;
 if found then return jsonb_build_object('state',case when w.status='complete' then 'done' else 'pending' end);end if;
 if (select count(*) from public.strider_weather_observations where user_id=p_user and requested_at>now()-interval '1 hour')>=20
 or (select count(*) from public.strider_weather_observations where user_id=p_user and requested_at>now()-interval '1 day')>=100 then
  return jsonb_build_object('state','limited');end if;
 insert into public.strider_weather_observations(user_id,run_id,phase,lat,lon) values(p_user,p_run,p_phase,round(p_lat*50)/50,round(p_lon*50)/50);
 key:=(round(p_lat*50)/50)::text||':'||(round(p_lon*50)/50)::text;
 select * into cache from public.strider_weather_cache where grid=key and fetched_at>now()-interval '10 minutes';
 if found then return jsonb_build_object('state','cached','conditions',cache.conditions,'observed_at',cache.observed_at);end if;
 foreach kind_name in array array['minute','day'] loop
  period_at:=date_trunc(kind_name,now() at time zone 'UTC') at time zone 'UTC';
  limit_count:=case when kind_name='minute' then 30 else 900 end;
  insert into public.strider_weather_budget(kind,period,requests) values(kind_name,period_at,1)
  on conflict(kind) do update set period=excluded.period,requests=case when strider_weather_budget.period=excluded.period then strider_weather_budget.requests+1 else 1 end
  returning requests into counter;
  if counter>limit_count then return jsonb_build_object('state','limited');end if;
 end loop;
 return jsonb_build_object('state','fetch');
end; $$;

create function public.strider_weather_commit(p_user uuid,p_run text,p_phase text,p_conditions jsonb,p_observed_at timestamptz) returns void
language plpgsql security definer set search_path='' as $$
declare w public.strider_weather_observations;key text;
begin
 if p_conditions is null or jsonb_typeof(p_conditions)<>'array' or jsonb_array_length(p_conditions)>10
 or p_observed_at is null or p_observed_at<now()-interval '90 minutes' or p_observed_at>now()+interval '5 minutes' then raise exception 'Invalid weather';end if;
 perform 1 from public.strider_profiles where user_id=p_user for update;
 select * into w from public.strider_weather_observations where user_id=p_user and run_id=p_run and phase=p_phase for update;
 if not found or w.status='complete' then return;end if;
 update public.strider_weather_observations set status='complete',conditions=p_conditions,observed_at=p_observed_at where user_id=p_user and run_id=p_run and phase=p_phase;
 key:=w.lat::text||':'||w.lon::text;
 insert into public.strider_weather_cache(grid,conditions,observed_at) values(key,p_conditions,p_observed_at)
 on conflict(grid) do update set conditions=excluded.conditions,observed_at=excluded.observed_at,
 fetched_at=case when strider_weather_cache.observed_at=excluded.observed_at then strider_weather_cache.fetched_at else now() end;
 perform public.strider_rpg_evaluate(p_user);
end; $$;
revoke all on function public.strider_weather_claim(uuid,text,text,numeric,numeric),public.strider_weather_commit(uuid,text,text,jsonb,timestamptz) from public,anon,authenticated;
grant execute on function public.strider_weather_claim(uuid,text,text,numeric,numeric),public.strider_weather_commit(uuid,text,text,jsonb,timestamptz) to service_role;
notify pgrst,'reload schema';
commit;

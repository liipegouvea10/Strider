begin;
set local lock_timeout='15s';
alter table public.strider_duels drop constraint strider_duels_period_check;
alter table public.strider_duels add constraint strider_duels_period_check check(period in('day','weekend','week','month'));
alter table public.strider_duels add column started_at timestamptz;
alter table public.strider_duels add column start_on_accept boolean not null default false;
-- Active and historical duels retain every existing boundary and score.
update public.strider_duels set started_at=coalesce(accepted_at,starts_at) where status in('active','finished','draw');
update public.strider_duels set start_on_accept=true where status='open';
alter table public.strider_duels alter column start_on_accept set default true;
create function public.strider_duel_end(p_start timestamptz,p_period text) returns timestamptz language plpgsql immutable set search_path='' as $$
declare local_day timestamp;d int;result timestamptz;begin
 if p_start is null then raise exception 'Invalid start';end if;
 if p_period='day' then return p_start+interval '24 hours';
 elsif p_period='week' then return p_start+interval '168 hours';
 elsif p_period='month' then return p_start+interval '720 hours';
 elsif p_period='weekend' then
  local_day:=date_trunc('day',p_start at time zone 'America/Sao_Paulo');d:=extract(isodow from local_day);
  result:=((local_day+(8-d)*interval '1 day') at time zone 'America/Sao_Paulo')-interval '1 microsecond';
  if result<=p_start then result:=result+interval '7 days';end if;
  return result;
 else raise exception 'Invalid period';end if;
end $$;
revoke all on function public.strider_duel_end(timestamptz,text) from public,anon,authenticated;
-- Expiry before acceptance is an invitation deadline; actual activity starts only on acceptance.
create function public.strider_duel_start_clock() returns trigger language plpgsql security definer set search_path='' as $$
declare instant timestamptz;begin
 if old.status='open' and new.status='active' and old.start_on_accept then
  instant:=clock_timestamp();new.started_at:=instant;new.accepted_at:=instant;new.starts_at:=instant;
  new.ends_at:=public.strider_duel_end(instant,new.period);
 end if;return new;
end $$;
revoke all on function public.strider_duel_start_clock() from public,anon,authenticated;
create trigger strider_00_duel_start_clock before update of status on public.strider_duels for each row execute function public.strider_duel_start_clock();
-- Keep all creation authorization/idempotence and billing limits; replace only new invitation windows.
do $$declare s text;patched text;start_pos int;end_pos int;begin
 foreach s in array array[
 pg_get_functiondef('public.strider_create_duel(text,integer,uuid,uuid)'::regprocedure),
 pg_get_functiondef('public.strider_create_direct_duel(uuid,text,uuid)'::regprocedure)] loop
  start_pos:=position(' v_day:=' in s);end_pos:=position(' insert into public.strider_duels(' in s);
  if start_pos=0 or end_pos<=start_pos then raise exception 'Unexpected duel creation structure';end if;
  patched:=substr(s,1,start_pos-1)||' if p_period not in(''day'',''weekend'',''week'',''month'') or p_period is null then raise exception ''Invalid period'';end if;
 v_start:=now();v_end:=public.strider_duel_end(v_start,p_period);
 '||substr(s,end_pos);
  execute patched;
 end loop;
end $$;
-- A visibility-checked settlement entry point; the phone never declares a winner itself.
create function public.strider_finalize_duel(p_id uuid) returns void language plpgsql security definer set search_path='' as $$
declare d public.strider_duels;a numeric;b numeric;begin
 if not public.strider_can_view_duel(p_id) then raise exception 'Duel unavailable';end if;
 select * into d from public.strider_duels where id=p_id for update;
 if d.ends_at>now() or d.status not in('open','active') then return;end if;
 perform 1 from public.strider_profiles where user_id in(d.creator_id,d.opponent_id) order by user_id for update;
 if d.status='open' then update public.strider_duels set status='cancelled' where id=p_id;
 else
  a:=public.strider_duel_distance(p_id,0);b:=public.strider_duel_distance(p_id,1);
  update public.strider_duels set status=case when a=b then 'draw' else 'finished' end,winner_side=case when a=b then null when a>b then 0 else 1 end,creator_km=a,opponent_km=b where id=p_id;
 end if;
end $$;
revoke all on function public.strider_finalize_duel(uuid) from public,anon;
grant execute on function public.strider_finalize_duel(uuid) to authenticated;
notify pgrst,'reload schema';
commit;

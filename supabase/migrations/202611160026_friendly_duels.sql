begin;
set local lock_timeout='15s';
-- Serializa a conversão com criação, aceite e apuração. Não altera cristais,
-- resultados encerrados, quilometragem nem conquistas de vitórias.
lock table public.strider_profiles,public.strider_duels,public.strider_arena_ledger in share row exclusive mode;
-- Preserva o extrato histórico. Devolve somente o escrow ainda não devolvido.
do $$ declare r record; begin
 for r in select l.user_id,l.duel_id,greatest(0,-sum(l.amount))::bigint as amount
 from public.strider_arena_ledger l join public.strider_duels d on d.id=l.duel_id
 where d.status in('open','active') and d.stake>0
 group by l.user_id,l.duel_id having sum(l.amount)<0 order by l.user_id,l.duel_id loop
  update public.strider_profiles set moedas=moedas+r.amount where user_id=r.user_id;
  insert into public.strider_arena_ledger(user_id,duel_id,kind,amount) values(r.user_id,r.duel_id,'refund',r.amount);
 end loop;
end;$$;
update public.strider_duels set stake=0 where status in('open','active') and stake<>0;
-- O contador de apostas é arquivado sem apagar o histórico dos usuários.
drop trigger if exists strider_matched_wager on public.strider_duels;
create or replace function public.strider_friendly_duel_guard() returns trigger
language plpgsql set search_path='' as $$ begin
 if new.stake is distinct from 0 then raise exception 'Only friendly duels are allowed' using errcode='22023';end if;
 return new;
end;$$;
revoke all on function public.strider_friendly_duel_guard() from public,anon,authenticated;
drop trigger if exists strider_friendly_duel_guard on public.strider_duels;
create trigger strider_friendly_duel_guard before insert or update of stake on public.strider_duels
for each row execute function public.strider_friendly_duel_guard();
create or replace function public.strider_create_duel(p_period text,p_stake integer,p_clan uuid default null,p_id uuid default gen_random_uuid()) returns uuid
language plpgsql security definer set search_path='' as $$
declare v_start timestamptz; v_end timestamptz; v_day timestamp; v_dow integer; v_existing public.strider_duels;
begin
 if auth.uid() is null or not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if p_stake is distinct from 0 then raise exception 'Only friendly duels are allowed' using errcode='22023';end if;
 perform public.strider_ensure_profile();
 if p_clan is not null and not public.strider_clan_manager(p_clan) then raise exception 'Manager required'; end if;
 perform 1 from public.strider_profiles where user_id=auth.uid() for update;
 select * into v_existing from public.strider_duels where id=p_id;
 if found then
  if v_existing.creator_id<>auth.uid() or v_existing.stake<>p_stake or v_existing.period<>p_period or v_existing.creator_clan is distinct from p_clan then raise exception 'Conflicting duel'; end if;
  return p_id;
 end if;
 v_day:=date_trunc('day',now() at time zone 'America/Sao_Paulo'); v_dow:=extract(isodow from v_day);
 if p_period='day' then v_start:=now(); v_end:=(v_day+interval '1 day') at time zone 'America/Sao_Paulo';
 elsif p_period='weekend' then
  v_start:=case when v_dow>=6 then now() else (v_day+(6-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo' end;
  v_end:=(v_day+(8-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo';
 elsif p_period='week' then
  if v_dow<=5 then v_start:=now(); v_end:=(v_day+(6-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo';
  else v_start:=(v_day+(8-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo'; v_end:=(v_day+(13-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo'; end if;
 else raise exception 'Invalid period'; end if;
 insert into public.strider_duels(id,creator_id,creator_clan,stake,period,starts_at,ends_at) values(p_id,auth.uid(),p_clan,p_stake,p_period,v_start,v_end);
 return p_id;
end; $$;
create or replace function public.strider_accept_duel(p_duel uuid,p_clan uuid default null) returns void
language plpgsql security definer set search_path='' as $$
declare d public.strider_duels; 
begin
 if auth.uid() is null or not public.strider_account_active() then raise exception 'Authentication required'; end if;
 perform public.strider_ensure_profile();
 select * into d from public.strider_duels where id=p_duel for update;
 if not found then raise exception 'Duel missing'; end if;
 if d.stake<>0 then raise exception 'Only friendly duels are allowed';end if;
 if d.status='active' and d.opponent_id=auth.uid() and d.opponent_clan is not distinct from p_clan then return; end if;
 if d.status<>'open' or d.ends_at<=now() then raise exception 'Duel already taken or closed'; end if;
 if d.creator_id=auth.uid() then raise exception 'Cannot accept your own duel'; end if;
 if (d.creator_clan is null)<>(p_clan is null) then raise exception 'Clan mode mismatch'; end if;
 if p_clan is not null then
  perform 1 from public.strider_clans where id in (d.creator_clan,p_clan) order by id for update;
  if p_clan=d.creator_clan or not public.strider_clan_manager(p_clan) then raise exception 'Invalid clan'; end if;
  if exists(select 1 from public.strider_clan_members a join public.strider_clan_members b using(user_id) where a.clan_id=d.creator_clan and b.clan_id=p_clan) then raise exception 'Clans share members'; end if;
 end if;
 if p_clan is null then
  insert into public.strider_duel_roster values(p_duel,d.creator_id,0),(p_duel,auth.uid(),1);
 else
  insert into public.strider_duel_roster select p_duel,user_id,0 from public.strider_clan_members where clan_id=d.creator_clan;
  insert into public.strider_duel_roster select p_duel,user_id,1 from public.strider_clan_members where clan_id=p_clan;
 end if;
 update public.strider_duels set opponent_id=auth.uid(),opponent_clan=p_clan,status='active',accepted_at=now(),starts_at=greatest(starts_at,now()) where id=p_duel;
end; $$;
create or replace function public.strider_cancel_duel(p_duel uuid) returns void language plpgsql security definer set search_path='' as $$
declare d public.strider_duels;
begin
 select * into d from public.strider_duels where id=p_duel for update;
 if found and d.creator_id=auth.uid() and d.status='cancelled' then return; end if;
 if not found or d.creator_id is distinct from auth.uid() or d.status<>'open' then raise exception 'Cannot cancel duel'; end if;
 update public.strider_duels set status='cancelled' where id=p_duel;
end; $$;
create or replace function public.strider_settle_duels() returns integer language plpgsql security definer set search_path='' as $$
declare d public.strider_duels; a numeric; b numeric; v_count integer:=0;
begin
 for d in select * from public.strider_duels where status in ('open','active') and ends_at<=now() for update skip locked loop
  perform 1 from public.strider_profiles where user_id in (d.creator_id,d.opponent_id) order by user_id for update;
  if d.status='open' then
   update public.strider_duels set status='cancelled' where id=d.id;
  else
   a:=public.strider_duel_distance(d.id,0); b:=public.strider_duel_distance(d.id,1);
   update public.strider_duels set status=case when a=b then 'draw' else 'finished' end,winner_side=case when a=b then null when a>b then 0 else 1 end,creator_km=a,opponent_km=b where id=d.id;
  end if;
  v_count:=v_count+1;
 end loop;
 return v_count;
end; $$;

notify pgrst,'reload schema';
commit;

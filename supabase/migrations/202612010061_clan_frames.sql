begin;

alter table public.strider_clans add column equipped_clan_frame text
 check (equipped_clan_frame in ('clan_uniao','clan_pulso','clan_forja','clan_aurora','clan_legado'));

create table public.strider_clan_frame_progress (
 clan_id uuid primary key references public.strider_clans(id) on delete cascade,
 km numeric not null check (km >= 0)
);
alter table public.strider_clan_frame_progress enable row level security;
revoke all on public.strider_clan_frame_progress from public,anon,authenticated;

-- Seed existing groups with the periods of membership still documented.
-- Hold writes to runs during the seed so each run is counted once.
lock table public.strider_runs in share row exclusive mode;
insert into public.strider_clan_frame_progress(clan_id,km)
select m.clan_id,sum(r.distancia_km)
from public.strider_clan_members m
join public.strider_runs r on r.user_id=m.user_id and r.recorded_at>=m.joined_at
group by m.clan_id;

create function public.strider_credit_clan_frame_km() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 insert into public.strider_clan_frame_progress as progress(clan_id,km)
 select m.clan_id,new.distancia_km
 from public.strider_clan_members m join public.strider_clans c on c.id=m.clan_id
 where m.user_id=new.user_id and new.recorded_at>=m.joined_at
 order by m.clan_id
 for key share of c
 on conflict(clan_id) do update set km=progress.km+excluded.km;
 return new;
end;
$$;
revoke all on function public.strider_credit_clan_frame_km() from public,anon,authenticated;
create trigger strider_clan_frame_run after insert on public.strider_runs
for each row execute function public.strider_credit_clan_frame_km();

-- Keep distance, rankings and chat on their existing calculations.
do $$
declare original text; patched text;
begin
 original := pg_get_functiondef('public.strider_clan_stats(uuid)'::regprocedure);
 patched := replace(original, 'return result;',
  'return result||jsonb_build_object(''frame_km'',coalesce(
    (select progress.km from public.strider_clan_frame_progress progress where progress.clan_id=p_clan),0));');
 if patched=original then raise exception 'Unexpected clan statistics structure'; end if;
 execute patched;
end;
$$;

create function public.strider_equip_clan_frame(p_clan uuid,p_frame text)
returns void language plpgsql security definer set search_path='' as $$
declare required_km numeric;
begin
 if not public.strider_account_active() then raise exception 'Authentication required'; end if;
 perform 1 from public.strider_clans where id=p_clan for no key update;
 if not found or not public.strider_clan_manager(p_clan) then
  raise exception 'Manager required';
 end if;

 if p_frame is not null then
  required_km := case p_frame
   when 'clan_uniao' then 250
   when 'clan_pulso' then 500
   when 'clan_forja' then 1000
   when 'clan_aurora' then 2500
   when 'clan_legado' then 5000
  end;
  if required_km is null or coalesce((select km from public.strider_clan_frame_progress
    where clan_id=p_clan),0)<required_km then
   raise exception 'Clan frame locked';
  end if;
 end if;

 update public.strider_clans set equipped_clan_frame=p_frame
 where id=p_clan and equipped_clan_frame is distinct from p_frame;
end;
$$;
revoke all on function public.strider_equip_clan_frame(uuid,text) from public,anon;
grant execute on function public.strider_equip_clan_frame(uuid,text) to authenticated;
notify pgrst,'reload schema';
commit;

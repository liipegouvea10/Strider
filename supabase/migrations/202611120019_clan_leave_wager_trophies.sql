begin;
-- Empty clans remain as historical references for existing duels, hidden by hub's owner join.
alter table public.strider_clans alter column owner_id drop not null;
create function public.strider_leave_clan(p_clan uuid) returns void
language plpgsql security definer set search_path='' as $$
declare v_owner uuid; v_next uuid;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 select owner_id into v_owner from public.strider_clans where id=p_clan for update;
 if not found then return; end if;
 if not exists(select 1 from public.strider_clan_members where clan_id=p_clan and user_id=auth.uid()) then return; end if;
 if v_owner=auth.uid() then
  select user_id into v_next from public.strider_clan_members where clan_id=p_clan and user_id<>auth.uid()
   order by (role='manager') desc,joined_at,user_id limit 1;
  update public.strider_clans set owner_id=v_next where id=p_clan;
 end if;
 delete from public.strider_clan_members where clan_id=p_clan and user_id=auth.uid();
end; $$;
revoke all on function public.strider_leave_clan(uuid) from public,anon;
grant execute on function public.strider_leave_clan(uuid) to authenticated;
-- Account-local monotonic counter, not writable by clients.
create table public.strider_wager_totals (
 user_id uuid primary key references public.strider_profiles(user_id) on delete cascade,
 total bigint not null default 0 check(total>=0)
);
alter table public.strider_wager_totals enable row level security;
revoke all on public.strider_wager_totals from public,anon,authenticated;
grant select on public.strider_wager_totals to authenticated;
create policy wager_self on public.strider_wager_totals for select to authenticated using(user_id=auth.uid());
-- Only matched duels count: cancelling an open invitation cannot farm achievements.
create function public.strider_count_matched_wager() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if old.opponent_id is null and new.opponent_id is not null and new.stake>0 then
  insert into public.strider_wager_totals(user_id,total) values(new.creator_id,new.stake),(new.opponent_id,new.stake)
  on conflict(user_id) do update set total=public.strider_wager_totals.total+excluded.total;
 end if;
 return new;
end; $$;
revoke all on function public.strider_count_matched_wager() from public,anon,authenticated;
create trigger strider_matched_wager after update of opponent_id on public.strider_duels
 for each row execute function public.strider_count_matched_wager();
insert into public.strider_wager_totals(user_id,total)
select u,sum(stake) from public.strider_duels cross join lateral (values(creator_id),(opponent_id)) x(u)
where opponent_id is not null and stake>0 group by u;
create function public.strider_wager_progress() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('total',coalesce((select total from public.strider_wager_totals where user_id=auth.uid()),0));
$$;
revoke all on function public.strider_wager_progress() from public,anon;
grant execute on function public.strider_wager_progress() to authenticated;
do $patch$ declare definition text; begin
 select pg_get_functiondef('public.strider_secure_action(uuid,text,jsonb)'::regprocedure) into definition;
 if position('when ''strider_leave_clan''' in definition)=0 then
  definition:=replace(definition, 'case p_action', 'case p_action
 when ''strider_leave_clan'' then perform public.strider_leave_clan((p_params->>''p_clan'')::uuid);');
  execute definition;
 end if;
end; $patch$;
notify pgrst,'reload schema';
commit;

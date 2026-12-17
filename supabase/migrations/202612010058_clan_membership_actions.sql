begin;

create or replace function public.strider_manage_member(p_clan uuid,p_user uuid,p_action text) returns void
language plpgsql security definer set search_path='' as $$
declare
 v_actor uuid:=auth.uid();
 v_owner uuid;
 v_role text;
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 select owner_id into v_owner from public.strider_clans where id=p_clan for update;
 if v_owner is null or not (
  v_actor=v_owner or (p_action is not distinct from 'remove' and public.strider_clan_manager(p_clan))
 ) then raise exception 'Manager required';end if;
 if p_user=v_owner or p_user=v_actor then raise exception 'Owner required';end if;

 select role into v_role from public.strider_clan_members where clan_id=p_clan and user_id=p_user;
 if p_action='remove' then
  if v_actor<>v_owner and v_role='manager' then raise exception 'Owner required';end if;
  delete from public.strider_clan_members where clan_id=p_clan and user_id=p_user;
 elsif p_action='promote' then
  if (select count(*) from public.strider_clan_members
   where clan_id=p_clan and role='manager' and user_id not in(p_user,v_owner))>=3
  then raise exception 'Maximum three managers';end if;
  update public.strider_clan_members set role='manager' where clan_id=p_clan and user_id=p_user;
 elsif p_action='demote' then
  update public.strider_clan_members set role='member' where clan_id=p_clan and user_id=p_user;
 else
  raise exception 'Invalid action';
 end if;
end $$;

-- The one-argument RPC keeps its automatic succession for older builds.
-- This overload validates the chosen successor and changes membership atomically.
create function public.strider_leave_clan(p_clan uuid,p_successor uuid,p_expected_user uuid) returns void
language plpgsql security definer set search_path='' as $$
declare
 v_actor uuid:=auth.uid();
 v_owner uuid;
begin
 if not public.strider_account_active() or v_actor is distinct from p_expected_user
 then raise exception 'Authentication required';end if;
 select owner_id into v_owner from public.strider_clans where id=p_clan for update;
 if not found or not exists(select from public.strider_clan_members
  where clan_id=p_clan and user_id=v_actor)
 then return;end if;

 if v_actor=v_owner then
  if p_successor is null then
   if exists(select from public.strider_clan_members where clan_id=p_clan and user_id<>v_actor)
   then raise exception 'Clan successor required';end if;
  elsif p_successor=v_actor or not exists(select from public.strider_clan_members
   where clan_id=p_clan and user_id=p_successor)
  then raise exception 'Invalid clan successor';
  else
   update public.strider_clan_members set role='member' where clan_id=p_clan and user_id=p_successor;
  end if;
  update public.strider_clans set owner_id=p_successor where id=p_clan;
 elsif p_successor is not null then
  raise exception 'Clan leadership changed';
 end if;
 delete from public.strider_clan_members where clan_id=p_clan and user_id=v_actor;
end $$;
revoke all on function public.strider_leave_clan(uuid,uuid,uuid) from public,anon;
grant execute on function public.strider_leave_clan(uuid,uuid,uuid) to authenticated;
notify pgrst,'reload schema';
commit;

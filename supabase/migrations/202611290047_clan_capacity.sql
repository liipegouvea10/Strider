begin;
set local lock_timeout='15s';
-- Serialize membership changes on the clan row. The primary-key retry remains idempotent.
create function public.strider_clan_capacity_guard() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if TG_OP='UPDATE' then
  perform 1 from public.strider_clans where id in(old.clan_id,new.clan_id) order by id for update;
 elsif TG_OP='DELETE' then
  perform 1 from public.strider_clans where id=old.clan_id for update;
  return old;
 else
  perform 1 from public.strider_clans where id=new.clan_id for update;
 end if;
 if TG_OP='UPDATE' and old.clan_id=new.clan_id then return new;end if;
 if exists(select from public.strider_clan_members where clan_id=new.clan_id and user_id=new.user_id) then return new;end if;
 if (select count(*) from public.strider_clan_members where clan_id=new.clan_id)>=20 then
  raise exception 'Clan full' using errcode='P0001',detail='Maximum 20 members including the leader.';
 end if;
 return new;
end $$;
revoke all on function public.strider_clan_capacity_guard() from public,anon,authenticated;
create trigger strider_clan_capacity_guard before insert or delete or update of clan_id,user_id on public.strider_clan_members
for each row execute function public.strider_clan_capacity_guard();
create function public.strider_clan_capacity(p_clan uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare result jsonb;begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 select jsonb_build_object('members',(select count(*) from public.strider_clan_members where clan_id=c.id),
 'capacity',20,'joined',exists(select from public.strider_clan_members where clan_id=c.id and user_id=auth.uid()),
 'can_manage',public.strider_clan_manager(c.id),'owner_id',c.owner_id)
 into result from public.strider_clans c where c.id=p_clan;
 if result is null then raise exception 'Clan missing';end if;
 return result || jsonb_build_object('full',(result->>'members')::int>=20);
end $$;
revoke all on function public.strider_clan_capacity(uuid) from public,anon;
grant execute on function public.strider_clan_capacity(uuid) to authenticated;
-- All invitations, including older clients, must check the same serialized capacity.
do $$declare original text;patched text;begin
 original:=pg_get_functiondef('public.strider_invite_connection(uuid,text,uuid)'::regprocedure);
 patched:=replace(original,'insert into public.strider_social_invites(',
 'if p_kind=''clan'' then
   perform 1 from public.strider_clans where id=p_target for update;
   if (select count(*) from public.strider_clan_members where clan_id=p_target)>=20 then raise exception ''Clan full'' using errcode=''P0001'';end if;
  end if;
 insert into public.strider_social_invites(');
 if patched=original then raise exception 'Unexpected invitation function structure';end if;execute patched;
end $$;
notify pgrst,'reload schema';
commit;

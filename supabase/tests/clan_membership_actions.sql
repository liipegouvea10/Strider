begin;
do $$
declare
 a uuid:=gen_random_uuid();
 b uuid:=gen_random_uuid();
 c uuid:=gen_random_uuid();
 d uuid:=gen_random_uuid();
 e uuid:=gen_random_uuid();
 g uuid:=gen_random_uuid();
begin
 insert into auth.users(id) values(a),(b),(c),(d),(e);
 insert into public.strider_profiles(user_id) values(a),(b),(c),(d),(e);
 insert into public.strider_clans(id,owner_id,name) values(g,a,'Teste do clã');
 insert into public.strider_clan_members(clan_id,user_id,role)
 values(g,a,'member'),(g,b,'manager'),(g,c,'manager'),(g,d,'member'),(g,e,'member');
 insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota)
 values(a,'leader-run',now(),5,1200,'[]'),(d,'removed-run',now(),8,2400,'[]'),(e,'left-run',now(),3,900,'[]');

 perform set_config('request.jwt.claim.sub',d::text,true);
 begin
  perform public.strider_manage_member(g,e,'remove');
  raise exception 'Member removed someone without permission';
 exception when raise_exception then
  if sqlerrm<>'Manager required' then raise;end if;
 end;

 perform set_config('request.jwt.claim.sub',b::text,true);
 begin
  perform public.strider_manage_member(g,c,'remove');
  raise exception 'Co-manager removed a peer';
 exception when raise_exception then
  if sqlerrm<>'Owner required' then raise;end if;
 end;
 begin
  perform public.strider_manage_member(g,a,'remove');
  raise exception 'Co-manager removed the leader';
 exception when raise_exception then
  if sqlerrm<>'Owner required' then raise;end if;
 end;
 perform public.strider_manage_member(g,d,'remove');
 perform public.strider_manage_member(g,d,'remove');
 if exists(select from public.strider_clan_members where clan_id=g and user_id=d)
 then raise exception 'Removal did not update membership';end if;

 perform set_config('request.jwt.claim.sub',e::text,true);
 perform public.strider_leave_clan(g,null,e);
 if exists(select from public.strider_clan_members where clan_id=g and user_id=e)
 then raise exception 'Member could not leave';end if;

 perform set_config('request.jwt.claim.sub',a::text,true);
 begin
  perform public.strider_leave_clan(g,null,a);
  raise exception 'Leader left without choosing a successor';
 exception when raise_exception then
  if sqlerrm<>'Clan successor required' then raise;end if;
 end;
 begin
  perform public.strider_leave_clan(g,d,a);
  raise exception 'Former member became leader';
 exception when raise_exception then
  if sqlerrm<>'Invalid clan successor' then raise;end if;
 end;
 begin
  perform public.strider_leave_clan(g,b,e);
  raise exception 'RPC accepted a different actor';
 exception when raise_exception then
  if sqlerrm<>'Authentication required' then raise;end if;
 end;
 perform public.strider_leave_clan(g,b,a);
 perform public.strider_leave_clan(g,b,a);
 if (select owner_id from public.strider_clans where id=g) is distinct from b
 or exists(select from public.strider_clan_members where clan_id=g and user_id=a)
 then raise exception 'Transfer and exit were not applied together';end if;

 perform set_config('request.jwt.claim.sub',b::text,true);
 perform public.strider_manage_member(g,c,'remove');
 perform public.strider_leave_clan(g,null,b);
 if exists(select from public.strider_clan_members where clan_id=g)
 or (select owner_id from public.strider_clans where id=g) is not null
 then raise exception 'Last member could not leave';end if;
 if (select count(*) from public.strider_runs where user_id in(a,d,e))<>3
 then raise exception 'Membership action removed personal runs';end if;
 if has_function_privilege('anon','public.strider_leave_clan(uuid,uuid,uuid)','EXECUTE')
 then raise exception 'Anonymous leave permission';end if;
end $$;
rollback;

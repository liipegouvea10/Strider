begin;
alter table public.strider_profiles add column prestige integer not null default 0 check(prestige between 0 and 5);
alter table public.strider_profiles add column prestige_base_km numeric not null default 0 check(prestige_base_km>=0 and prestige_base_km<=km_total);
create table public.strider_prestige_receipts (
 user_id uuid not null references public.strider_profiles(user_id) on delete cascade,
 request_id uuid not null,expected integer not null,result jsonb not null,created_at timestamptz not null default now(),primary key(user_id,request_id)
);
alter table public.strider_prestige_receipts enable row level security;
revoke all on public.strider_prestige_receipts from public,anon,authenticated;
create function public.strider_activate_prestige(p_request uuid,p_expected integer) returns jsonb
language plpgsql security definer set search_path='' as $$
declare p public.strider_profiles;receipt public.strider_prestige_receipts;result jsonb;
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 if p_request is null or p_expected is null or p_expected not between 0 and 4 then raise exception 'Invalid prestige request' using errcode='22023';end if;
 select * into p from public.strider_profiles where user_id=auth.uid() for update;
 if not found then raise exception 'Profile missing';end if;
 select * into receipt from public.strider_prestige_receipts where user_id=auth.uid() and request_id=p_request;
 if found then
  if receipt.expected<>p_expected then raise exception 'Request already used' using errcode='22023';end if;
  return receipt.result;
 end if;
 if p.prestige<>p_expected then raise exception 'Prestige changed; refresh profile';end if;
 if p.prestige>=5 or p.km_total-p.prestige_base_km<1000 then raise exception 'Prestige distance not reached';end if;
 update public.strider_profiles set prestige=prestige+1,prestige_base_km=km_total,
  molduras_compradas=case when prestige=4 and not('Imortal'=any(molduras_compradas)) then array_append(molduras_compradas,'Imortal') else molduras_compradas end
 where user_id=auth.uid() returning * into p;
 result:=jsonb_build_object('prestige',p.prestige,'km_total',p.km_total,'prestige_base_km',p.prestige_base_km);
 insert into public.strider_prestige_receipts(user_id,request_id,expected,result) values(auth.uid(),p_request,p_expected,result);
 return result;
end; $$;
revoke all on function public.strider_activate_prestige(uuid,integer) from public,anon;
grant execute on function public.strider_activate_prestige(uuid,integer) to authenticated;

create or replace function public.strider_frame_allowed(p_user uuid,p_frame text) returns boolean
language sql stable security definer set search_path='' as $$
 select case when p_frame='Imortal' then exists(select 1 from public.strider_profiles where user_id=p_user and prestige=5)
 when p_frame='PRO1' then public.strider_effective_plan(p_user) in('pro1','pro2','pro3')
 when p_frame='PRO2' then public.strider_effective_plan(p_user) in('pro2','pro3')
 when p_frame='PRO3' then public.strider_effective_plan(p_user)='pro3'
 else exists(select 1 from public.strider_profiles where user_id=p_user and p_frame=any(molduras_compradas))
 or (public.strider_effective_plan(p_user)='pro3' and exists(select 1 from public.strider_frame_catalog where id=p_frame)) end;
$$;
-- Existing weekly usage stays consumed; only the tier ceilings change.
update public.strider_plan_catalog set weekly_boost_limit=1 where id='pro1';
update public.strider_plan_catalog set weekly_boost_limit=3 where id='pro2';
update public.strider_plan_catalog set weekly_boost_limit=5 where id='pro3';

-- Extend existing social responses with the public prestige badge; preserve
-- pagination, privacy filters, metrics, signatures and EXECUTE permissions.
do $$
declare f record;definition text;
begin
 for f in select p.oid,p.proname from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and p.proname in('strider_people','strider_feed','strider_comments','strider_ranking','strider_clan_ranking','strider_hub') loop
  definition:=pg_get_functiondef(f.oid);
  if position('p.moldura_equipada as frame' in definition)>0 then
   definition:=replace(definition,'p.moldura_equipada as frame','p.moldura_equipada as frame,p.prestige');
  elsif position('u.moldura_equipada as frame' in definition)>0 then
   definition:=replace(definition,'u.moldura_equipada as frame','u.moldura_equipada as frame,u.prestige');
  elsif f.proname='strider_clan_ranking' then
   definition:=replace(definition,'p.avatar,','p.avatar,p.prestige,');
  elsif f.proname='strider_hub' then
   definition:=replace(definition,'p.avatar from','p.avatar,p.prestige from');
  end if;
  execute definition;
 end loop;
end; $$;
notify pgrst,'reload schema';
commit;

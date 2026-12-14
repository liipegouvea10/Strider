begin;
-- Keep historical receipts and balances for support. Disable the retired catalog.
update public.strider_rc_settings set coins_enabled=false;
update public.strider_plan_catalog set monthly_crystals=0;
create table public.strider_frame_packs(user_id uuid primary key references public.strider_profiles(user_id) on delete cascade);
alter table public.strider_frame_packs enable row level security;
revoke all on public.strider_frame_packs from public,anon,authenticated;
create or replace function public.strider_frame_allowed(p_user uuid,p_frame text) returns boolean
language sql stable security definer set search_path='' as $$
 select case when p_frame='Padrao' then true
 when p_frame in ('5km','10km','50km','100km','200km','500km','1000km') then
 exists(select from public.strider_profiles where user_id=p_user and km_total>=replace(p_frame,'km','')::int)
 when p_frame in('paid_neon_cyber','paid_fogo','paid_elite','paid_royal_blue','paid_aurora','paid_stealth') then
 exists(select from public.strider_frame_packs where user_id=p_user) or public.strider_effective_plan(p_user)='pro3'
 else false end;
$$;
create function public.strider_my_frame_pack() returns boolean language sql stable security definer set search_path='' as $$
 select public.strider_account_active() and public.strider_frame_allowed(auth.uid(),'paid_fogo');
$$;
revoke all on function public.strider_my_frame_pack() from public,anon;
grant execute on function public.strider_my_frame_pack() to authenticated;
update public.strider_profiles set moldura_equipada='Padrao' where not public.strider_frame_allowed(user_id,moldura_equipada);
create or replace function public.strider_store_credit(p_user uuid,p_store text,p_environment text,p_transaction text,p_product text,p_refund boolean default false)
returns void language plpgsql security definer set search_path='' as $$ begin return; end $$;
create or replace function public.strider_apply_operation(p_expected_user uuid, p_id uuid, p_kind text, p_payload jsonb)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_profile public.strider_profiles;
  v_existing public.strider_operations;
  v_frame text;
  v_name text;
  v_avatar text;
begin
  if v_uid is null or v_uid is distinct from p_expected_user or not public.strider_account_active() then raise exception 'Authentication required'; end if;
  if p_id is null or p_kind is null or p_kind not in ('profile','buy_frame')
     or p_payload is null or jsonb_typeof(p_payload) <> 'object' then
    raise exception 'Invalid operation' using errcode = '22023';
  end if;
  perform public.strider_ensure_profile();
  select * into strict v_profile from public.strider_profiles where user_id=v_uid for update;
  select * into v_existing from public.strider_operations where user_id=v_uid and id=p_id;
  if found then
    if v_existing.kind <> p_kind or v_existing.payload <> p_payload then
      raise exception 'Operation id already used' using errcode = '22023';
    end if;
    return;
  end if;
  v_frame := p_payload->>'frame';
  if p_kind='buy_frame' then raise exception 'Retired catalog' using errcode='22023';else
    v_name := btrim(p_payload->>'name');
    v_avatar := p_payload->>'avatar';
    if v_name is null or length(v_name) not between 1 and 80
       or v_avatar is null or length(v_avatar) not between 1 and 100
       or v_frame is null or not public.strider_frame_allowed(v_uid,v_frame) then
      raise exception 'Invalid profile' using errcode = '22023';
    end if;
    update public.strider_profiles set nome=v_name,avatar=v_avatar,moldura_equipada=v_frame
      where user_id=v_uid;
  end if;
  insert into public.strider_operations(user_id,id,kind,payload) values(v_uid,p_id,p_kind,p_payload);
end; $$;
do $$declare d text; begin
 d:=pg_get_functiondef('public.strider_rc_apply(uuid,uuid,text,bigint,jsonb)'::regprocedure);
 d:=regexp_replace(d,'  frame:=case plan.*?where user_id=p_user and not\(frame=any\(molduras_compradas\)\);','','s');
 if position('molduras_compradas=array_append' in d)>0 then raise exception 'Unexpected subscription function';end if;
 d:=replace(d,' update public.strider_profiles set moldura_equipada=','
 if p_access ? ''frame_pack'' then
  if (p_access->>''frame_pack'')::boolean then insert into public.strider_frame_packs values(p_user) on conflict do nothing;
  else delete from public.strider_frame_packs where user_id=p_user; end if;
 end if;
 update public.strider_profiles set moldura_equipada=');
 execute d;
end $$;
-- Validate and whitelist only numerical telemetry; never publish arbitrary details.
create function public.strider_split_data(d jsonb) returns jsonb language plpgsql immutable set search_path='' as $$
begin
 if not(d?'splits') then return '{}'::jsonb;end if;
 if jsonb_typeof(d->'splits') is distinct from 'array' or jsonb_array_length(d->'splits')>1001
 or jsonb_typeof(d->'pace_series') is distinct from 'array' or jsonb_array_length(d->'pace_series')>300 then raise exception 'Invalid splits' using errcode='22023';end if;
 if exists(select from jsonb_array_elements(d->'splits') v where jsonb_typeof(v->'m') is distinct from 'number' or jsonb_typeof(v->'s') is distinct from 'number'
 or (v->>'m')::numeric not between 0 and 1001 or (v->>'s')::numeric not between 0 and 604801 or coalesce(jsonb_typeof(v->'e'),'null') not in ('number','null'))
 or exists(select from jsonb_array_elements(d->'pace_series') v where jsonb_typeof(v)<>'number') then raise exception 'Invalid split samples' using errcode='22023';end if;
 return jsonb_build_object('splits',coalesce((select jsonb_agg(jsonb_build_object('m',v->'m','s',v->'s','e',v->'e') order by n) from jsonb_array_elements(d->'splits') with ordinality a(v,n)),'[]'),'pace_series',d->'pace_series');
end $$;
do $$declare d text;
begin
 d:=pg_get_functiondef('public.strider_save_activity_details(uuid,text,jsonb)'::regprocedure);
 execute replace(d,'for m in select','d:=d || public.strider_split_data(p_data->''details''); for m in select');
 d:=pg_get_functiondef('public.strider_feed(text,text,jsonb)'::regprocedure);
 execute replace(d,'u.nome as name','a.details->''splits'' as splits,a.details->''pace_series'' as pace_series,u.nome as name');
end $$;
create function public.strider_public_runs(p_user uuid,p_offset int default 0) returns jsonb language sql stable security definer set search_path='' as $$
 with visible as (
 select p.id,p.caption,p.created_at,coalesce(r.distancia_km,a.km) km,coalesce(r.segundos_totais,a.seconds) seconds,
 a.details->'splits' splits,a.details->'pace_series' pace_series,
 case when p.share_route then public.strider_feed_route(coalesce(r.rota,a.route)) else '[]'::jsonb end route
 from public.strider_posts p left join public.strider_runs r on r.user_id=p.user_id and r.id=p.run_id
 left join public.strider_activity_details a on a.user_id=p.user_id and a.run_id=coalesce(p.run_id,p.activity_id)
 where p.user_id=p_user and p.visibility='public' and public.strider_account_active() and public.strider_can_view_post(p.id)
 ), page as(select * from visible order by created_at desc,id desc offset greatest(0,p_offset) limit 20)
 select jsonb_build_object('items',coalesce((select jsonb_agg(to_jsonb(page) order by created_at desc,id desc) from page),'[]'),'count',count(*),'km',coalesce(sum(km),0),'seconds',coalesce(sum(seconds),0)) from visible;
$$;
revoke all on function public.strider_public_runs(uuid,int) from public,anon;
grant execute on function public.strider_public_runs(uuid,int) to authenticated;
-- Activate only after the store product and webhook have been verified.
alter table public.strider_rc_settings add column frame_sales_enabled boolean not null default false;
create function public.strider_frame_sales_enabled() returns boolean language sql stable security definer set search_path='' as $$
 select enabled and frame_sales_enabled from public.strider_rc_settings where id;
$$;
revoke all on function public.strider_frame_sales_enabled() from public,anon;
grant execute on function public.strider_frame_sales_enabled() to authenticated;
-- A promotional expiry may have no store webhook. Clear only stale equipped frames.
select cron.schedule('strider-expired-frames','*/5 * * * *',$job$
 update public.strider_profiles set moldura_equipada='Padrao'
 where left(moldura_equipada,5)='paid_' and not public.strider_frame_allowed(user_id,moldura_equipada);
$job$);
notify pgrst,'reload schema';
commit;

begin;
create or replace function public.strider_apply_operation(p_expected_user uuid, p_id uuid, p_kind text, p_payload jsonb)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_profile public.strider_profiles;
  v_existing public.strider_operations;
  v_price integer;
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
  if p_kind = 'buy_frame' then
    select price into v_price from public.strider_frame_catalog where id=v_frame;
    if p_payload ? 'expected_price' and (p_payload->>'expected_price')::integer is distinct from v_price then raise exception 'Frame price changed; refresh catalog' using errcode='22023';end if;
    if v_price is null then raise exception 'Invalid frame' using errcode = '22023'; end if;
    if not (v_frame = any(v_profile.molduras_compradas)) and public.strider_effective_plan(v_uid)<>'pro3' then
      if v_profile.moedas < v_price then
        raise exception 'Insufficient coins' using errcode = 'P0001';
      end if;
      update public.strider_profiles set moedas=moedas-v_price,
        molduras_compradas=array_append(molduras_compradas,v_frame) where user_id=v_uid;
    end if;
  else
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
end;
$$;


notify pgrst,'reload schema';
commit;

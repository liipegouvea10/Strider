begin;
alter table public.strider_profiles add column if not exists revision bigint not null default 0;
create or replace function public.strider_bump_revision() returns trigger
language plpgsql set search_path = '' as $$
begin new.revision := old.revision + 1; new.updated_at := now(); return new; end;
$$;
create or replace trigger strider_profile_revision before update on public.strider_profiles
for each row execute function public.strider_bump_revision();

create table if not exists public.strider_operations (
  user_id uuid not null references public.strider_profiles(user_id) on delete cascade,
  id uuid not null,
  kind text not null check (kind in ('profile','buy_frame')),
  payload jsonb not null,
  created_at timestamptz not null default now(),
  primary key(user_id,id)
);
alter table public.strider_operations enable row level security;
revoke all on public.strider_operations from anon, authenticated;
-- Recibos internos: acessados apenas pelas funções com auth.uid() validado.

create or replace function public.strider_ensure_profile() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  insert into public.strider_profiles(user_id) values(auth.uid()) on conflict do nothing;
end;
$$;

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
  if v_uid is null or v_uid is distinct from p_expected_user then raise exception 'Authentication required'; end if;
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
    v_price := case v_frame when 'Neon' then 120 when 'Ouro' then 250
      when 'Fogo' then 180 when 'Cyber' then 200 else null end;
    if v_price is null then raise exception 'Invalid frame' using errcode = '22023'; end if;
    if not (v_frame = any(v_profile.molduras_compradas)) then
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
       or v_frame is null or not (v_frame = any(v_profile.molduras_compradas)) then
      raise exception 'Invalid profile' using errcode = '22023';
    end if;
    update public.strider_profiles set nome=v_name,avatar=v_avatar,moldura_equipada=v_frame
      where user_id=v_uid;
  end if;
  insert into public.strider_operations(user_id,id,kind,payload) values(v_uid,p_id,p_kind,p_payload);
end;
$$;

create or replace function public.strider_submit_run(
  p_expected_user uuid, p_id text, p_recorded_at timestamptz, p_distancia_km numeric,
  p_segundos_totais integer, p_rota jsonb
) returns public.strider_profiles
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or auth.uid() is distinct from p_expected_user then
    raise exception 'Authentication required';
  end if;
  return public.strider_record_run(p_id,p_recorded_at,p_distancia_km,p_segundos_totais,p_rota);
end;
$$;
revoke all on function public.strider_submit_run(uuid,text,timestamptz,numeric,integer,jsonb) from public,anon;
grant execute on function public.strider_submit_run(uuid,text,timestamptz,numeric,integer,jsonb) to authenticated;

-- Cada página lê perfil e corridas no MESMO snapshot SQL. O cliente compara
-- revision entre páginas e recomeça a leitura se outro aparelho gravar dados.
create or replace function public.strider_sync_page(
  p_before_date timestamptz default null, p_before_id text default null, p_limit integer default 25
) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'profile', (select to_jsonb(p) from public.strider_profiles p where p.user_id=auth.uid()),
    'runs', coalesce((select jsonb_agg(to_jsonb(r) order by r.recorded_at desc,r.id desc)
      from (select * from public.strider_runs where user_id=auth.uid()
        and (p_before_date is null or (recorded_at,id) < (p_before_date,p_before_id))
        order by recorded_at desc,id desc limit greatest(1,least(coalesce(p_limit,25),50))) r),'[]'::jsonb)
  );
$$;
revoke all on function public.strider_bump_revision() from public,anon,authenticated;
revoke all on function public.strider_ensure_profile() from public,anon;
revoke all on function public.strider_apply_operation(uuid,uuid,text,jsonb) from public,anon;
revoke all on function public.strider_sync_page(timestamptz,text,integer) from public,anon;
grant execute on function public.strider_ensure_profile() to authenticated;
grant execute on function public.strider_apply_operation(uuid,uuid,text,jsonb) to authenticated;
grant execute on function public.strider_sync_page(timestamptz,text,integer) to authenticated;
notify pgrst, 'reload schema';
commit;

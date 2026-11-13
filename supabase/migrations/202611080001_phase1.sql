-- Fase 1: base remota. Aplicar uma vez pelo SQL Editor do Supabase.
-- Ainda não conectada ao cliente: integrar fila offline antes de habilitar sync.
begin;

create table public.strider_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  nome text not null default 'Corredor Strider' check (length(nome) between 1 and 80),
  avatar text not null default '🏃' check (length(avatar) between 1 and 100),
  moldura_equipada text not null default 'Padrao',
  molduras_compradas text[] not null default array['Padrao'],
  moedas bigint not null default 0 check (moedas >= 0),
  nivel integer not null default 1 check (nivel between 1 and 99),
  xp integer not null default 0 check (xp >= 0),
  km_total numeric not null default 0 check (km_total >= 0 and km_total <> 'NaN'::numeric),
  corridas integer not null default 0 check (corridas >= 0),
  updated_at timestamptz not null default now()
);

create table public.strider_runs (
  user_id uuid not null references public.strider_profiles(user_id) on delete cascade,
  id text not null check (length(id) between 1 and 80),
  recorded_at timestamptz not null,
  distancia_km numeric not null check (distancia_km > 0 and distancia_km < 1000),
  segundos_totais integer not null check (segundos_totais between 1 and 604800),
  rota jsonb not null check (jsonb_typeof(rota) = 'array'),
  created_at timestamptz not null default now(),
  primary key (user_id, id)
);
create index strider_runs_user_date on public.strider_runs(user_id, recorded_at desc);

create table public.strider_wallet_ledger (
  user_id uuid not null,
  run_id text not null,
  amount integer not null check (amount = 120),
  created_at timestamptz not null default now(),
  primary key (user_id, run_id),
  foreign key (user_id, run_id) references public.strider_runs(user_id, id) on delete cascade
);

alter table public.strider_profiles enable row level security;
alter table public.strider_runs enable row level security;
alter table public.strider_wallet_ledger enable row level security;
revoke all on public.strider_profiles, public.strider_runs, public.strider_wallet_ledger from anon, authenticated;
grant select on public.strider_profiles, public.strider_runs, public.strider_wallet_ledger to authenticated;
create policy strider_profile_owner on public.strider_profiles for select to authenticated using ((select auth.uid()) = user_id);
create policy strider_runs_owner on public.strider_runs for select to authenticated using ((select auth.uid()) = user_id);
create policy strider_wallet_owner on public.strider_wallet_ledger for select to authenticated using ((select auth.uid()) = user_id);

-- Não aceita saldo, XP ou nível escolhidos pelo cliente.
-- A chave (user_id, id) torna retries idempotentes e a trava serializa recompensas.
create function public.strider_record_run(
  p_id text, p_recorded_at timestamptz, p_distancia_km numeric,
  p_segundos_totais integer, p_rota jsonb
) returns public.strider_profiles
language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_profile public.strider_profiles;
  v_existing public.strider_runs;
  v_xp integer;
  v_level integer;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_id is null or length(p_id) not between 1 and 80
     or p_recorded_at is null or p_recorded_at > now() + interval '5 minutes'
     or p_distancia_km is null or not (p_distancia_km > 0 and p_distancia_km < 1000)
     or p_segundos_totais is null or p_segundos_totais not between 1 and 604800
     or p_rota is null or jsonb_typeof(p_rota) <> 'array'
     or pg_catalog.pg_column_size(p_rota) > 5000000 then
    raise exception 'Invalid run';
  end if;
  insert into public.strider_profiles(user_id) values (v_uid) on conflict do nothing;
  select * into strict v_profile from public.strider_profiles where user_id = v_uid for update;
  select * into v_existing from public.strider_runs where user_id = v_uid and id = p_id;
  if found then
    if v_existing.distancia_km <> p_distancia_km
       or v_existing.segundos_totais <> p_segundos_totais
       or v_existing.recorded_at <> p_recorded_at or v_existing.rota <> p_rota then
      raise exception 'Run id already used with different data';
    end if;
    return v_profile;
  end if;
  insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota)
    values (v_uid,p_id,p_recorded_at,p_distancia_km,p_segundos_totais,p_rota);
  insert into public.strider_wallet_ledger(user_id,run_id,amount) values (v_uid,p_id,120);
  v_xp := v_profile.xp + 180;
  v_level := v_profile.nivel;
  while v_xp >= 500 and v_level < 99 loop
    v_xp := v_xp - 500;
    v_level := v_level + 1;
  end loop;
  update public.strider_profiles set
    moedas = moedas + 120, xp = v_xp, nivel = v_level,
    km_total = km_total + p_distancia_km, corridas = corridas + 1, updated_at = now()
    where user_id = v_uid returning * into v_profile;
  return v_profile;
end;
$$;
revoke all on function public.strider_record_run(text,timestamptz,numeric,integer,jsonb) from public, anon;
grant execute on function public.strider_record_run(text,timestamptz,numeric,integer,jsonb) to authenticated;
commit;

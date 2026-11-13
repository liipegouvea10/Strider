begin;
create table public.strider_physical_profiles (
 user_id uuid primary key references public.strider_profiles(user_id) on delete cascade,
 weight_kg numeric not null check(weight_kg between 20 and 400 and weight_kg<>'NaN'::numeric),
 height_cm numeric not null check(height_cm between 80 and 250 and height_cm<>'NaN'::numeric),
 age_years integer not null check(age_years between 13 and 120),
 gender text not null check(gender in('feminino','masculino','nao_binario','nao_informado')),
 completed_at timestamptz not null default now(),updated_at timestamptz not null default now()
);
alter table public.strider_physical_profiles enable row level security;
revoke all on public.strider_physical_profiles from public,anon,authenticated;
grant select on public.strider_physical_profiles to authenticated;
create policy physical_read_own on public.strider_physical_profiles for select to authenticated using(user_id=auth.uid() and public.strider_account_active());
create function public.strider_get_physical_profile() returns jsonb
language sql stable security definer set search_path='' as $$
 select to_jsonb(p)-'user_id' from public.strider_physical_profiles p where user_id=auth.uid() and public.strider_account_active();
$$;
create function public.strider_save_physical_profile(p_weight numeric,p_height numeric,p_age integer,p_gender text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 if p_weight is null or p_height is null or p_age is null or p_gender is null
 or p_weight not between 20 and 400 or p_height not between 80 and 250 or p_age not between 13 and 120
 or p_weight='NaN'::numeric or p_height='NaN'::numeric or p_gender not in('feminino','masculino','nao_binario','nao_informado') then raise exception 'Invalid physical profile' using errcode='22023';end if;
 perform public.strider_ensure_profile();
 perform 1 from public.strider_profiles where user_id=auth.uid() for update;
 insert into public.strider_physical_profiles(user_id,weight_kg,height_cm,age_years,gender) values(auth.uid(),p_weight,p_height,p_age,p_gender)
 on conflict(user_id) do update set weight_kg=excluded.weight_kg,height_cm=excluded.height_cm,age_years=excluded.age_years,gender=excluded.gender,updated_at=now();
 update public.strider_profiles set updated_at=now() where user_id=auth.uid();
 select public.strider_get_physical_profile() into result;return result;
end; $$;
revoke all on function public.strider_get_physical_profile(),public.strider_save_physical_profile(numeric,numeric,integer,text) from public,anon;
grant execute on function public.strider_get_physical_profile(),public.strider_save_physical_profile(numeric,numeric,integer,text) to authenticated;
-- Extend only the private sync page; social/ranking DTOs do not gain these data.
do $$ declare definition text;begin
 definition:=pg_get_functiondef('public.strider_sync_page(timestamptz,text,integer)'::regprocedure);
 if position('''profile'',' in definition)=0 then raise exception 'Unknown sync definition';end if;
 definition:=replace(definition,'''profile'',','''physical_profile'',public.strider_get_physical_profile(),''profile'',');
 execute definition;
end; $$;
notify pgrst,'reload schema';
commit;

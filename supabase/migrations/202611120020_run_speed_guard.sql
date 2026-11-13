begin;
create function public.strider_validate_run_speed() returns trigger language plpgsql set search_path='' as $$
begin
 if new.segundos_totais<=0 or new.distancia_km*3600/new.segundos_totais>22 then
  raise exception 'Invalid activity: speed incompatible with running' using errcode='22023';
 end if;
 return new;
end;$$;
revoke all on function public.strider_validate_run_speed() from public,anon,authenticated;
create trigger strider_run_speed_guard before insert or update of distancia_km,segundos_totais on public.strider_runs for each row execute function public.strider_validate_run_speed();
commit;

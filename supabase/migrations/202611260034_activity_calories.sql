begin;
-- Métrica descritiva opcional; não participa de moedas, ranking ou validação GPS.
create or replace function public.strider_calorie_data(d jsonb) returns jsonb
language plpgsql immutable set search_path='' as $$
begin
 if not (d ? 'kcal') then return '{}'::jsonb; end if;
 if jsonb_typeof(d->'kcal') is distinct from 'number' then
  raise exception 'Invalid calories' using errcode='22023';
 end if;
 if (d->>'kcal')::numeric not between 0 and 100000 then
  raise exception 'Invalid calories' using errcode='22023';
 end if;
 return jsonb_build_object('kcal',d->'kcal');
end $$;
do $$declare original text; patched text;
begin
 original:=pg_get_functiondef('public.strider_save_activity_details(uuid,text,jsonb)'::regprocedure);
 if position('strider_calorie_data' in original)=0 then
  patched:=replace(original,'for m in select','d:=d || public.strider_calorie_data(p_data->''details''); for m in select');
  if patched=original then raise exception 'Activity details function structure changed'; end if;
  execute patched;
 end if;
 original:=pg_get_functiondef('public.strider_feed(text,text,jsonb)'::regprocedure);
 if position('as kcal' in original)=0 then
  patched:=replace(original,'u.nome as name','a.details->''kcal'' as kcal,u.nome as name');
  if patched=original then raise exception 'Feed function structure changed'; end if;
  execute patched;
 end if;
 original:=pg_get_functiondef('public.strider_public_runs(uuid,integer)'::regprocedure);
 if position('as kcal' in original)=0 then
  patched:=replace(original,'select p.id,p.caption,p.created_at,','select p.id,p.caption,p.created_at,a.details->''kcal'' as kcal,');
  if patched=original then raise exception 'Public runs function structure changed'; end if;
  execute patched;
 end if;
end $$;
revoke all on function public.strider_calorie_data(jsonb) from public,anon;
notify pgrst,'reload schema';
commit;

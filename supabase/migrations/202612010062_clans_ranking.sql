begin;

create function public.strider_clans_ranking(
 p_period text default 'month', p_metric text default 'distance', p_offset integer default 0
)
returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if not public.strider_account_active() then raise exception 'Authentication required'; end if;
 if p_period is null or p_period not in ('day','week','month','all')
  or p_metric is null or p_metric not in ('distance','time','runs')
  or p_offset is null or p_offset<0 then
  raise exception 'Invalid clan ranking';
 end if;

 with totals as (
  select c.id,c.name,c.photo_path,c.frame,c.equipped_clan_frame,c.owner_id,
   coalesce(sum(r.distancia_km),0) km,
   coalesce(sum(r.segundos_totais),0) seconds,
   count(r.id) runs
  from public.strider_clans c
  left join public.strider_clan_members m on m.clan_id=c.id
  left join public.strider_runs r on r.user_id=m.user_id
   and r.recorded_at >= greatest(public.strider_period_start(p_period), m.joined_at)
   and r.recorded_at <= now()
  group by c.id
 ), ranked as (
  select *,row_number() over(order by
   case p_metric when 'distance' then km when 'time' then seconds else runs end desc,
   lower(name),id) position
  from totals
 ), windowed as (
  select * from ranked order by position offset p_offset limit 26
 ), page as (
  select to_jsonb(w)||public.strider_clan_capacity(w.id)
   ||jsonb_build_object('owner_name',p.nome) item,
   w.position
  from windowed w left join public.strider_profiles p on p.user_id=w.owner_id
  where w.position<=p_offset::bigint+25
 )
 select jsonb_build_object(
  'items',coalesce((select jsonb_agg(item order by position) from page),'[]'::jsonb),
  'next_offset',case when (select count(*) from windowed)=26 then p_offset::bigint+25 end
 ) into result;

 return result;
end;
$$;

revoke all on function public.strider_clans_ranking(text,text,integer) from public,anon;
grant execute on function public.strider_clans_ranking(text,text,integer) to authenticated;
notify pgrst,'reload schema';
commit;

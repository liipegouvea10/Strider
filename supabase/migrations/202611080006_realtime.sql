begin;
do $$ declare t text;begin
 foreach t in array array['strider_duels','strider_clans','strider_clan_members','strider_media'] loop
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename=t) then
   execute format('alter publication supabase_realtime add table public.%I',t);
  end if;
 end loop;
end;$$;
create or replace function public.strider_clan_ranking(p_clan uuid,p_period text default 'week') returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(x order by x.km desc,x.name),'[]'::jsonb) from (
 select m.user_id,p.nome as name,p.avatar,case when c.owner_id=m.user_id then 'owner' else m.role end as role,
 coalesce(sum(r.distancia_km),0) as km,count(r.id) as runs,coalesce(sum(r.segundos_totais),0) as seconds,
 case when sum(r.distancia_km)>0 then sum(r.segundos_totais)/sum(r.distancia_km) else null end as pace,
 exists(select 1 from public.strider_media s where s.owner_id=m.user_id and s.kind='story' and s.expires_at>now()) as has_story,
 (select max(s.expires_at) from public.strider_media s where s.owner_id=m.user_id and s.kind='story' and s.expires_at>now()) as story_expires_at
 from public.strider_clan_members m join public.strider_clans c on c.id=m.clan_id join public.strider_profiles p on p.user_id=m.user_id
 left join public.strider_runs r on r.user_id=m.user_id and r.recorded_at>=public.strider_period_start(p_period) and r.recorded_at<=now()
 where m.clan_id=p_clan and auth.uid() is not null group by m.user_id,p.nome,p.avatar,c.owner_id,m.role
 ) x;
$$;
commit;

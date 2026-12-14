begin;
set local lock_timeout='15s';
create index if not exists strider_duel_roster_user_history on public.strider_duel_roster(user_id,duel_id);
create index if not exists strider_duel_finished_history on public.strider_duels(ends_at desc,id desc) where status in('finished','draw');
-- Shared participant display data; never exposes financial or physical profile fields.
create function public.strider_duel_runner(p_user uuid) returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('id',user_id,'name',nome,'avatar',avatar,'frame',moldura_equipada,'prestige',prestige,
 'rank',case when km_total-prestige_base_km>=1000 then 'Lenda / Strider' when km_total-prestige_base_km>=500 then 'Elite' when km_total-prestige_base_km>=200 then 'PRO' when km_total-prestige_base_km>=100 then 'Corredor' else 'Aspirante' end)
 from public.strider_profiles where user_id=p_user;
$$;
revoke all on function public.strider_duel_runner(uuid) from public,anon,authenticated;
-- Extend the existing secured arena query without replacing its invitation/hidden-duel rules.
do $$declare s text; patched text;begin
 s:=pg_get_functiondef('public.strider_duel_list(uuid)'::regprocedure);
 patched:=replace(s,'select d.*,','select d.*,public.strider_duel_runner(d.creator_id) creator_card,public.strider_duel_runner(coalesce(d.opponent_id,d.invited_user)) opponent_card,');
 if s=patched then raise exception 'Unexpected duel list structure';end if;execute patched;
end $$;
create function public.strider_duel_summary(p_id uuid) returns jsonb language sql stable security definer set search_path='' as $$
 select to_jsonb(d) || jsonb_build_object('creator_name',coalesce(c.name,p.nome,'Conta excluída'),'opponent_name',coalesce(c2.name,p2.nome,inv.nome,'Vaga aberta'),
 'creator_card',public.strider_duel_runner(d.creator_id),'opponent_card',public.strider_duel_runner(coalesce(d.opponent_id,d.invited_user)),
 'score_a',case when d.status='active' then public.strider_duel_distance(d.id,0) else d.creator_km end,
 'score_b',case when d.status='active' then public.strider_duel_distance(d.id,1) else d.opponent_km end)
 from public.strider_duels d left join public.strider_profiles p on p.user_id=d.creator_id left join public.strider_profiles p2 on p2.user_id=d.opponent_id
 left join public.strider_profiles inv on inv.user_id=d.invited_user left join public.strider_clans c on c.id=d.creator_clan left join public.strider_clans c2 on c2.id=d.opponent_clan
 where d.id=p_id and public.strider_can_view_duel(d.id) and not public.strider_is_blocked(auth.uid(),d.creator_id) and not public.strider_is_blocked(auth.uid(),coalesce(d.opponent_id,d.invited_user));
$$;
revoke all on function public.strider_duel_summary(uuid) from public,anon,authenticated;
create function public.strider_duel_history(p_user uuid,p_period text default 'all',p_before timestamptz default null,p_before_id uuid default null) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;begin
 if not public.strider_account_active() or public.strider_is_blocked(auth.uid(),p_user) then raise exception 'Profile unavailable';end if;
 if p_period not in('all','day','weekend','week','month') then raise exception 'Invalid period';end if;
 select jsonb_build_object('total',(select count(*) from public.strider_duels d where d.status in('finished','draw') and public.strider_can_view_duel(d.id) and exists(select from public.strider_duel_roster r where r.duel_id=d.id and r.user_id=p_user) and public.strider_duel_summary(d.id) is not null and (p_period='all' or d.period=p_period)),
 'items',coalesce(jsonb_agg(x.summary order by x.ends_at desc,x.id desc),'[]')) into result
 from(select d.id,d.ends_at,public.strider_duel_summary(d.id) || jsonb_build_object('profile_side',(select side from public.strider_duel_roster where duel_id=d.id and user_id=p_user)) summary from public.strider_duels d where d.status in('finished','draw') and public.strider_can_view_duel(d.id)
 and exists(select from public.strider_duel_roster r where r.duel_id=d.id and r.user_id=p_user) and (p_period='all' or d.period=p_period)
 and public.strider_duel_summary(d.id) is not null and (p_before is null or (d.ends_at,d.id)<(p_before,p_before_id)) order by d.ends_at desc,d.id desc limit 50)x;
 return result;end $$;
-- Metrics use precisely the same run window as the existing server score.
create function public.strider_duel_metrics(p_id uuid) returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(x order by x.side),'[]') from (
 select sides.side,coalesce(sum(r.distancia_km),0) km,coalesce(sum(r.segundos_totais),0) seconds,count(r.id) runs,
 case when count(r.id)=count(a.details->'kcal') then coalesce(sum((a.details->>'kcal')::numeric),0) else null end kcal
 from public.strider_duels d cross join (values(0),(1)) sides(side) left join public.strider_duel_roster m on m.duel_id=d.id and m.side=sides.side
 left join public.strider_runs r on r.user_id=m.user_id and r.recorded_at>=d.starts_at and r.recorded_at<d.ends_at and r.created_at<=d.ends_at
 left join public.strider_activity_details a on a.user_id=r.user_id and a.run_id=r.id where d.id=p_id group by sides.side)x;
$$;
revoke all on function public.strider_duel_metrics(uuid) from public,anon,authenticated;
alter table public.strider_duels add column result_stats jsonb;
create function public.strider_duel_capture_result() returns trigger language plpgsql security definer set search_path='' as $$begin
 if new.status in('finished','draw') and old.status not in('finished','draw') then new.result_stats:=public.strider_duel_metrics(new.id);end if;return new;end $$;
revoke all on function public.strider_duel_capture_result() from public,anon,authenticated;
create trigger strider_duel_result_metrics before update of status on public.strider_duels for each row execute function public.strider_duel_capture_result();
create function public.strider_duel_progress(p_id uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare d jsonb; items jsonb; metrics jsonb;begin
 d:=public.strider_duel_summary(p_id);if d is null then raise exception 'Duel unavailable';end if;
 metrics:=coalesce(d->'result_stats','null'::jsonb);if metrics='null'::jsonb then metrics:=public.strider_duel_metrics(p_id);end if;
 select coalesce(jsonb_agg(x order by x.recorded_at desc,x.run_id desc),'[]') into items from (
 select r.id run_id,r.recorded_at,r.distancia_km km,r.segundos_totais seconds,m.side,p.id post_id,
 coalesce(a.details->>'title','Corrida') title,pr.nome name
 from public.strider_duels duel join public.strider_duel_roster m on m.duel_id=duel.id join public.strider_runs r on r.user_id=m.user_id
 join public.strider_profiles pr on pr.user_id=r.user_id left join public.strider_activity_details a on a.user_id=r.user_id and a.run_id=r.id
 left join public.strider_posts p on p.user_id=r.user_id and coalesce(p.run_id,p.activity_id)=r.id and public.strider_can_view_post(p.id)
 where duel.id=p_id and r.recorded_at>=duel.starts_at and r.recorded_at<duel.ends_at and r.created_at<=duel.ends_at
 and not public.strider_is_blocked(auth.uid(),r.user_id) and (r.user_id=auth.uid() or p.id is not null)
 )x;
 return jsonb_build_object('duel',d-'result_stats','metrics',metrics,'runs',items,'server_now',now(),
 'viewer_side',(select side from public.strider_duel_roster where duel_id=p_id and user_id=auth.uid()));end $$;
revoke all on function public.strider_duel_history(uuid,text,timestamptz,uuid),public.strider_duel_progress(uuid) from public,anon;
grant execute on function public.strider_duel_history(uuid,text,timestamptz,uuid),public.strider_duel_progress(uuid) to authenticated;
notify pgrst,'reload schema';
commit;

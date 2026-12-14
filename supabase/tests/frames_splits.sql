begin;
insert into auth.users(id,email) values('aaaaaaaa-aaaa-4111-8111-aaaaaaaaaaaa','frames@example.invalid');
insert into public.strider_profiles(user_id,km_total) values('aaaaaaaa-aaaa-4111-8111-aaaaaaaaaaaa',5);
insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota)
 values('aaaaaaaa-aaaa-4111-8111-aaaaaaaaaaaa','splits',now(),1,300,'[]');
set local role authenticated;
do $$
declare
 u uuid:='aaaaaaaa-aaaa-4111-8111-aaaaaaaaaaaa';
 d jsonb:='{"title":"Treino","activity_type":"run","visibility":"public","muted":false,"media":[],"effort":"Moderado","tag":"Treino leve","splits":[{"m":1000,"s":300,"e":3,"private":"segredo"}],"pace_series":[300]}';
 p jsonb;
begin
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform public.strider_equip_frame('5km');
 if public.strider_my_frame_pack() then raise exception 'Unexpected unlock';end if;
 if has_table_privilege('authenticated','public.strider_frame_packs','INSERT') then raise exception 'Unsafe grant';end if;
 perform public.strider_save_activity_details(u,'splits',jsonb_build_object('details',d));
 p:=public.strider_public_runs(u)->'items'->0;
 if p->'splits' is distinct from '[{"m":1000,"s":300,"e":3}]'::jsonb or p->'pace_series' is distinct from '[300]'::jsonb then raise exception 'Public telemetry mismatch: %',p;end if;
 if (public.strider_feed('community')->'items'->0->'splits') is distinct from p->'splits' then raise exception 'Feed lost telemetry';end if;
end; $$;
reset role;
do $$
declare u uuid:='aaaaaaaa-aaaa-4111-8111-aaaaaaaaaaaa'; tier text; lease uuid; owns boolean;
begin
 foreach tier in array array['pro1','pro2','pro3'] loop
  insert into public.strider_promotional_access(user_id,plan,expires_at,reason) values(u,tier,now()+interval '1 day','test')
   on conflict(user_id) do update set plan=excluded.plan;
  if public.strider_frame_allowed(u,'paid_fogo') is distinct from (tier='pro3') then raise exception 'Wrong tier %',tier;end if;
 end loop;
 delete from public.strider_promotional_access where user_id=u;
 foreach owns in array array[true,false] loop
  lease:=gen_random_uuid();
  perform public.strider_rc_claim(u,lease,'test-frame-'||owns,false);
  perform public.strider_rc_apply(u,lease,'test-frame-'||owns,1000,jsonb_build_object('plan','basic','frame_pack',owns));
  if public.strider_frame_allowed(u,'paid_fogo') is distinct from owns then raise exception 'Receipt reconciliation failed';end if;
 end loop;
 if public.strider_frame_allowed(u,'10km') then raise exception 'Distance threshold ignored';end if;
end; $$;
rollback;

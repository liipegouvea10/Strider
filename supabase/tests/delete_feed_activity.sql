begin;
insert into auth.users(id,email) values ('bbbbbbbb-1111-4111-8111-111111111111','delete-test@example.invalid'),('bbbbbbbb-1111-4111-8111-111111111112','delete-other@example.invalid');
insert into public.strider_profiles(user_id) select id from auth.users where email like 'delete-%@example.invalid';
insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota) values('bbbbbbbb-1111-4111-8111-111111111111','delete-test',now(),1,300,'[]');
insert into public.strider_posts(id,user_id,run_id,visibility) values('bbbbbbbb-2222-4222-8222-111111111111','bbbbbbbb-1111-4111-8111-111111111111','delete-test','public');
do $$begin
 perform set_config('request.jwt.claim.sub','bbbbbbbb-1111-4111-8111-111111111112',true);
 begin perform public.strider_delete_feed_activity('bbbbbbbb-2222-4222-8222-111111111111');raise exception 'Owner guard failed';
 exception when others then if sqlerrm<>'Not activity owner' then raise;end if;end;
 perform set_config('request.jwt.claim.sub','bbbbbbbb-1111-4111-8111-111111111111',true);
 perform public.strider_delete_feed_activity('bbbbbbbb-2222-4222-8222-111111111111');
 perform public.strider_delete_feed_activity('bbbbbbbb-2222-4222-8222-111111111111');
 if exists(select from public.strider_posts where id='bbbbbbbb-2222-4222-8222-111111111111') then raise exception 'Deletion failed';end if;
 if not exists(select from public.strider_runs where id='delete-test') then raise exception 'Run lost';end if;
end;$$;
rollback;

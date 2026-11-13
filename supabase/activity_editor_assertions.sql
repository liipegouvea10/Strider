begin;
do $$declare u uuid:=gen_random_uuid(); outsider uuid:=gen_random_uuid(); teammate uuid:=gen_random_uuid(); clan uuid:=gen_random_uuid(); post uuid; d jsonb; f jsonb; n integer;
begin
 insert into auth.users(id) values(u),(outsider),(teammate);
 insert into public.strider_profiles(user_id) values(u),(outsider),(teammate);
 insert into public.strider_clans(id,owner_id,name) values(clan,u,'Teste transacional');
 insert into public.strider_clan_members(clan_id,user_id) values(clan,u),(clan,teammate);
 perform set_config('request.jwt.claim.sub',u::text,true);
 d:=jsonb_build_object('title','Pedalada de teste','description','Legenda pública','private_notes','SEGREDO PRIVADO','activity_type','cycle','tag','Treino leve','effort','Moderado','visibility','clan','muted',false,'media','[]'::jsonb);
 perform public.strider_save_activity_details(u,'cycle-test',jsonb_build_object('details',d,'km',10,'seconds',1800,'route','[]'::jsonb,'recorded_at',now()));
 perform public.strider_save_activity_details(u,'cycle-test',jsonb_build_object('details',d,'km',10,'seconds',1800,'route','[]'::jsonb,'recorded_at',now()));
 select id into post from public.strider_posts where user_id=u;
 if post is null or (select count(*) from public.strider_posts where user_id=u)<>1 then raise exception 'Publication not idempotent'; end if;
 if exists(select 1 from public.strider_runs where user_id=u) or exists(select 1 from public.strider_profiles where user_id=u and (moedas<>0 or xp<>0 or km_total<>0)) then raise exception 'Cycling rewarded'; end if;
 insert into storage.objects(bucket_id,name) values('strider-activities',u::text||'/private-test.png');
 perform public.strider_save_activity_details(u,'media-test',jsonb_build_object('details',jsonb_set(d,'{media}',jsonb_build_array(jsonb_build_object('kind','photo','storage',u::text||'/private-test.png'))),'km',10,'seconds',1800,'route','[]'::jsonb,'recorded_at',now()));
 perform set_config('request.jwt.claim.sub',outsider::text,true);
 if public.strider_can_view_activity_media(u::text||'/private-test.png') then raise exception 'Media exposed to outsider'; end if;

 if public.strider_can_view_post(post) then raise exception 'Clan privacy failed'; end if;
 execute 'set local role authenticated';
 select count(*) into n from public.strider_activity_details where user_id=u;
 if n<>0 then raise exception 'Private notes exposed'; end if;
 execute 'reset role';
 perform set_config('request.jwt.claim.sub',teammate::text,true);
 if not public.strider_can_view_activity_media(u::text||'/private-test.png') then raise exception 'Clan media unavailable'; end if;
 if not public.strider_can_view_post(post) then raise exception 'Teammate cannot view'; end if;
 f:=public.strider_feed('community','',null);
 if f::text like '%SEGREDO PRIVADO%' or jsonb_array_length(f->'items')=0 then raise exception 'Feed privacy failed'; end if;
 perform set_config('request.jwt.claim.sub',u::text,true);
 d:=jsonb_set(d,'{muted}','true');
 perform public.strider_save_activity_details(u,'muted-test',jsonb_build_object('details',d,'km',10,'seconds',1800,'route','[]'::jsonb,'recorded_at',now()));
 if exists(select 1 from public.strider_posts where user_id=u and activity_id='muted-test') then raise exception 'Muted activity published'; end if;
end;$$;
select 'PASS: notas privadas isoladas; clãs restritos; ciclismo sem recompensas; publicação idempotente; silêncio respeitado' as resultado;

rollback;

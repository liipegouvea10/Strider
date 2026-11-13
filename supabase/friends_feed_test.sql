-- Contas fictícias sem envio de e-mail; toda a transação é revertida.
begin;
do $$ begin
 if exists(select 1 from auth.users where id::text like '00000000-0000-4000-8000-0000000f80%') then raise exception 'Fixture exists'; end if;
end $$;
insert into auth.users(id,aud,role,email,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
select ('00000000-0000-4000-8000-0000000f800'||n)::uuid,'authenticated','authenticated',
 'strider-feed-'||n||'@example.invalid','{}','{}',now(),now() from generate_series(1,3)n;
insert into public.strider_profiles(user_id,nome)
select ('00000000-0000-4000-8000-0000000f800'||n)::uuid,'Fixture feed '||n from generate_series(1,3)n;
insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota)
select '00000000-0000-4000-8000-0000000f8001','feed-'||n,now(),5,1500,
 (select jsonb_agg(jsonb_build_object('lat',-23+x*.001,'lng',-46+x*.001)) from generate_series(1,200)x)
from generate_series(1,23)n;
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-0000000f8001","role":"authenticated"}',true);
set local role authenticated;
select public.strider_friend_action('00000000-0000-4000-8000-0000000f8001','00000000-0000-4000-8000-0000000f8002','request');
select public.strider_friend_action('00000000-0000-4000-8000-0000000f8001','00000000-0000-4000-8000-0000000f8002','request');
do $$ begin
 begin
  perform public.strider_friend_action('00000000-0000-4000-8000-0000000f8001','00000000-0000-4000-8000-0000000f8002','accept');
  raise exception 'Sender accepted request';
 exception when others then if sqlerrm<>'Invalid friend action' then raise; end if; end;
 begin
  perform public.strider_friend_action('00000000-0000-4000-8000-0000000f8002','00000000-0000-4000-8000-0000000f8003','request');
  raise exception 'Spoofed sender accepted';
 exception when others then if sqlerrm<>'Authentication required' then raise; end if; end;
end $$;
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-0000000f8002","role":"authenticated"}',true);
select public.strider_friend_action('00000000-0000-4000-8000-0000000f8002','00000000-0000-4000-8000-0000000f8001','request');
select public.strider_friend_action('00000000-0000-4000-8000-0000000f8002','00000000-0000-4000-8000-0000000f8001','accept');
select public.strider_friend_action('00000000-0000-4000-8000-0000000f8002','00000000-0000-4000-8000-0000000f8001','accept');
do $$ declare people jsonb; begin
 people:=public.strider_people('Fixture feed',0);
 if jsonb_array_length(people->'items')<>2 then raise exception 'People search failed'; end if;
 if not exists(select 1 from jsonb_array_elements(people->'items') p where p->>'id'='00000000-0000-4000-8000-0000000f8001' and p->>'relation'='friends') then raise exception 'Friend status missing'; end if;
 if jsonb_array_length(public.strider_people('',0)->'items')<>1 then raise exception 'Network list failed'; end if;
 perform public.strider_friend_action('00000000-0000-4000-8000-0000000f8002','00000000-0000-4000-8000-0000000f8003','request');
 perform public.strider_friend_action('00000000-0000-4000-8000-0000000f8002','00000000-0000-4000-8000-0000000f8003','cancel');
 perform public.strider_friend_action('00000000-0000-4000-8000-0000000f8002','00000000-0000-4000-8000-0000000f8003','request');
 perform set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-0000000f8003","role":"authenticated"}',true);
 perform public.strider_friend_action('00000000-0000-4000-8000-0000000f8003','00000000-0000-4000-8000-0000000f8002','reject');
 if jsonb_array_length(public.strider_people('',0)->'items')<>0 then raise exception 'Decline failed'; end if;
end $$;
reset role;
insert into public.strider_media(path,owner_id,kind) values('00000000-0000-4000-8000-0000000f8001/private.png','00000000-0000-4000-8000-0000000f8001','post');
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-0000000f8001","role":"authenticated"}',true);
set local role authenticated;
do $$ declare n integer; begin
 for n in 1..23 loop
  perform public.strider_publish_post('00000000-0000-4000-8000-0000000f8001',
   ('00000000-0000-4000-8000-'||lpad((88000+n)::text,12,'0'))::uuid,'feed-'||n,'Conquista de teste',
   case when n=1 then '00000000-0000-4000-8000-0000000f8001/private.png' else null end,
   case when n=1 then 'friends' else 'public' end,'Fixture Cidade / XX',true);
 end loop;
 perform public.strider_publish_post('00000000-0000-4000-8000-0000000f8001','00000000-0000-4000-8000-000000088001',
  'feed-1','Conquista de teste','00000000-0000-4000-8000-0000000f8001/private.png','friends','Fixture Cidade / XX',true);
end $$;
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-0000000f8003","role":"authenticated"}',true);
do $$ begin
 if public.strider_can_view_post('00000000-0000-4000-8000-000000088001') then raise exception 'Private post leaked'; end if;
 if exists(select 1 from public.strider_posts where id='00000000-0000-4000-8000-000000088001') then raise exception 'RLS leaked post'; end if;
 if jsonb_array_length(public.strider_feed('friends','',null)->'items')<>0 then raise exception 'Stranger in friends feed'; end if;
 begin
  perform public.strider_like_post('00000000-0000-4000-8000-0000000f8003','00000000-0000-4000-8000-000000088001',true);
  raise exception 'Private like allowed';
 exception when others then if sqlerrm<>'Post unavailable' then raise; end if; end;
 begin
  perform public.strider_comment_post('00000000-0000-4000-8000-0000000f8003','00000000-0000-4000-8000-000000088001',gen_random_uuid(),'Não pode');
  raise exception 'Private comment allowed';
 exception when others then if sqlerrm<>'Post unavailable' then raise; end if; end;
 begin
  perform public.strider_publish_post('00000000-0000-4000-8000-0000000f8003',gen_random_uuid(),'feed-1','Fraude',null,'public','',false);
  raise exception 'Other user run published';
 exception when others then if sqlerrm<>'Sync run first' then raise; end if; end;
end $$;
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-0000000f8002","role":"authenticated"}',true);
do $$ declare page jsonb; nextpage jsonb; route jsonb; row jsonb; begin
 page:=public.strider_feed('friends','',null);
 if jsonb_array_length(page->'items')<>20 or page->'next_cursor'='null'::jsonb then raise exception 'Missing pagination'; end if;
 nextpage:=public.strider_feed('friends','',page->'next_cursor');
 if jsonb_array_length(nextpage->'items')<>3 then raise exception 'Wrong second page'; end if;
 if exists(select 1 from jsonb_array_elements(page->'items') a join jsonb_array_elements(nextpage->'items') b on a->>'id'=b->>'id') then raise exception 'Duplicate page rows'; end if;
 row:=page->'items'->0; route:=row->'route';
 if (row->>'km')::numeric<>5 or (row->>'seconds')::integer<>1500 then raise exception 'Wrong metrics'; end if;
 if jsonb_array_length(route)>100 or jsonb_array_length(route)<2 or (route->0) ? 'lat' or (route->0) ? 'lng' then raise exception 'GPS leaked'; end if;
 page:=public.strider_feed('community','Fixture Cidade / XX',null);
 if page->'items'->0->>'region'<>'Fixture Cidade / XX' then raise exception 'Region priority failed'; end if;
 perform public.strider_like_post('00000000-0000-4000-8000-0000000f8002','00000000-0000-4000-8000-000000088001',true);
 page:=public.strider_like_post('00000000-0000-4000-8000-0000000f8002','00000000-0000-4000-8000-000000088001',true);
 if (page->>'likes')::integer<>1 then raise exception 'Duplicate like'; end if;
 perform public.strider_comment_post('00000000-0000-4000-8000-0000000f8002','00000000-0000-4000-8000-000000088001','00000000-0000-4000-8000-000000089001','Boa corrida!');
 perform public.strider_comment_post('00000000-0000-4000-8000-0000000f8002','00000000-0000-4000-8000-000000088001','00000000-0000-4000-8000-000000089001','Boa corrida!');
 if jsonb_array_length(public.strider_comments('00000000-0000-4000-8000-000000088001')->'items')<>1 then raise exception 'Duplicate comment'; end if;
end $$;
reset role;
-- Fixture de Storage em subtransação: não há upload nem deleção de arquivo real.
do $$ begin
 begin
  insert into storage.objects(bucket_id,name,owner_id) values('strider-media','00000000-0000-4000-8000-0000000f8001/private.png','00000000-0000-4000-8000-0000000f8001');
  execute 'set local role authenticated';
  if not exists(select 1 from storage.objects where name='00000000-0000-4000-8000-0000000f8001/private.png') then raise exception 'Friend photo missing'; end if;
  perform public.strider_friend_action('00000000-0000-4000-8000-0000000f8002','00000000-0000-4000-8000-0000000f8001','remove');
  if exists(select 1 from storage.objects where name='00000000-0000-4000-8000-0000000f8001/private.png') then raise exception 'Photo leaked after unfriend'; end if;
  if public.strider_can_view_post('00000000-0000-4000-8000-000000088001') then raise exception 'Unfriend access survived'; end if;
  raise exception 'ROLLBACK_STORAGE_FIXTURE';
 exception when others then if sqlerrm<>'ROLLBACK_STORAGE_FIXTURE' then raise; end if; end;
end $$;
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-0000000f8001","role":"authenticated"}',true);
set local role authenticated;
select public.strider_delete_account();
reset role;
do $$ begin
 if exists(select 1 from public.strider_posts where user_id='00000000-0000-4000-8000-0000000f8001') then raise exception 'Posts survived account deletion'; end if;
 if exists(select 1 from public.strider_post_comments where id='00000000-0000-4000-8000-000000089001') then raise exception 'Comment survived deleted post'; end if;
 if exists(select 1 from public.strider_friendships where requester='00000000-0000-4000-8000-0000000f8001' or recipient='00000000-0000-4000-8000-0000000f8001') then raise exception 'Friends survived deletion'; end if;
 if has_function_privilege('anon','public.strider_feed(text,text,jsonb)','execute') then raise exception 'Anonymous feed allowed'; end if;
end $$;
rollback;
select 'PASSOU: amizade, aceite, autoria, RLS, mídia privada, publicação idempotente, feed de amigos, paginação, região, rota sem GPS, curtidas, comentários e exclusão em cascata. Fixtures desfeitas.' as resultado;

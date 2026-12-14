begin;
insert into auth.users(id,email,email_confirmed_at) values
('ffffffff-1111-4111-8111-000000000001','feed-a@example.invalid',now()),
('ffffffff-1111-4111-8111-000000000002','feed-b@example.invalid',now()),
('ffffffff-1111-4111-8111-000000000003','feed-c@example.invalid',now());
insert into public.strider_profiles(user_id,nome) select id,'Corredor do feed' from auth.users where id::text like 'ffffffff-%';
insert into storage.objects(id,bucket_id,name,metadata) values
(gen_random_uuid(),'strider-social','ffffffff-1111-4111-8111-000000000001/photo.png','{"mimetype":"image/png","size":1024}'),
(gen_random_uuid(),'strider-social','ffffffff-1111-4111-8111-000000000001/video.mp4','{"mimetype":"video/mp4","size":1024}'),
(gen_random_uuid(),'strider-social','ffffffff-1111-4111-8111-000000000001/draft.png','{"mimetype":"image/png","size":1024}');
alter table storage.objects enable row level security;
grant select on storage.objects to authenticated;
grant usage on schema storage to authenticated;
set local role authenticated;
do $$declare a uuid:='ffffffff-1111-4111-8111-000000000001';b uuid:='ffffffff-1111-4111-8111-000000000002';c uuid:='ffffffff-1111-4111-8111-000000000003';p uuid:='abababab-1111-4111-8111-000000000001';begin
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform public.strider_publish_social(a,p,'Texto sem corrida');
 perform public.strider_publish_social(a,p,'Texto sem corrida');
 perform public.strider_publish_social(a,'abababab-1111-4111-8111-000000000002','', '[{"kind":"photo","storage":"ffffffff-1111-4111-8111-000000000001/photo.png"}]');
 perform public.strider_publish_social(a,'abababab-1111-4111-8111-000000000003','Vídeo','[{"kind":"video","storage":"ffffffff-1111-4111-8111-000000000001/video.mp4","duration":15}]');
 begin perform public.strider_publish_social(a,'abababab-1111-4111-8111-000000000006','', '[]');raise exception 'Empty post accepted';exception when raise_exception then if sqlerrm='Empty post accepted' then raise;end if;end;
 begin perform public.strider_publish_social(a,'abababab-1111-4111-8111-000000000006','Longo','[{"kind":"video","storage":"ffffffff-1111-4111-8111-000000000001/video.mp4","duration":15.001}]');raise exception 'Long video accepted';exception when raise_exception then if sqlerrm='Long video accepted' then raise;end if;end;
 perform set_config('request.jwt.claim.sub',b::text,true);
 if jsonb_array_length(public.strider_feed()->'items')<>3 then raise exception 'Global feed restricted to author';end if;
 if jsonb_array_length(public.strider_feed('following')->'items')<>0 then raise exception 'Following leaked unfollowed posts';end if;
 if (select count(*) from public.strider_posts)<>3 then raise exception 'Public post RLS failed';end if;
 if (select count(*) from storage.objects where bucket_id='strider-social')<>2 then raise exception 'Public media unreadable or private draft exposed';end if;
 if not public.strider_can_view_social_media(a::text||'/photo.png') then raise exception 'Photo unreadable';end if;
 if public.strider_can_view_social_media(a::text||'/draft.png') then raise exception 'Draft exposed';end if;
 perform public.strider_like_post(b,p,true);
 perform public.strider_comment_post(b,p,'cdcdcdcd-1111-4111-8111-000000000001','Comentário público');
 perform public.strider_report_post(p,'Spam ou fraude');perform public.strider_report_post(p,'Spam ou fraude');
 perform public.strider_publish_social(b,'abababab-1111-4111-8111-000000000004','Minha publicação');
 if jsonb_array_length(public.strider_feed('following')->'items')<>1 then raise exception 'Own posts missing from following';end if;
 perform public.strider_follow(b,a,true);
 if jsonb_array_length(public.strider_feed('following')->'items')<>4 then raise exception 'Following direction invalid';end if;
 perform set_config('request.jwt.claim.sub',c::text,true);
 if (select count(*) from public.strider_post_likes)<>1 or (select count(*) from public.strider_post_comments)<>1 then raise exception 'Public interactions hidden from other users';end if;
 if (public.strider_post_detail(p)->>'caption')<>'Texto sem corrida' then raise exception 'Expanded publication unavailable';end if;
 perform public.strider_publish_social(c,'abababab-1111-4111-8111-000000000005','Terceiro corredor');
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform public.strider_comment_post(a,'abababab-1111-4111-8111-000000000005','cdcdcdcd-1111-4111-8111-000000000002','Comentário que será bloqueado');
 perform set_config('request.jwt.claim.sub',b::text,true);
 perform public.strider_block_user(a);
 if public.strider_can_view_post(p) then raise exception 'Blocked post visible';end if;
 if jsonb_array_length(public.strider_feed()->'items')<>2 then raise exception 'Blocked posts persisted in feed';end if;
 if jsonb_array_length(public.strider_comments('abababab-1111-4111-8111-000000000005')->'items')<>0 then raise exception 'Blocked comments persisted';end if;
 if exists(select from public.strider_post_comments where user_id=a) then raise exception 'Blocked comment RLS leak';end if;
 if exists(select from storage.objects where bucket_id='strider-social') then raise exception 'Blocked media RLS leak';end if;
 begin perform public.strider_follow(b,a,true);raise exception 'Blocked follow allowed';exception when raise_exception then if sqlerrm='Blocked follow allowed' then raise;end if;end;
 begin perform public.strider_create_direct_duel(a,'day');raise exception 'Blocked challenge allowed';exception when raise_exception then if sqlerrm='Blocked challenge allowed' then raise;end if;end;
 perform public.strider_block_user(a,false);
 if not public.strider_can_view_post(p) then raise exception 'Unblock failed';end if;
 if jsonb_array_length(public.strider_public_runs(a)->'items')<>0 then raise exception 'Social posts counted as running activities';end if;
end $$;
reset role;
do $$begin
 if (select count(*) from public.strider_post_reports)<>1 then raise exception 'Report duplicate';end if;
 if has_table_privilege('authenticated','public.strider_post_reports','SELECT') then raise exception 'Reports exposed to clients';end if;
end $$;
rollback;

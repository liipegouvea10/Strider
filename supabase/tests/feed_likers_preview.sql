begin;
insert into auth.users(id,email,email_confirmed_at)select ('aaaaaaaa-5555-4555-8555-'||lpad(n::text,12,'0'))::uuid,'feed-polish-'||n||'@example.invalid',now() from generate_series(1,56)n;
insert into public.strider_profiles(user_id,nome)select id,'Feed polish '||right(id::text,3) from auth.users where id::text like 'aaaaaaaa-5555-%';
insert into public.strider_posts(id,user_id,caption,visibility,post_type) values('aaaaaaaa-6666-4666-8666-000000000001','aaaaaaaa-5555-4555-8555-000000000001','Social fixture','public','social');
insert into public.strider_post_likes(post_id,user_id)select 'aaaaaaaa-6666-4666-8666-000000000001',id from auth.users where id::text like 'aaaaaaaa-5555-%';
insert into public.strider_post_comments(id,post_id,user_id,body,created_at)values
('aaaaaaaa-7777-4777-8777-000000000001','aaaaaaaa-6666-4666-8666-000000000001','aaaaaaaa-5555-4555-8555-000000000003','Último comentário visível',now()-interval '1 minute'),
('aaaaaaaa-7777-4777-8777-000000000002','aaaaaaaa-6666-4666-8666-000000000001','aaaaaaaa-5555-4555-8555-000000000002','Comentário bloqueado',now());
set local role authenticated;
do $$declare p uuid:='aaaaaaaa-6666-4666-8666-000000000001';u uuid:='aaaaaaaa-5555-4555-8555-000000000056';x jsonb;y jsonb;begin
 perform set_config('request.jwt.claim.sub',u::text,true);
 x:=public.strider_post_likers(p);
 if jsonb_array_length(x->'items')<>50 or (x->>'total')::int<>56 or x->'next_cursor'='null'::jsonb then raise exception 'Likes first page incomplete';end if;
 y:=public.strider_post_likers(p,x->'next_cursor');
 if jsonb_array_length(y->'items')<>6 or y->'items'->0->>'id'=x->'items'->0->>'id' or y->'next_cursor'<>'null'::jsonb then raise exception 'Likes cursor duplicated/incomplete';end if;
 if x->'items'->0->>'rank'<>'Aspirante' or not (x->'items'->0 ? 'frame') then raise exception 'Liker profile metadata missing';end if;
 perform public.strider_block_user('aaaaaaaa-5555-4555-8555-000000000002');
 x:=public.strider_post_likers(p);
 if (x->>'total')::int<>55 or exists(select from jsonb_array_elements(x->'items') row where row->>'id'='aaaaaaaa-5555-4555-8555-000000000002') then raise exception 'Blocked liker exposed';end if;
 x:=public.strider_post_detail(p);
 if x->'comments_preview'->0->>'body'<>'Último comentário visível' or jsonb_array_length(x->'comments_preview')<>1 then raise exception 'Preview leaks blocked comment';end if;
 x:=public.strider_feed('community');
 if not exists(select from jsonb_array_elements(x->'items') row where row->>'id'=p::text and row->'comments_preview'->0->>'body'='Último comentário visível') then raise exception 'Feed preview missing';end if;
 if has_function_privilege('authenticated','public.strider_comment_preview(uuid)','EXECUTE') or has_function_privilege('anon','public.strider_post_likers(uuid,jsonb)','EXECUTE') then raise exception 'Unsafe preview/likes grants';end if;
end $$;
reset role;
update public.strider_posts set visibility='clan' where id='aaaaaaaa-6666-4666-8666-000000000001';
set local role authenticated;
do $$begin
 perform set_config('request.jwt.claim.sub','aaaaaaaa-5555-4555-8555-000000000056',true);
 begin perform public.strider_post_likers('aaaaaaaa-6666-4666-8666-000000000001');raise exception 'Private likes leaked';exception when raise_exception then if sqlerrm<>'Post unavailable' then raise;end if;end;
 begin perform public.strider_post_detail('aaaaaaaa-6666-4666-8666-000000000001');raise exception 'Private preview leaked';exception when raise_exception then if sqlerrm<>'Post unavailable' then raise;end if;end;
end $$;
reset role;
rollback;

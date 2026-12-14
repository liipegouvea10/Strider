-- Exercita a direção das relações, privacidade, filtros, convites e descoberta.
begin;
insert into auth.users(id,email,email_confirmed_at) values
 ('aaaaaaaa-1111-4000-8000-000000000001','follow-a@example.invalid',now()),
 ('aaaaaaaa-1111-4000-8000-000000000002','follow-b@example.invalid',now()),
 ('aaaaaaaa-1111-4000-8000-000000000003','follow-c@example.invalid',now());
insert into public.strider_profiles(user_id,nome)
select id,email from auth.users where id::text like 'aaaaaaaa-1111-4000-8000-00000000000_';
insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota)
select user_id,'rede',now(),1,350,'[]' from public.strider_profiles where user_id::text like 'aaaaaaaa-1111-4000-8000-00000000000_';
insert into public.strider_posts(id,user_id,run_id,visibility)
select user_id,user_id,'rede',case when user_id::text like '%3' then 'friends' else 'public' end from public.strider_profiles where user_id::text like 'aaaaaaaa-1111-4000-8000-00000000000_';
insert into public.strider_clans(id,owner_id,name) values('aaaaaaaa-1111-4000-8000-000000000010','aaaaaaaa-1111-4000-8000-000000000001','Equipe');
set local role authenticated;
do $$
declare a uuid:='aaaaaaaa-1111-4000-8000-000000000001'; b uuid:='aaaaaaaa-1111-4000-8000-000000000002'; c uuid:='aaaaaaaa-1111-4000-8000-000000000003';
 hashes text[]:=array[encode(sha256(convert_to('follow-b@example.invalid','UTF8')),'hex')];
begin
 perform set_config('request.jwt.claim.sub',a::text,true);
 begin
  perform public.strider_follow(b,c,true);
  raise exception 'Spoofed follower allowed';
 exception when others then if sqlerrm<>'Invalid follow' then raise;end if;end;
 perform public.strider_follow(a,b,true); perform public.strider_follow(a,b,true);
 if public.strider_social_profile(b)->>'followers'<>'1' or public.strider_social_profile(b)->>'following_count'<>'0' then raise exception 'Directional counts';end if;
 if public.strider_network(b,'followers')->'items'->0->>'id'<>a::text then raise exception 'List mismatch';end if;
 if jsonb_array_length(public.strider_ranking('following','all','distance')->'items')<>2 then raise exception 'Ranking mismatch'; end if;
 -- Seguindo agora inclui as publicações do próprio corredor.
 if jsonb_array_length(public.strider_feed('following')->'items')<>2 then raise exception 'Feed mismatch'; end if;
 perform public.strider_follow(a,c,true);
 if public.strider_can_view_post(c) then raise exception 'Restricted post leaked'; end if;
 if public.strider_match_contacts(hashes)<>'[]' then raise exception 'Matching without opt-in'; end if;
 perform public.strider_invite_connection(b,'clan','aaaaaaaa-1111-4000-8000-000000000010');
 perform set_config('request.jwt.claim.sub',b::text,true);
 if jsonb_array_length(public.strider_connection_inbox())<>1 then raise exception 'Missing invite';end if;
 perform public.strider_contact_preference(true);
 perform set_config('request.jwt.claim.sub',a::text,true);
 if jsonb_array_length(public.strider_match_contacts(hashes))<>1 then raise exception 'Contact not found'; end if;
 perform public.strider_follow(a,b,false);
 if public.strider_social_profile(b)->>'followers'<>'0' then raise exception 'Unfollow mismatch';end if;
 if has_table_privilege('authenticated','public.strider_follows','INSERT') or has_function_privilege('anon','public.strider_match_contacts(text[])','EXECUTE') then raise exception 'Excessive privileges'; end if;
end; $$;
rollback;

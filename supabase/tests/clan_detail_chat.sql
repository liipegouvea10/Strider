begin;
insert into auth.users(id,email,email_confirmed_at)
select ('98bb0000-1111-4111-8111-'||lpad(n::text,12,'0'))::uuid,'clan-chat-'||n||'@example.invalid',now() from generate_series(1,3)n;
insert into public.strider_profiles(user_id,nome)
select id,'Clan chat test' from auth.users where id::text like '98bb0000-1111-%';
set local role authenticated;
do $$declare a uuid:='98bb0000-1111-4111-8111-000000000001';
b uuid:='98bb0000-1111-4111-8111-000000000002';c uuid:='98bb0000-1111-4111-8111-000000000003';
g uuid:='98bb0000-2222-4222-8222-000000000001';req uuid;d uuid;begin
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform public.strider_save_clan('Chat audit clan',null,'Neon',g);
 perform public.strider_follow(a,b,true);
 perform set_config('request.jwt.claim.sub',b::text,true);
 perform public.strider_follow(b,a,true);
 perform public.strider_request_clan(g);
 perform set_config('request.jwt.claim.sub',c::text,true);
 perform public.strider_request_clan(g);
 begin perform public.strider_clan_chat(g);raise exception 'Visitor read chat';exception when raise_exception then if sqlerrm<>'Clan member required' then raise;end if;end;
 begin perform public.strider_clan_center(g);raise exception 'Visitor read center';exception when raise_exception then if sqlerrm<>'Clan member required' then raise;end if;end;
 begin perform public.strider_clan_send_message(g,'forbidden',gen_random_uuid());raise exception 'Visitor sent message';exception when raise_exception then if sqlerrm<>'Clan member required' then raise;end if;end;
 if exists(select from public.strider_clan_messages where clan_id=g) then raise exception 'RLS leaked messages';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);
 select id into req from public.strider_clan_requests where clan_id=g and user_id=b;
 perform public.strider_review_clan_request(req,true);
 perform set_config('request.jwt.claim.sub',b::text,true);
 if (public.strider_clan_center(g)->>'can_review')::boolean then raise exception 'Member became manager';end if;
 if jsonb_array_length(public.strider_clan_center(g)->'requests')<>1 then raise exception 'Read-only requests unavailable';end if;
 req:=(public.strider_clan_center(g)->'requests'->0->>'id')::uuid;
 begin perform public.strider_review_clan_request(req,true);raise exception 'Member approved a request';exception when raise_exception then if sqlerrm<>'Owner required' then raise;end if;end;
 perform public.strider_clan_send_message(g,'Olá, clã!','98bb0000-3333-4333-8333-000000000001');
 perform public.strider_clan_send_message(g,'Olá, clã!','98bb0000-3333-4333-8333-000000000001');
 if (select count(*) from public.strider_clan_messages where kind='message' and clan_id=g)<>1 then raise exception 'Message duplicated';end if;
 begin insert into public.strider_clan_messages(clan_id,sender_id,body)values(g,b,'forged');raise exception 'Direct client write allowed';exception when insufficient_privilege then null;end;
 if not (public.strider_clan_challenge_check(g,a)->>'allowed')::boolean then raise exception 'Valid duel unavailable';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);
 d:=public.strider_create_direct_duel(b,'day','98bb0000-4444-4444-8444-000000000001');
 perform set_config('request.jwt.claim.sub',b::text,true);
 perform public.strider_accept_duel(d,null);
 if not exists(select from public.strider_clan_messages where clan_id=g and kind='duel_started' and duel_id=d) then raise exception 'Duel event missing';end if;
 if (public.strider_clan_challenge_check(g,a)->>'allowed')::boolean then raise exception 'Plan limit bypass';end if;
end $$;
reset role;
insert into public.strider_runs(user_id,id,recorded_at,distancia_km,segundos_totais,rota)
values('98bb0000-1111-4111-8111-000000000002','clan-chat-run',now(),2,600,'[]');
set local role authenticated;
do $$declare g uuid:='98bb0000-2222-4222-8222-000000000001';begin
 perform set_config('request.jwt.claim.sub','98bb0000-1111-4111-8111-000000000002',true);
 if (public.strider_clan_stats(g)->>'km_total')::numeric<>2 or (public.strider_clan_stats(g)->>'pace')::numeric<>300 then raise exception 'Wrong aggregate stats';end if;
 if not exists(select from public.strider_clan_messages where clan_id=g and kind='run_finished' and km=2) then raise exception 'Run event missing';end if;
 if has_table_privilege('authenticated','public.strider_clan_messages','INSERT') or has_function_privilege('anon','public.strider_clan_chat(uuid,timestamptz,uuid)','EXECUTE') then raise exception 'Unsafe grants';end if;
end $$;
reset role;
delete from public.strider_clan_members where clan_id='98bb0000-2222-4222-8222-000000000001' and user_id='98bb0000-1111-4111-8111-000000000002';
set local role authenticated;
do $$begin
 perform set_config('request.jwt.claim.sub','98bb0000-1111-4111-8111-000000000002',true);
 if exists(select from public.strider_clan_messages where clan_id='98bb0000-2222-4222-8222-000000000001') then raise exception 'Former member retained access';end if;
 begin perform public.strider_clan_chat('98bb0000-2222-4222-8222-000000000001');raise exception 'Former member read chat';exception when raise_exception then if sqlerrm<>'Clan member required' then raise;end if;end;
end $$;
reset role;
rollback;

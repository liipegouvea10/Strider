-- Executar ANTES da migração, somente na mesma transação de teste/rollback.
do $$ declare a uuid:=gen_random_uuid();b uuid:=gen_random_uuid();d uuid:=gen_random_uuid();begin
 insert into auth.users(id) values(a),(b);
 insert into public.strider_profiles(user_id,moedas,crystals) values(a,1000,321),(b,1000,321);
 perform set_config('strider.refund.a',a::text,true);perform set_config('strider.refund.b',b::text,true);
 perform set_config('strider.refund.duel',d::text,true);
 perform set_config('request.jwt.claim.sub',a::text,true);perform public.strider_create_duel('day',500,null,d);
 perform set_config('request.jwt.claim.sub',b::text,true);perform public.strider_accept_duel(d);
end;$$;

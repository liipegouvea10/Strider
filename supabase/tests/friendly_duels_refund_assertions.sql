-- Executar DEPOIS da migração na mesma transação da fixture; nunca manter os usuários sintéticos.
do $$ declare a uuid:=current_setting('strider.refund.a')::uuid;b uuid:=current_setting('strider.refund.b')::uuid;d uuid:=current_setting('strider.refund.duel')::uuid;begin
 if (select count(*) from public.strider_profiles where user_id in(a,b) and moedas=1000 and crystals=321)<>2 then raise exception 'FAIL refund/isolation';end if;
 if not exists(select 1 from public.strider_duels where id=d and status='active' and stake=0) then raise exception 'FAIL duel preserved';end if;
 if (select count(*) from public.strider_arena_ledger where duel_id=d and kind='refund' and amount=500)<>2 then raise exception 'FAIL refunds';end if;
end;$$;
rollback;
select 'PASS: escrow antigo devolvido, cristais intactos e duelo ativo preservado' as resultado;

begin;
do $$declare original text;patched text;
begin
 original:=pg_get_functiondef('public.strider_duel_list(uuid)'::regprocedure);
 if position('inv.nome' in original)=0 then
  patched:=replace(original,'coalesce(c2.name,p2.nome,','coalesce(c2.name,p2.nome,inv.nome,');
  if patched=original then raise exception 'Unexpected duel opponent projection';end if;
  execute patched;
 end if;
 original:=pg_get_functiondef('public.strider_delete_account()'::regprocedure);
 if position('invited_user=v_user' in original)=0 then
  patched:=replace(original,'creator_id=v_user or opponent_id=v_user','creator_id=v_user or opponent_id=v_user or invited_user=v_user');
  if patched=original then raise exception 'Unexpected account deletion function';end if;
  execute patched;
 end if;
end $$;
commit;

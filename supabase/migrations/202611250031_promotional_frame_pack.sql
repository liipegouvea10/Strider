begin;
-- A manual gift remains valid when RevenueCat reconciles an account without a receipt.
alter table public.strider_frame_packs add column promotional boolean not null default false;
do $$
declare original text; updated text;
begin
 original:=pg_get_functiondef('public.strider_rc_apply(uuid,uuid,text,bigint,jsonb)'::regprocedure);
 updated:=replace(original,
   'delete from public.strider_frame_packs where user_id=p_user;',
   'delete from public.strider_frame_packs where user_id=p_user and not promotional;');
 updated:=replace(updated,
   'insert into public.strider_frame_packs values(p_user)',
   'insert into public.strider_frame_packs(user_id) values(p_user)');
 if updated=original or position('and not promotional' in updated)=0 then
   raise exception 'Unexpected RevenueCat reconciliation definition';
 end if;
 execute updated;
end; $$;
notify pgrst,'reload schema';
commit;

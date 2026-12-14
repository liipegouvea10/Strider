begin;
create function public.strider_blocked_accounts() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('items',coalesce(jsonb_agg(jsonb_build_object('id',p.user_id,'name',p.nome,'avatar',p.avatar,'frame',p.moldura_equipada,'prestige',p.prestige) order by lower(p.nome),p.user_id),'[]'))
 from public.strider_blocks b join public.strider_profiles p on p.user_id=b.blocked where b.blocker=auth.uid() and public.strider_account_active();
$$;
revoke all on function public.strider_blocked_accounts() from public,anon;
grant execute on function public.strider_blocked_accounts() to authenticated;
create function public.strider_social_media_paths() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(name),'[]') from(select name from storage.objects where bucket_id='strider-social' and public.strider_account_active() and split_part(name,'/',1)=auth.uid()::text order by name limit 100)s;
$$;
create function public.strider_discard_social_media(p_path text) returns boolean language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() or split_part(p_path,'/',1)<>auth.uid()::text then return false;end if;
 perform 1 from public.strider_profiles where user_id=auth.uid() for update;
 return not exists(select from public.strider_posts where social_media @> jsonb_build_array(jsonb_build_object('storage',p_path)));
end $$;
create function public.strider_social_media_delete_guard() returns trigger language plpgsql security definer set search_path='' as $$begin
 if exists(select from storage.objects where bucket_id='strider-social' and split_part(name,'/',1)=old.id::text) then raise exception 'Remove social media first';end if;return old;
end $$;
create trigger strider_social_media_delete_guard before delete on auth.users for each row execute function public.strider_social_media_delete_guard();
revoke all on function public.strider_social_media_delete_guard() from public,anon,authenticated;
revoke all on function public.strider_social_media_paths(),public.strider_discard_social_media(text) from public,anon;
grant execute on function public.strider_social_media_paths(),public.strider_discard_social_media(text) to authenticated;
do $$declare d text;patched text;begin
 d:=pg_get_functiondef('public.strider_follow(uuid,uuid,boolean)'::regprocedure);
 patched:=replace(d,'if p_follow then','if p_follow and public.strider_is_blocked(auth.uid(),p_target) then raise exception ''Runner unavailable'';end if; if p_follow then');execute patched;
 d:=pg_get_functiondef('public.strider_create_direct_duel(uuid,text,uuid)'::regprocedure);
 patched:=replace(d,' perform public.strider_ensure_profile();',' if public.strider_is_blocked(auth.uid(),p_target) then raise exception ''Runner unavailable'';end if; perform public.strider_ensure_profile();');
 if patched=d then raise exception 'Unexpected direct duel function';end if;execute patched;
 d:=pg_get_functiondef('public.strider_notification_list(text,integer)'::regprocedure);
 patched:=replace(d,'where n.recipient=auth.uid()','where not public.strider_is_blocked(auth.uid(),n.actor) and n.recipient=auth.uid()');execute patched;
 d:=pg_get_functiondef('public.strider_network(uuid,text,text,integer)'::regprocedure);
 patched:=replace(d,'where public.strider_account_active() and case p_scope','where public.strider_account_active() and not public.strider_is_blocked(auth.uid(),user_id) and case p_scope');
 if patched=d then raise exception 'Unexpected network function';end if;execute patched;
end $$;
notify pgrst,'reload schema';
commit;

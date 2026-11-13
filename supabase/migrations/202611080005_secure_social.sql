begin;
create function public.strider_secure_action(p_expected_user uuid,p_action text,p_params jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare v_result uuid;
begin
 if auth.uid() is null or auth.uid() is distinct from p_expected_user then raise exception 'Authentication required'; end if;
 case p_action
 when 'strider_save_clan' then v_result:=public.strider_save_clan(p_params->>'p_name',p_params->>'p_photo',p_params->>'p_frame',(p_params->>'p_id')::uuid);
 when 'strider_join_clan' then perform public.strider_join_clan((p_params->>'p_clan')::uuid);
 when 'strider_manage_member' then perform public.strider_manage_member((p_params->>'p_clan')::uuid,(p_params->>'p_user')::uuid,p_params->>'p_action');
 when 'strider_create_duel' then v_result:=public.strider_create_duel(p_params->>'p_period',(p_params->>'p_stake')::integer,(p_params->>'p_clan')::uuid,(p_params->>'p_id')::uuid);
 when 'strider_accept_duel' then perform public.strider_accept_duel((p_params->>'p_duel')::uuid,(p_params->>'p_clan')::uuid);
 when 'strider_cancel_duel' then perform public.strider_cancel_duel((p_params->>'p_duel')::uuid);
 else raise exception 'Invalid action';
 end case;
 return to_jsonb(v_result);
end; $$;
revoke all on function public.strider_secure_action(uuid,text,jsonb) from public,anon;
grant execute on function public.strider_secure_action(uuid,text,jsonb) to authenticated;
create index strider_story_expiration on public.strider_media(expires_at) where kind='story';
create index strider_members_user on public.strider_clan_members(user_id,clan_id);
create index strider_due_duels on public.strider_duels(ends_at) where status in('open','active');
notify pgrst,'reload schema';
commit;

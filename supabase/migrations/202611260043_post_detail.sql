begin;
create function public.strider_post_detail(p_post uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare p public.strider_posts;r jsonb;u public.strider_profiles;
begin
 select * into p from public.strider_posts where id=p_post and public.strider_can_view_post(id);
 if not found then raise exception 'Post unavailable';end if;
 select * into u from public.strider_profiles where user_id=p.user_id;
 r:=case when p.post_type='activity' then public.strider_public_activity(p.id) else jsonb_build_object('media',p.social_media,'route','[]'::jsonb) end;
 return r||jsonb_build_object('id',p.id,'user_id',p.user_id,'post_type',p.post_type,'caption',p.caption,'created_at',p.created_at,'visibility',p.visibility,
 'name',u.nome,'avatar',u.avatar,'frame',u.moldura_equipada,'prestige',u.prestige,'following',public.strider_is_following(auth.uid(),p.user_id),
 'media_bucket',case when p.post_type='social' then 'strider-social' else 'strider-activities' end,
 'likes',(select count(*) from public.strider_post_likes l where l.post_id=p.id and not public.strider_is_blocked(auth.uid(),l.user_id)),
 'liked',exists(select from public.strider_post_likes where post_id=p.id and user_id=auth.uid()),
 'comments',(select count(*) from public.strider_post_comments c where c.post_id=p.id and not public.strider_is_blocked(auth.uid(),c.user_id)));
end $$;
revoke all on function public.strider_post_detail(uuid) from public,anon;
grant execute on function public.strider_post_detail(uuid) to authenticated;
notify pgrst,'reload schema';
commit;

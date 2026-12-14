begin;
create function public.strider_comment_preview(p_post uuid) returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(x order by created_at desc,id desc),'[]') from (
 select c.id,c.user_id,c.body,c.created_at,p.nome name,p.avatar,p.moldura_equipada frame,p.prestige
 from public.strider_post_comments c join public.strider_profiles p on p.user_id=c.user_id
 where c.post_id=p_post and public.strider_can_view_post(p_post) and not public.strider_is_blocked(auth.uid(),c.user_id)
 order by c.created_at desc,c.id desc limit 1)x;
$$;
revoke all on function public.strider_comment_preview(uuid) from public,anon,authenticated;
create function public.strider_post_likers(p_post uuid,p_cursor jsonb default null) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;begin
 if not public.strider_can_view_post(p_post) then raise exception 'Post unavailable';end if;
 with limited as (
 select p.user_id id,p.nome name,p.avatar,p.moldura_equipada frame,p.prestige,
 public.strider_duel_runner(p.user_id)->>'rank' rank,public.strider_is_following(auth.uid(),p.user_id) following
 from public.strider_post_likes l join public.strider_profiles p on p.user_id=l.user_id
 where l.post_id=p_post and not public.strider_is_blocked(auth.uid(),l.user_id)
 and (p_cursor is null or l.user_id>(p_cursor->>'user_id')::uuid)
 order by l.user_id limit 51),page as(select * from limited order by id limit 50)
 select jsonb_build_object('items',coalesce((select jsonb_agg(to_jsonb(page) order by id) from page),'[]'),
 'total',(select count(*) from public.strider_post_likes where post_id=p_post and not public.strider_is_blocked(auth.uid(),user_id)),
 'next_cursor',case when (select count(*) from limited)>50 then (select jsonb_build_object('user_id',id) from page order by id desc limit 1) else null end) into result;
 return result;
end $$;
revoke all on function public.strider_post_likers(uuid,jsonb) from public,anon;
grant execute on function public.strider_post_likers(uuid,jsonb) to authenticated;
do $$declare s text;patched text;begin
 s:=pg_get_functiondef('public.strider_feed(text,text,jsonb)'::regprocedure);
 patched:=replace(s,'details as(select p.id,','details as(select public.strider_comment_preview(p.id) comments_preview,p.id,');
 if s=patched then raise exception 'Unexpected feed structure';end if;execute patched;
 s:=pg_get_functiondef('public.strider_post_detail(uuid)'::regprocedure);
 patched:=replace(s,'''id'',p.id,','''comments_preview'',public.strider_comment_preview(p.id),''id'',p.id,');
 if s=patched then raise exception 'Unexpected post detail structure';end if;execute patched;
end $$;
notify pgrst,'reload schema';
commit;

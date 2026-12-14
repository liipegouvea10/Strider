begin;

create function public.strider_delete_comment(
  p_expected_user uuid,
  p_post uuid,
  p_id uuid
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  author uuid := auth.uid();
begin
  if author is null or author is distinct from p_expected_user
     or not public.strider_account_active()
     or not public.strider_can_view_post(p_post) then
    raise exception 'Post unavailable';
  end if;

  delete from public.strider_post_comments
  where id = p_id and post_id = p_post and user_id = author;

  if not found and exists (
    select 1 from public.strider_post_comments where id = p_id and post_id = p_post
  ) then
    raise exception 'Comment unavailable';
  end if;

  return jsonb_build_object(
    'comments', (
      select count(*) from public.strider_post_comments c
      where c.post_id = p_post and not public.strider_is_blocked(author, c.user_id)
    ),
    'comments_preview', public.strider_comment_preview(p_post)
  );
end;
$$;

revoke all on function public.strider_delete_comment(uuid, uuid, uuid) from public, anon;
grant execute on function public.strider_delete_comment(uuid, uuid, uuid) to authenticated;
notify pgrst, 'reload schema';

commit;

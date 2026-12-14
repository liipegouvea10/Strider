begin;

insert into auth.users (id, email, email_confirmed_at) values
  ('f6c00000-1111-4111-8111-000000000001', 'feed-delete-a@example.invalid', now()),
  ('f6c00000-1111-4111-8111-000000000002', 'feed-delete-b@example.invalid', now());
insert into public.strider_profiles (user_id, nome) values
  ('f6c00000-1111-4111-8111-000000000001', 'Autora da publicação'),
  ('f6c00000-1111-4111-8111-000000000002', 'Autor do comentário');
insert into public.strider_posts (id, user_id, caption, visibility, post_type) values
  ('f6c00000-1111-4111-8111-000000000003', 'f6c00000-1111-4111-8111-000000000001', 'Post', 'public', 'social');
insert into public.strider_post_comments (id, post_id, user_id, body, created_at) values
  ('f6c00000-1111-4111-8111-000000000004', 'f6c00000-1111-4111-8111-000000000003', 'f6c00000-1111-4111-8111-000000000001', 'Mantido', now() - interval '1 minute'),
  ('f6c00000-1111-4111-8111-000000000005', 'f6c00000-1111-4111-8111-000000000003', 'f6c00000-1111-4111-8111-000000000002', 'Apagado', now());

set local role authenticated;

do $$
declare
  post_author uuid := 'f6c00000-1111-4111-8111-000000000001';
  comment_author uuid := 'f6c00000-1111-4111-8111-000000000002';
  post_id uuid := 'f6c00000-1111-4111-8111-000000000003';
  comment_id uuid := 'f6c00000-1111-4111-8111-000000000005';
  state jsonb;
begin
  if has_function_privilege('anon', 'public.strider_delete_comment(uuid,uuid,uuid)', 'EXECUTE')
     or has_table_privilege('authenticated', 'public.strider_post_comments', 'DELETE') then
    raise exception 'Unrestricted comment deletion';
  end if;

  perform set_config('request.jwt.claim.sub', post_author::text, true);
  begin
    perform public.strider_delete_comment(post_author, post_id, comment_id);
    raise exception 'Post author deleted another user comment';
  exception when raise_exception then
    if sqlerrm <> 'Comment unavailable' then raise; end if;
  end;
  begin
    perform public.strider_delete_comment(comment_author, post_id, comment_id);
    raise exception 'Caller impersonated comment author';
  exception when raise_exception then
    if sqlerrm <> 'Post unavailable' then raise; end if;
  end;

  perform set_config('request.jwt.claim.sub', comment_author::text, true);
  state := public.strider_delete_comment(comment_author, post_id, comment_id);
  if (state->>'comments')::int is distinct from 1
     or state->'comments_preview'->0->>'body' is distinct from 'Mantido' then
    raise exception 'Comment count or preview was not updated';
  end if;
  if public.strider_delete_comment(comment_author, post_id, comment_id) is distinct from state then
    raise exception 'Retry changed the result';
  end if;
end;
$$;

reset role;
rollback;

begin;

create table public.strider_community_reports (
  id uuid primary key default gen_random_uuid(),
  reporter uuid not null references public.strider_profiles(user_id) on delete cascade,
  subject uuid not null references public.strider_profiles(user_id) on delete cascade,
  target_type text not null check (target_type in ('comment', 'clan_message', 'runner')),
  target_id uuid not null,
  reason text not null check (length(btrim(reason)) between 1 and 500),
  status text not null default 'pending' check (status in ('pending', 'resolved', 'dismissed')),
  created_at timestamptz not null default now(),
  unique (reporter, target_type, target_id)
);
create index strider_community_reports_reporter_date
  on public.strider_community_reports (reporter, created_at desc);
alter table public.strider_community_reports enable row level security;
revoke all on public.strider_community_reports from public, anon, authenticated;
grant select, update, delete on public.strider_community_reports to service_role;

create function public.strider_report_community(p_type text, p_id uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := auth.uid();
  reported uuid;
begin
  if not public.strider_account_active()
     or p_reason is null or length(btrim(p_reason)) not between 1 and 500 then
    raise exception 'Invalid report';
  end if;

  case p_type
    when 'comment' then
      select c.user_id into reported from public.strider_post_comments c
      where c.id = p_id and public.strider_can_view_post(c.post_id);
    when 'clan_message' then
      select m.sender_id into reported from public.strider_clan_messages m
      where m.id = p_id and m.kind = 'message' and public.strider_clan_member(m.clan_id);
    when 'runner' then
      select p.user_id into reported from public.strider_profiles p where p.user_id = p_id;
    else
      raise exception 'Invalid report';
  end case;

  if reported is null or reported = caller or public.strider_is_blocked(caller, reported) then
    raise exception 'Invalid report';
  end if;

  perform public.strider_ensure_profile();
  perform 1 from public.strider_profiles where user_id = caller for update;
  if (select count(*) from public.strider_community_reports
      where reporter = caller and created_at > now() - interval '1 day') >= 30 then
    raise exception 'Report limit reached';
  end if;

  insert into public.strider_community_reports (reporter, subject, target_type, target_id, reason)
  values (caller, reported, p_type, p_id, btrim(p_reason))
  on conflict (reporter, target_type, target_id) do nothing;
end;
$$;

revoke all on function public.strider_report_community(text, uuid, text) from public, anon;
grant execute on function public.strider_report_community(text, uuid, text) to authenticated;
notify pgrst, 'reload schema';
commit;

begin;
create table public.strider_hidden_runs(
 user_id uuid not null references public.strider_profiles(user_id) on delete cascade,
 run_id text not null,primary key(user_id,run_id));
alter table public.strider_hidden_runs enable row level security;
revoke all on public.strider_hidden_runs from public,anon,authenticated;
create function public.strider_hide_activity(p_run text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 if not exists(select from public.strider_runs where user_id=auth.uid() and id=p_run)
 and not exists(select from public.strider_activity_details where user_id=auth.uid() and run_id=p_run) then raise exception 'Activity unavailable';end if;
 insert into public.strider_hidden_runs values(auth.uid(),p_run) on conflict do nothing;
 delete from public.strider_posts where user_id=auth.uid() and (run_id=p_run or activity_id=p_run);
end;$$;
create function public.strider_hidden_activities() returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(run_id),'[]'::jsonb) from public.strider_hidden_runs where user_id=auth.uid() and public.strider_account_active();
$$;
revoke all on function public.strider_hide_activity(text),public.strider_hidden_activities() from public,anon;
grant execute on function public.strider_hide_activity(text),public.strider_hidden_activities() to authenticated;
notify pgrst,'reload schema';
commit;

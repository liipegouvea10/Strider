begin;
drop trigger strider_run_notification on public.strider_posts;
create trigger strider_run_notification after insert or update of visibility on public.strider_posts for each row execute function public.strider_social_event();
commit;

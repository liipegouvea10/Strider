begin;
create table public.strider_maintenance(id boolean primary key default true check(id),last_story_cleanup timestamptz not null default '1970-01-01');
insert into public.strider_maintenance(id) values(true);
alter table public.strider_maintenance enable row level security;
revoke all on public.strider_maintenance from public,anon,authenticated;
create function public.strider_claim_story_cleanup() returns boolean language plpgsql security definer set search_path='' as $$
begin
 update public.strider_maintenance set last_story_cleanup=clock_timestamp() where id and last_story_cleanup<clock_timestamp()-interval '45 seconds';
 return found;
end; $$;
create function public.strider_expired_story_paths() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(x.path),'[]'::jsonb) from(select path from public.strider_media where kind='story' and expires_at<=now() order by expires_at limit 100)x;
$$;
revoke all on function public.strider_claim_story_cleanup(),public.strider_expired_story_paths() from public,anon,authenticated;
grant execute on function public.strider_claim_story_cleanup(),public.strider_expired_story_paths() to service_role;
grant select,delete on public.strider_media to service_role;
create extension if not exists pg_net;
select cron.schedule('strider-cleanup-stories','* * * * *',$job$
 select net.http_post(url:='https://kmocmybjhlcqxwujfbsq.supabase.co/functions/v1/strider-public/cleanup',headers:='{"Content-Type":"application/json","apikey":"sb_publishable_gsfObncawnN8hiJEf6hwqQ_MkAxUahN"}'::jsonb,body:='{}'::jsonb);
$job$);
notify pgrst,'reload schema';
commit;

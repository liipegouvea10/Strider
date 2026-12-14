begin;
create table public.strider_watch_devices(
 user_id uuid not null references public.strider_profiles(user_id) on delete cascade,device_id uuid not null,
 platform text not null check(platform in('wearos','watchos')),public_key text not null check(length(public_key) between 80 and 1024),
 created_at timestamptz not null default now(),revoked_at timestamptz,primary key(user_id,device_id)
);
create table public.strider_watch_receipts(
 user_id uuid not null,run_id text not null,device_id uuid not null,digest text not null check(digest~'^[a-f0-9]{64}$'),telemetry jsonb not null,
 imported_at timestamptz not null default now(),primary key(user_id,run_id),
 foreign key(user_id,device_id) references public.strider_watch_devices(user_id,device_id) on delete cascade
);
alter table public.strider_watch_devices enable row level security;
alter table public.strider_watch_receipts enable row level security;
revoke all on public.strider_watch_devices,public.strider_watch_receipts from public,anon,authenticated;
grant select on public.strider_watch_devices,public.strider_watch_receipts to authenticated;
create policy watch_device_owner on public.strider_watch_devices for select to authenticated using(user_id=auth.uid());
create policy watch_receipt_owner on public.strider_watch_receipts for select to authenticated using(user_id=auth.uid());
alter table public.strider_runs add column watch_platform text check(watch_platform in('wearos','watchos'));
alter table public.strider_runs add column watch_device_id uuid;
create function public.strider_import_watch_run(p_user uuid,p_device uuid,p_platform text,p_public_key text,p_run text,p_digest text,p_data jsonb)
returns void language plpgsql security definer set search_path='' as $$
declare d public.strider_watch_devices;receipt public.strider_watch_receipts;begin
 if p_platform not in('wearos','watchos') or p_digest !~ '^[a-f0-9]{64}$' or p_user is null or p_device is null or p_run is null then raise exception 'Invalid watch envelope';end if;
 perform set_config('request.jwt.claim.sub',p_user::text,true);
 perform public.strider_ensure_profile();
 if not public.strider_account_active() then raise exception 'Account unavailable';end if;
 perform 1 from public.strider_profiles where user_id=p_user for update;
 select * into receipt from public.strider_watch_receipts where user_id=p_user and run_id=p_run;
 if found then if receipt.digest<>p_digest or receipt.device_id<>p_device then raise exception 'Conflicting watch import';end if;return;end if;
 if exists(select from public.strider_runs where user_id=p_user and id=p_run) then raise exception 'Run identifier already used';end if;
 select * into d from public.strider_watch_devices where user_id=p_user and device_id=p_device for update;
 if found then
  if d.revoked_at is not null or d.public_key<>p_public_key or d.platform<>p_platform then raise exception 'Watch key rejected';end if;
 else
  insert into public.strider_watch_devices(user_id,device_id,platform,public_key) values(p_user,p_device,p_platform,p_public_key);
 end if;
 perform public.strider_submit_run_v3(p_user,p_run,(p_data->>'recorded_at')::timestamptz,(p_data->>'km')::numeric,(p_data->>'seconds')::integer,p_data->'route',false,(p_data->>'offset_minutes')::integer,(p_data->>'started_at')::timestamptz);
 perform public.strider_save_activity_details(p_user,p_run,jsonb_build_object('details',p_data->'details','km',p_data->'km','seconds',p_data->'seconds','route',p_data->'route','recorded_at',p_data->'recorded_at'));
 insert into public.strider_watch_receipts(user_id,run_id,device_id,digest,telemetry) values(p_user,p_run,p_device,p_digest,p_data->'telemetry');
 update public.strider_runs set watch_platform=p_platform,watch_device_id=p_device where user_id=p_user and id=p_run;
end $$;
revoke all on function public.strider_import_watch_run(uuid,uuid,text,text,text,text,jsonb) from public,anon,authenticated;
grant execute on function public.strider_import_watch_run(uuid,uuid,text,text,text,text,jsonb) to service_role;
create function public.strider_revoke_watch(p_device uuid) returns void language plpgsql security definer set search_path='' as $$begin
 update public.strider_watch_devices set revoked_at=now() where user_id=auth.uid() and device_id=p_device;
end $$;
revoke all on function public.strider_revoke_watch(uuid) from public,anon;
grant execute on function public.strider_revoke_watch(uuid) to authenticated;
create function public.strider_watch_source(p_user uuid,p_run text) returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('kind','paired_watch','platform',r.watch_platform) from public.strider_runs r join public.strider_watch_receipts w on w.user_id=r.user_id and w.run_id=r.id where r.user_id=p_user and r.id=p_run;
$$;
revoke all on function public.strider_watch_source(uuid,text) from public,anon,authenticated;
do $$declare s text;patched text;begin
 s:=pg_get_functiondef('public.strider_feed(text,text,jsonb)'::regprocedure);
 patched:=replace(s,'details as(select ', 'details as(select public.strider_watch_source(p.user_id,coalesce(p.run_id,p.activity_id)) device_source,');
 if s=patched then raise exception 'Unexpected feed structure';end if;execute patched;
 s:=pg_get_functiondef('public.strider_post_detail(uuid)'::regprocedure);
 patched:=replace(s,'''id'',p.id,','''device_source'',public.strider_watch_source(p.user_id,coalesce(p.run_id,p.activity_id)),''id'',p.id,');
 if s=patched then raise exception 'Unexpected detail structure';end if;execute patched;
 s:=pg_get_functiondef('public.strider_public_runs(uuid,integer)'::regprocedure);
 patched:=replace(s,'select p.id,p.caption,p.created_at,','select public.strider_watch_source(p.user_id,coalesce(p.run_id,p.activity_id)) device_source,p.id,p.caption,p.created_at,');
 if s=patched then raise exception 'Unexpected public activity structure';end if;execute patched;
end $$;
-- Keep a receipt tombstone after deletion to prevent replaying a deleted run for rewards.
create function public.strider_watch_deleted_run() returns trigger language plpgsql security definer set search_path='' as $$begin
 update public.strider_watch_receipts set telemetry='{}'::jsonb where user_id=old.user_id and run_id=old.id;
 return old;
end $$;
revoke all on function public.strider_watch_deleted_run() from public,anon,authenticated;
create trigger strider_watch_delete_telemetry after delete on public.strider_runs for each row execute function public.strider_watch_deleted_run();
notify pgrst,'reload schema';
commit;

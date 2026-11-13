begin;
create table public.strider_media (
 path text primary key, owner_id uuid not null references auth.users(id) on delete cascade,
 kind text not null check(kind in ('avatar','clan','story')),
 created_at timestamptz not null default now(), expires_at timestamptz,
 check(split_part(path,'/',1)=owner_id::text),
 check(kind <> 'story' or expires_at is not null)
);
alter table public.strider_media enable row level security;
revoke all on public.strider_media from public,anon,authenticated;
grant select on public.strider_media to authenticated;
create policy strider_media_read on public.strider_media for select to authenticated using(kind<>'story' or expires_at>now());
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('strider-media','strider-media',false,5242880,array['image/png','image/jpeg']) on conflict(id) do nothing;
create policy strider_media_upload on storage.objects for insert to authenticated with check(bucket_id='strider-media' and (storage.foldername(name))[1]=auth.uid()::text);
create policy strider_media_download on storage.objects for select to authenticated using(bucket_id='strider-media' and exists(select 1 from public.strider_media m where m.path=name and (m.kind<>'story' or m.expires_at>now())));

create function public.strider_register_media(p_path text,p_kind text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or p_kind not in ('avatar','clan','story') or split_part(p_path,'/',1)<>auth.uid()::text then raise exception 'Invalid media'; end if;
 if not exists(select 1 from storage.objects where bucket_id='strider-media' and name=p_path) then raise exception 'Upload missing'; end if;
 insert into public.strider_media(path,owner_id,kind,expires_at) values(p_path,auth.uid(),p_kind,case when p_kind='story' then now()+interval '24 hours' else null end);
end; $$;
-- Impede usar a foto privada de outro usuário como avatar.
create function public.strider_validate_avatar() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.avatar like 'photo:%' and not exists(select 1 from public.strider_media where path=substr(new.avatar,7) and owner_id=new.user_id and kind='avatar') then raise exception 'Invalid profile' using errcode='22023'; end if;
 return new;
end; $$;
create trigger strider_avatar_check before update of avatar on public.strider_profiles for each row execute function public.strider_validate_avatar();

create table public.strider_clans (
 id uuid primary key default gen_random_uuid(),owner_id uuid not null references public.strider_profiles(user_id),
 name text not null check(length(btrim(name)) between 3 and 40),photo_path text references public.strider_media(path),
 frame text not null default 'Neon' check(frame in ('Neon','Cyber','Ouro')),created_at timestamptz not null default now()
);
create table public.strider_clan_members (
 clan_id uuid not null references public.strider_clans(id) on delete cascade,
 user_id uuid not null references public.strider_profiles(user_id),role text not null default 'member' check(role in ('member','manager')),
 joined_at timestamptz not null default now(),primary key(clan_id,user_id)
);
create function public.strider_clan_manager(p_clan uuid) returns boolean language sql stable security definer set search_path='' as $$
 select auth.uid() is not null and exists(select 1 from public.strider_clans c where c.id=p_clan and (c.owner_id=auth.uid() or exists(select 1 from public.strider_clan_members m where m.clan_id=c.id and m.user_id=auth.uid() and m.role='manager')));
$$;
alter table public.strider_clans enable row level security;
alter table public.strider_clan_members enable row level security;
revoke all on public.strider_clans,public.strider_clan_members from public,anon,authenticated;
grant select on public.strider_clans,public.strider_clan_members to authenticated;
create policy strider_clans_read on public.strider_clans for select to authenticated using(true);
create policy strider_clan_members_read on public.strider_clan_members for select to authenticated using(true);

create function public.strider_save_clan(p_name text,p_photo text,p_frame text,p_id uuid default null) returns uuid
language plpgsql security definer set search_path='' as $$
declare v_id uuid;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 perform public.strider_ensure_profile();
 if p_photo is not null and not exists(select 1 from public.strider_media where path=p_photo and owner_id=auth.uid() and kind='clan') then raise exception 'Invalid photo'; end if;
 if p_id is null or not exists(select 1 from public.strider_clans where id=p_id) then
  insert into public.strider_clans(id,owner_id,name,photo_path,frame) values(coalesce(p_id,gen_random_uuid()),auth.uid(),btrim(p_name),p_photo,p_frame) returning id into v_id;
  insert into public.strider_clan_members(clan_id,user_id) values(v_id,auth.uid());
 else
  perform 1 from public.strider_clans where id=p_id for update;
  if not public.strider_clan_manager(p_id) then raise exception 'Manager required'; end if;
  update public.strider_clans set name=btrim(p_name),photo_path=coalesce(p_photo,photo_path),frame=p_frame where id=p_id returning id into v_id;
 end if;
 return v_id;
end; $$;
create function public.strider_join_clan(p_clan uuid) returns void language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 perform public.strider_ensure_profile();
 perform 1 from public.strider_clans where id=p_clan for update;
 if not found then raise exception 'Clan missing'; end if;
 insert into public.strider_clan_members(clan_id,user_id) values(p_clan,auth.uid()) on conflict do nothing;
end; $$;
create function public.strider_manage_member(p_clan uuid,p_user uuid,p_action text) returns void
language plpgsql security definer set search_path='' as $$
declare v_owner uuid; v_count int;
begin
 select owner_id into v_owner from public.strider_clans where id=p_clan for update;
 if v_owner is null or auth.uid() is distinct from v_owner then raise exception 'Owner required'; end if;
 if p_user=v_owner then raise exception 'Owner cannot be changed here'; end if;
 if p_action='promote' then
  select count(*) into v_count from public.strider_clan_members where clan_id=p_clan and role='manager' and user_id<>p_user;
  if v_count>=3 then raise exception 'Maximum three managers'; end if;
  update public.strider_clan_members set role='manager' where clan_id=p_clan and user_id=p_user;
 elsif p_action='demote' then update public.strider_clan_members set role='member' where clan_id=p_clan and user_id=p_user;
 elsif p_action='remove' then delete from public.strider_clan_members where clan_id=p_clan and user_id=p_user;
 else raise exception 'Invalid action'; end if;
end; $$;
create function public.strider_period_start(p_period text) returns timestamptz language sql stable set search_path='' as $$
 select case p_period when 'day' then date_trunc('day',now() at time zone 'America/Sao_Paulo') at time zone 'America/Sao_Paulo'
 when 'week' then date_trunc('week',now() at time zone 'America/Sao_Paulo') at time zone 'America/Sao_Paulo'
 when 'month' then date_trunc('month',now() at time zone 'America/Sao_Paulo') at time zone 'America/Sao_Paulo' else '1970-01-01'::timestamptz end;
$$;
create function public.strider_clan_ranking(p_clan uuid,p_period text default 'week') returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(x order by x.km desc,x.name),'[]'::jsonb) from (
 select m.user_id,p.nome as name,p.avatar,case when c.owner_id=m.user_id then 'owner' else m.role end as role,
 coalesce(sum(r.distancia_km),0) as km,count(r.id) as runs,coalesce(sum(r.segundos_totais),0) as seconds,
 case when sum(r.distancia_km)>0 then sum(r.segundos_totais)/sum(r.distancia_km) else null end as pace,
 exists(select 1 from public.strider_media s where s.owner_id=m.user_id and s.kind='story' and s.expires_at>now()) as has_story
 from public.strider_clan_members m join public.strider_clans c on c.id=m.clan_id join public.strider_profiles p on p.user_id=m.user_id
 left join public.strider_runs r on r.user_id=m.user_id and r.recorded_at>=public.strider_period_start(p_period) and r.recorded_at<=now()
 where m.clan_id=p_clan and auth.uid() is not null group by m.user_id,p.nome,p.avatar,c.owner_id,m.role
 ) x;
$$;

create table public.strider_duels (
 id uuid primary key default gen_random_uuid(),creator_id uuid not null references public.strider_profiles(user_id),opponent_id uuid references public.strider_profiles(user_id),
 creator_clan uuid references public.strider_clans(id),opponent_clan uuid references public.strider_clans(id),
 stake integer not null check(stake between 0 and 10000),period text not null check(period in ('day','weekend','week')),
 status text not null default 'open' check(status in ('open','active','finished','draw','cancelled')),
 starts_at timestamptz not null,ends_at timestamptz not null,accepted_at timestamptz,winner_side integer,
 creator_km numeric not null default 0,opponent_km numeric not null default 0,created_at timestamptz not null default now(),check(ends_at>starts_at)
);
create table public.strider_duel_roster (
 duel_id uuid not null references public.strider_duels(id),user_id uuid not null references public.strider_profiles(user_id),side integer not null check(side in (0,1)),primary key(duel_id,user_id)
);
create table public.strider_arena_ledger (
 id bigint generated always as identity primary key,user_id uuid not null references public.strider_profiles(user_id),duel_id uuid not null references public.strider_duels(id),
 kind text not null check(kind in ('escrow','refund','win')),amount integer not null,created_at timestamptz not null default now(),unique(user_id,duel_id,kind)
);
alter table public.strider_duels enable row level security;
alter table public.strider_duel_roster enable row level security;
alter table public.strider_arena_ledger enable row level security;
revoke all on public.strider_duels,public.strider_duel_roster,public.strider_arena_ledger from public,anon,authenticated;
grant select on public.strider_duels,public.strider_duel_roster,public.strider_arena_ledger to authenticated;
create policy strider_duels_read on public.strider_duels for select to authenticated using(true);
create policy strider_roster_read on public.strider_duel_roster for select to authenticated using(true);
create policy strider_arena_wallet_read on public.strider_arena_ledger for select to authenticated using(user_id=auth.uid());
create function public.strider_create_duel(p_period text,p_stake integer,p_clan uuid default null,p_id uuid default gen_random_uuid()) returns uuid
language plpgsql security definer set search_path='' as $$
declare v_balance bigint; v_start timestamptz; v_end timestamptz; v_day timestamp; v_dow integer; v_existing public.strider_duels;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 perform public.strider_ensure_profile();
 if p_clan is not null and not public.strider_clan_manager(p_clan) then raise exception 'Manager required'; end if;
 select moedas into v_balance from public.strider_profiles where user_id=auth.uid() for update;
 select * into v_existing from public.strider_duels where id=p_id;
 if found then
  if v_existing.creator_id<>auth.uid() or v_existing.stake<>p_stake or v_existing.period<>p_period or v_existing.creator_clan is distinct from p_clan then raise exception 'Conflicting duel'; end if;
  return p_id;
 end if;
 if p_stake is null or p_stake<0 or p_stake>10000 or v_balance<p_stake then raise exception 'Insufficient coins'; end if;
 v_day:=date_trunc('day',now() at time zone 'America/Sao_Paulo'); v_dow:=extract(isodow from v_day);
 if p_period='day' then v_start:=now(); v_end:=(v_day+interval '1 day') at time zone 'America/Sao_Paulo';
 elsif p_period='weekend' then
  v_start:=case when v_dow>=6 then now() else (v_day+(6-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo' end;
  v_end:=(v_day+(8-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo';
 elsif p_period='week' then
  if v_dow<=5 then v_start:=now(); v_end:=(v_day+(6-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo';
  else v_start:=(v_day+(8-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo'; v_end:=(v_day+(13-v_dow)*interval '1 day') at time zone 'America/Sao_Paulo'; end if;
 else raise exception 'Invalid period'; end if;
 insert into public.strider_duels(id,creator_id,creator_clan,stake,period,starts_at,ends_at) values(p_id,auth.uid(),p_clan,p_stake,p_period,v_start,v_end);
 update public.strider_profiles set moedas=moedas-p_stake where user_id=auth.uid();
 insert into public.strider_arena_ledger(user_id,duel_id,kind,amount) values(auth.uid(),p_id,'escrow',-p_stake);
 return p_id;
end; $$;
create function public.strider_accept_duel(p_duel uuid,p_clan uuid default null) returns void
language plpgsql security definer set search_path='' as $$
declare d public.strider_duels; v_balance bigint;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 perform public.strider_ensure_profile();
 select * into d from public.strider_duels where id=p_duel for update;
 if not found then raise exception 'Duel missing'; end if;
 if d.status='active' and d.opponent_id=auth.uid() and d.opponent_clan is not distinct from p_clan then return; end if;
 if d.status<>'open' or d.ends_at<=now() then raise exception 'Duel already taken or closed'; end if;
 if d.creator_id=auth.uid() then raise exception 'Cannot accept your own duel'; end if;
 if (d.creator_clan is null)<>(p_clan is null) then raise exception 'Clan mode mismatch'; end if;
 if p_clan is not null then
  perform 1 from public.strider_clans where id in (d.creator_clan,p_clan) order by id for update;
  if p_clan=d.creator_clan or not public.strider_clan_manager(p_clan) then raise exception 'Invalid clan'; end if;
  if exists(select 1 from public.strider_clan_members a join public.strider_clan_members b using(user_id) where a.clan_id=d.creator_clan and b.clan_id=p_clan) then raise exception 'Clans share members'; end if;
 end if;
 select moedas into v_balance from public.strider_profiles where user_id=auth.uid() for update;
 if v_balance<d.stake then raise exception 'Insufficient coins'; end if;
 if p_clan is null then
  insert into public.strider_duel_roster values(p_duel,d.creator_id,0),(p_duel,auth.uid(),1);
 else
  insert into public.strider_duel_roster select p_duel,user_id,0 from public.strider_clan_members where clan_id=d.creator_clan;
  insert into public.strider_duel_roster select p_duel,user_id,1 from public.strider_clan_members where clan_id=p_clan;
 end if;
 update public.strider_profiles set moedas=moedas-d.stake where user_id=auth.uid();
 insert into public.strider_arena_ledger(user_id,duel_id,kind,amount) values(auth.uid(),p_duel,'escrow',-d.stake);
 update public.strider_duels set opponent_id=auth.uid(),opponent_clan=p_clan,status='active',accepted_at=now(),starts_at=greatest(starts_at,now()) where id=p_duel;
end; $$;
create function public.strider_cancel_duel(p_duel uuid) returns void language plpgsql security definer set search_path='' as $$
declare d public.strider_duels;
begin
 select * into d from public.strider_duels where id=p_duel for update;
 if found and d.creator_id=auth.uid() and d.status='cancelled' then return; end if;
 if not found or d.creator_id is distinct from auth.uid() or d.status<>'open' then raise exception 'Cannot cancel duel'; end if;
 update public.strider_profiles set moedas=moedas+d.stake where user_id=d.creator_id;
 insert into public.strider_arena_ledger(user_id,duel_id,kind,amount) values(d.creator_id,p_duel,'refund',d.stake);
 update public.strider_duels set status='cancelled' where id=p_duel;
end; $$;
create function public.strider_duel_distance(p_duel uuid,p_side integer) returns numeric language sql stable security definer set search_path='' as $$
 select coalesce(sum(r.distancia_km),0) from public.strider_duels d join public.strider_duel_roster m on m.duel_id=d.id and m.side=p_side
 join public.strider_runs r on r.user_id=m.user_id and r.recorded_at>=d.starts_at and r.recorded_at<d.ends_at and r.created_at<=d.ends_at where d.id=p_duel;
$$;
create function public.strider_settle_duels() returns integer language plpgsql security definer set search_path='' as $$
declare d public.strider_duels; a numeric; b numeric; w uuid; v_count integer:=0;
begin
 for d in select * from public.strider_duels where status in ('open','active') and ends_at<=now() for update skip locked loop
  perform 1 from public.strider_profiles where user_id in (d.creator_id,d.opponent_id) order by user_id for update;
  if d.status='open' then
   update public.strider_profiles set moedas=moedas+d.stake where user_id=d.creator_id;
   insert into public.strider_arena_ledger(user_id,duel_id,kind,amount) values(d.creator_id,d.id,'refund',d.stake);
   update public.strider_duels set status='cancelled' where id=d.id;
  else
   a:=public.strider_duel_distance(d.id,0); b:=public.strider_duel_distance(d.id,1);
   if a=b then
    update public.strider_profiles set moedas=moedas+d.stake where user_id in (d.creator_id,d.opponent_id);
    insert into public.strider_arena_ledger(user_id,duel_id,kind,amount) values(d.creator_id,d.id,'refund',d.stake),(d.opponent_id,d.id,'refund',d.stake);
   else
    w:=case when a>b then d.creator_id else d.opponent_id end;
    update public.strider_profiles set moedas=moedas+2*d.stake where user_id=w;
    insert into public.strider_arena_ledger(user_id,duel_id,kind,amount) values(w,d.id,'win',2*d.stake);
   end if;
   update public.strider_duels set status=case when a=b then 'draw' else 'finished' end,winner_side=case when a=b then null when a>b then 0 else 1 end,creator_km=a,opponent_km=b where id=d.id;
  end if;
  v_count:=v_count+1;
 end loop;
 return v_count;
end; $$;
create function public.strider_duel_list(p_id uuid default null) returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(x order by x.created_at desc),'[]'::jsonb) from (
 select d.*,coalesce(c.name,p.nome) as creator_name,coalesce(c2.name,p2.nome,'Vaga aberta') as opponent_name,
 case when d.status='active' then public.strider_duel_distance(d.id,0) else d.creator_km end as score_a,
 case when d.status='active' then public.strider_duel_distance(d.id,1) else d.opponent_km end as score_b
 from public.strider_duels d join public.strider_profiles p on p.user_id=d.creator_id
 left join public.strider_profiles p2 on p2.user_id=d.opponent_id left join public.strider_clans c on c.id=d.creator_clan left join public.strider_clans c2 on c2.id=d.opponent_clan
 where auth.uid() is not null and (p_id is null or d.id=p_id) order by d.created_at desc limit 100
 ) x;
$$;
create function public.strider_hub() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('server_now',now(),'clans',coalesce((select jsonb_agg(x order by x.created_at desc) from(
 select c.*,p.nome as owner_name,(select count(*) from public.strider_clan_members m where m.clan_id=c.id) as members,
 exists(select 1 from public.strider_clan_members m where m.clan_id=c.id and m.user_id=auth.uid()) as joined,
 public.strider_clan_manager(c.id) as can_manage from public.strider_clans c join public.strider_profiles p on p.user_id=c.owner_id where auth.uid() is not null limit 100)x),'[]'::jsonb),
 'stories',coalesce((select jsonb_agg(x order by x.created_at desc) from(select m.*,p.nome as name,p.avatar from public.strider_media m join public.strider_profiles p on p.user_id=m.owner_id where auth.uid() is not null and m.kind='story' and m.expires_at>now() order by m.created_at desc limit 100)x),'[]'::jsonb));
$$;
-- Funções expostas: cada escrita verifica auth.uid(); auxiliares e liquidação só no servidor.
do $$ declare f record; begin
 for f in select p.oid::regprocedure as signature from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname in (
 'strider_register_media','strider_validate_avatar','strider_clan_manager','strider_save_clan','strider_join_clan','strider_manage_member','strider_period_start','strider_clan_ranking','strider_create_duel','strider_accept_duel','strider_cancel_duel','strider_duel_distance','strider_settle_duels','strider_duel_list','strider_hub') loop
 execute format('revoke all on function %s from public,anon,authenticated',f.signature);
 end loop;
end; $$;
grant execute on function public.strider_register_media(text,text),public.strider_clan_manager(uuid),public.strider_save_clan(text,text,text,uuid),public.strider_join_clan(uuid),public.strider_manage_member(uuid,uuid,text),public.strider_clan_ranking(uuid,text),public.strider_create_duel(text,integer,uuid,uuid),public.strider_accept_duel(uuid,uuid),public.strider_cancel_duel(uuid),public.strider_duel_list(uuid),public.strider_hub() to authenticated;
create extension if not exists pg_cron;
select cron.schedule('strider-settle-duels','* * * * *','select public.strider_settle_duels()');
notify pgrst,'reload schema';
commit;

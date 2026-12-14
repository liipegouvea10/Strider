begin;

create function public.strider_clan_member(p_clan uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select public.strider_account_active() and exists(select from public.strider_clan_members
 where clan_id=p_clan and user_id=auth.uid());
$$;
revoke all on function public.strider_clan_member(uuid) from public,anon;
grant execute on function public.strider_clan_member(uuid) to authenticated;

create table public.strider_clan_messages (
 id uuid primary key default gen_random_uuid(),
 clan_id uuid not null references public.strider_clans(id) on delete cascade,
 sender_id uuid not null references public.strider_profiles(user_id) on delete cascade,
 kind text not null default 'message' check(kind in('message','member_joined','invite_accepted','run_finished','duel_started')),
 body text not null check(length(btrim(body)) between 1 and 2000),
 km numeric, opponent_id uuid references public.strider_profiles(user_id) on delete cascade,
 duel_id uuid references public.strider_duels(id) on delete cascade,
 run_id text, source_key text, created_at timestamptz not null default now(),
 unique(clan_id,source_key),
 foreign key(sender_id,run_id) references public.strider_runs(user_id,id) on delete cascade
);
create index strider_clan_messages_page on public.strider_clan_messages(clan_id,created_at desc,id desc);
alter table public.strider_clan_messages enable row level security;
revoke all on public.strider_clan_messages from public,anon,authenticated;
grant select on public.strider_clan_messages to authenticated;
create policy strider_clan_messages_read on public.strider_clan_messages for select to authenticated
 using(public.strider_clan_member(clan_id) and not public.strider_is_blocked(auth.uid(),sender_id));

create function public.strider_clan_stats(p_clan uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare result jsonb;begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 if not exists(select from public.strider_clans where id=p_clan) then raise exception 'Clan missing';end if;
 select jsonb_build_object('km_total',coalesce(sum(r.distancia_km),0),'runs',count(r.id),
 'seconds',coalesce(sum(r.segundos_totais),0),
 'pace',sum(r.segundos_totais)/nullif(sum(r.distancia_km),0),
 'best_pace',min(r.segundos_totais/nullif(r.distancia_km,0)),
 'km_per_run',coalesce(sum(r.distancia_km)/nullif(count(r.id),0),0),
 'km_per_member',coalesce(sum(r.distancia_km)/nullif(count(distinct m.user_id),0),0))
 into result from public.strider_clan_members m left join public.strider_runs r
 on r.user_id=m.user_id and r.recorded_at<=now() where m.clan_id=p_clan;
 return result;
end $$;

create function public.strider_clan_chat(p_clan uuid,p_before timestamptz default null,p_before_id uuid default null) returns jsonb
language plpgsql stable security definer set search_path='' as $$begin
 if not public.strider_clan_member(p_clan) then raise exception 'Clan member required';end if;
 return jsonb_build_object('items',coalesce((select jsonb_agg(to_jsonb(x) order by created_at,id) from (
 select m.*,p.nome name,p.avatar,p.moldura_equipada frame,p.prestige,op.nome opponent_name
 from public.strider_clan_messages m join public.strider_profiles p on p.user_id=m.sender_id
 left join public.strider_profiles op on op.user_id=m.opponent_id
 where m.clan_id=p_clan and not public.strider_is_blocked(auth.uid(),m.sender_id)
 and (p_before is null or (m.created_at,m.id)<(p_before,coalesce(p_before_id,'ffffffff-ffff-ffff-ffff-ffffffffffff'::uuid)))
 order by m.created_at desc,m.id desc limit 50)x),'[]'));
end $$;

create function public.strider_clan_send_message(p_clan uuid,p_body text,p_id uuid) returns void
language plpgsql security definer set search_path='' as $$
declare existing public.strider_clan_messages;begin
 -- Serialize with membership removal and with this sender's other submissions.
 perform 1 from public.strider_clans where id=p_clan for share;
 perform 1 from public.strider_clan_members where clan_id=p_clan and user_id=auth.uid() for share;
 if not found or not public.strider_account_active() then raise exception 'Clan member required';end if;
 if p_id is null or p_body is null or length(btrim(p_body)) not between 1 and 2000 then raise exception 'Invalid message';end if;
 perform 1 from public.strider_profiles where user_id=auth.uid() for update;
 select * into existing from public.strider_clan_messages where id=p_id;
 if found then
  if existing.sender_id<>auth.uid() or existing.clan_id<>p_clan or existing.body<>btrim(p_body) or existing.kind<>'message' then raise exception 'Conflicting message';end if;
  return;
 end if;
 if (select count(*) from public.strider_clan_messages where sender_id=auth.uid() and kind='message' and created_at>now()-interval '1 minute')>=20 then raise exception 'Message rate limit';end if;
 insert into public.strider_clan_messages(id,clan_id,sender_id,body) values(p_id,p_clan,auth.uid(),btrim(p_body));
end $$;

create function public.strider_clan_center(p_clan uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$begin
 if not public.strider_clan_member(p_clan) then raise exception 'Clan member required';end if;
 return jsonb_build_object('can_review',exists(select from public.strider_clans where id=p_clan and owner_id=auth.uid()),
 'full',(select count(*)>=20 from public.strider_clan_members where clan_id=p_clan),
 'requests',coalesce((select jsonb_agg(to_jsonb(x) order by created_at desc) from(
 select r.*,p.nome name,p.avatar,p.moldura_equipada frame,p.prestige from public.strider_clan_requests r
 join public.strider_profiles p on p.user_id=r.user_id where r.clan_id=p_clan and r.status='pending')x),'[]'),
 'invites',coalesce((select jsonb_agg(to_jsonb(x) order by created_at desc) from(
 select i.*,p.nome name,p.avatar,p.moldura_equipada frame,p.prestige from public.strider_social_invites i
 join public.strider_profiles p on p.user_id=i.recipient where i.kind='clan' and i.target=p_clan)x),'[]'),
 'events',coalesce((select jsonb_agg(to_jsonb(x) order by created_at desc,id desc) from(
 select m.*,p.nome name,p.avatar,p.moldura_equipada frame,p.prestige,op.nome opponent_name
 from public.strider_clan_messages m join public.strider_profiles p on p.user_id=m.sender_id
 left join public.strider_profiles op on op.user_id=m.opponent_id
 where m.clan_id=p_clan and m.kind<>'message' and not public.strider_is_blocked(auth.uid(),m.sender_id)
 order by m.created_at desc,m.id desc limit 100)x),'[]'));
end $$;

create function public.strider_clan_challenge_check(p_clan uuid,p_target uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare lim int;used int;begin
 if not public.strider_clan_member(p_clan) or p_target=auth.uid() or not exists(select from public.strider_clan_members where clan_id=p_clan and user_id=p_target) or public.strider_is_blocked(auth.uid(),p_target) then raise exception 'Invalid runner';end if;
 select duel_limit into lim from public.strider_plan_catalog where id=public.strider_effective_plan(auth.uid());
 select count(*) into used from public.strider_duels where status in('open','active') and ends_at>now() and auth.uid() in(creator_id,opponent_id);
 return jsonb_build_object('allowed',used<coalesce(lim,0),'active',used,'limit',coalesce(lim,0));
end $$;

create function public.strider_clan_activity_event() returns trigger
language plpgsql security definer set search_path='' as $$begin
 if tg_table_name='strider_clan_members' then
  insert into public.strider_clan_messages(clan_id,sender_id,kind,body,source_key)
  values(new.clan_id,new.user_id,
   case when exists(select from public.strider_social_invites where kind='clan' and target=new.clan_id and recipient=new.user_id and status in('pending','accepted')) then 'invite_accepted' else 'member_joined' end,'Entrou no clã.', 'join:'||new.user_id||':'||new.joined_at);
 elsif tg_table_name='strider_runs' then
  insert into public.strider_clan_messages(clan_id,sender_id,kind,body,km,run_id,source_key)
  select m.clan_id,new.user_id,'run_finished','Concluiu uma corrida.',new.distancia_km,new.id,'run:'||new.user_id||':'||new.id
  from public.strider_clan_members m where m.user_id=new.user_id and new.recorded_at>=m.joined_at
  on conflict(clan_id,source_key) do nothing;
 elsif tg_table_name='strider_duels' then
  if new.status<>'active' or new.creator_clan is not null or new.opponent_clan is not null then return new;end if;
  if tg_op='UPDATE' then if old.status='active' then return new;end if;end if;
  insert into public.strider_clan_messages(clan_id,sender_id,opponent_id,kind,body,duel_id,source_key)
  select a.clan_id,new.creator_id,new.opponent_id,'duel_started','Iniciaram um duelo 1 × 1.',new.id,'duel:'||new.id
  from public.strider_clan_members a join public.strider_clan_members b on b.clan_id=a.clan_id
  where a.user_id=new.creator_id and b.user_id=new.opponent_id
  on conflict(clan_id,source_key) do nothing;
 end if;
 return new;
end $$;
revoke all on function public.strider_clan_activity_event() from public,anon,authenticated;
create trigger strider_clan_member_event after insert on public.strider_clan_members for each row execute function public.strider_clan_activity_event();
create trigger strider_clan_run_event after insert on public.strider_runs for each row execute function public.strider_clan_activity_event();
create trigger strider_clan_duel_event after insert or update of status on public.strider_duels for each row execute function public.strider_clan_activity_event();

-- Populate recent history from real timestamps, never from sample/mock content.
insert into public.strider_clan_messages(clan_id,sender_id,kind,body,source_key,created_at)
select m.clan_id,m.user_id,
 case when exists(select from public.strider_social_invites i where i.target=m.clan_id and i.kind='clan' and i.recipient=m.user_id and i.status='accepted') then 'invite_accepted' else 'member_joined' end,
 'Entrou no clã.','join:'||m.user_id||':'||m.joined_at,m.joined_at
from public.strider_clan_members m where m.joined_at>=now()-interval '30 days'
on conflict(clan_id,source_key) do nothing;
insert into public.strider_clan_messages(clan_id,sender_id,kind,body,km,run_id,source_key,created_at)
select m.clan_id,r.user_id,'run_finished','Concluiu uma corrida.',r.distancia_km,r.id,'run:'||r.user_id||':'||r.id,r.recorded_at
from public.strider_clan_members m join public.strider_runs r on r.user_id=m.user_id
where r.recorded_at>=greatest(m.joined_at,now()-interval '30 days') and r.recorded_at<=now()
on conflict(clan_id,source_key) do nothing;
insert into public.strider_clan_messages(clan_id,sender_id,opponent_id,kind,body,duel_id,source_key,created_at)
select a.clan_id,d.creator_id,d.opponent_id,'duel_started','Iniciaram um duelo 1 × 1.',d.id,'duel:'||d.id,d.accepted_at
from public.strider_duels d join public.strider_clan_members a on a.user_id=d.creator_id
join public.strider_clan_members b on b.clan_id=a.clan_id and b.user_id=d.opponent_id
where d.creator_clan is null and d.opponent_clan is null and d.status in('active','finished','draw')
and d.accepted_at>=greatest(a.joined_at,b.joined_at,now()-interval '30 days')
on conflict(clan_id,source_key) do nothing;

do $$declare f regprocedure;begin foreach f in array array[
 'public.strider_clan_stats(uuid)'::regprocedure,'public.strider_clan_chat(uuid,timestamptz,uuid)'::regprocedure,
 'public.strider_clan_send_message(uuid,text,uuid)'::regprocedure,'public.strider_clan_center(uuid)'::regprocedure,
 'public.strider_clan_challenge_check(uuid,uuid)'::regprocedure]loop
 execute format('revoke all on function %s from public,anon',f);
 execute format('grant execute on function %s to authenticated',f);
end loop;end $$;
alter publication supabase_realtime add table public.strider_clan_messages;
notify pgrst,'reload schema';
commit;

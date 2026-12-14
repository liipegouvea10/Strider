begin;
-- Apenas o trecho já compartilhável; início/fim continuam ocultos como no feed.
create function public.strider_public_route(p_route jsonb) returns jsonb language sql immutable set search_path='' as $$
 with raw as(select v,n,jsonb_array_length(p_route) total from jsonb_array_elements(p_route) with ordinality t(v,n))
 select coalesce(jsonb_agg(v order by n),'[]') from raw where jsonb_typeof(v->'lat')='number' and jsonb_typeof(v->'lng')='number'
 and n>greatest(1,total/10) and n<=total-greatest(1,total/10) and mod(n,greatest(1,ceil(total/100.0)::integer))=0;
$$;
revoke all on function public.strider_public_route(jsonb) from public,anon,authenticated;
create function public.strider_public_activity(p_post uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 select jsonb_build_object('id',p.id,'caption',p.caption,'created_at',p.created_at,'km',coalesce(r.distancia_km,a.km),'seconds',coalesce(r.segundos_totais,a.seconds),
 'splits',a.details->'splits','pace_series',a.details->'pace_series','kcal',a.details->'kcal',
 'media',coalesce(a.details->'media','[]'),'photo_path',p.photo_path,
 'route',case when p.share_route then public.strider_feed_route(coalesce(r.rota,a.route)) else '[]'::jsonb end,
 'rota',case when p.share_route then public.strider_public_route(coalesce(r.rota,a.route)) else '[]'::jsonb end)
 into result from public.strider_posts p left join public.strider_runs r on r.user_id=p.user_id and r.id=p.run_id
 left join public.strider_activity_details a on a.user_id=p.user_id and a.run_id=coalesce(p.run_id,p.activity_id)
 where p.id=p_post and public.strider_account_active() and public.strider_can_view_post(p.id);
 if result is null then raise exception 'Activity is private or unavailable';end if;return result;
end $$;
do $$declare d text;patched text;begin
 d:=pg_get_functiondef('public.strider_public_runs(uuid,integer)'::regprocedure);
 patched:=replace(d,'select p.id,p.caption,p.created_at,','select p.id,p.caption,p.created_at,case when p.share_route then public.strider_public_route(coalesce(r.rota,a.route)) else ''[]''::jsonb end rota,');
 if d=patched then raise exception 'Unexpected public history function';end if;execute patched;
end $$;
-- Hashes de contatos somente mediante adesão explícita; sem nomes, telefones ou e-mails em texto.
create table public.strider_contact_watches(user_id uuid references public.strider_profiles(user_id) on delete cascade,hash text not null check(hash ~ '^[a-f0-9]{64}$'),expires_at timestamptz not null,primary key(user_id,hash));
alter table public.strider_contact_watches enable row level security;
revoke all on public.strider_contact_watches from public,anon,authenticated;
create index strider_contact_watch_hash on public.strider_contact_watches(hash,expires_at);
create function public.strider_watch_contacts(p_hashes text[],p_replace boolean default false) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() or coalesce(cardinality(p_hashes),0)>200 or exists(select from unnest(p_hashes) h where h is null or h !~ '^[a-f0-9]{64}$') then raise exception 'Invalid contacts';end if;
 if p_replace then delete from public.strider_contact_watches where user_id=auth.uid();end if;
 delete from public.strider_contact_watches where expires_at<now();
 if (select count(*) from public.strider_contact_watches where user_id=auth.uid())+coalesce(cardinality(p_hashes),0)>5000 then raise exception 'Contact limit';end if;
 insert into public.strider_contact_watches select auth.uid(),h,now()+interval '90 days' from unnest(p_hashes) h on conflict(user_id,hash) do update set expires_at=excluded.expires_at;
end $$;
create function public.strider_contact_alerts_enabled() returns boolean language sql stable security definer set search_path='' as $$select public.strider_account_active() and exists(select from public.strider_contact_watches where user_id=auth.uid() and expires_at>now())$$;
create function public.strider_contact_join_event() returns trigger language plpgsql security definer set search_path='' as $$
declare h text;u uuid;
begin
 if tg_table_name='users' then u:=new.id;else u:=new.user_id;end if;
 if not exists(select from public.strider_contact_opt_in where user_id=u) then return new;end if;
 select encode(sha256(convert_to(lower(trim(email)),'UTF8')),'hex') into h from auth.users where id=u and email_confirmed_at is not null;
 if h is null then return new;end if;
 insert into public.strider_notifications(recipient,actor,kind,event_key)
 select user_id,u,'contact_joined',u::text from public.strider_contact_watches where hash=h and expires_at>now() and user_id<>u on conflict do nothing;
 return new;
end $$;
create trigger strider_contact_opt_notification after insert on public.strider_contact_opt_in for each row execute function public.strider_contact_join_event();
create trigger strider_contact_verified_notification after update of email_confirmed_at on auth.users for each row when(old.email_confirmed_at is null and new.email_confirmed_at is not null) execute function public.strider_contact_join_event();
create table public.strider_push_devices(
 token text primary key check(length(token) between 20 and 4096),user_id uuid not null references public.strider_profiles(user_id) on delete cascade,
 platform text not null check(platform in('android','ios')),updated_at timestamptz not null default now()
);
alter table public.strider_push_devices enable row level security;
revoke all on public.strider_push_devices from public,anon,authenticated;
create function public.strider_register_push(p_token text,p_platform text,p_enabled boolean default true) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 if not p_enabled then delete from public.strider_push_devices where token=p_token and user_id=auth.uid();return;end if;
 if p_token is null or length(p_token) not between 20 and 4096 or p_platform not in('android','ios') then raise exception 'Invalid device';end if;
 insert into public.strider_push_devices(token,user_id,platform) values(p_token,auth.uid(),p_platform) on conflict(token) do update set user_id=excluded.user_id,platform=excluded.platform,updated_at=now();
 delete from public.strider_push_devices where user_id=auth.uid() and token not in(select token from public.strider_push_devices where user_id=auth.uid() order by updated_at desc,token limit 5);
 update public.strider_push_outbox o set attempts=0,available_at=now(),locked_until=null from public.strider_notifications n where o.notification_id=n.id and n.recipient=auth.uid() and o.sent_at is null and (o.locked_until is null or o.locked_until<now()) and n.created_at>now()-interval '1 day';
end $$;
create table public.strider_push_outbox(
 notification_id uuid primary key references public.strider_notifications(id) on delete cascade,
 attempts int not null default 0,available_at timestamptz not null default now(),locked_until timestamptz,sent_at timestamptz,last_error text
);
alter table public.strider_push_outbox enable row level security;
revoke all on public.strider_push_outbox from public,anon,authenticated;
grant all on public.strider_push_devices,public.strider_push_outbox to service_role;
create function public.strider_enqueue_push() returns trigger language plpgsql security definer set search_path='' as $$begin
 if new.kind='duel_invite' then insert into public.strider_push_outbox(notification_id) values(new.id) on conflict do nothing;end if;return new;
end $$;
create trigger strider_push_queue after insert on public.strider_notifications for each row execute function public.strider_enqueue_push();
-- Lote com lease: evita envios concorrentes e conserva os erros para nova tentativa.
create function public.strider_claim_push() returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 with batch as(select notification_id from public.strider_push_outbox where sent_at is null and attempts<8 and available_at<=now() and (locked_until is null or locked_until<now()) order by available_at limit 5 for update skip locked),
 claimed as(update public.strider_push_outbox o set locked_until=now()+interval '2 minutes',attempts=attempts+1 from batch b where b.notification_id=o.notification_id returning o.notification_id)
 select coalesce(jsonb_agg(jsonb_build_object('id',n.id,'recipient',n.recipient,'actor_name',p.nome,'duel_id',n.duel_id,
 'tokens',coalesce((select jsonb_agg(d.token) from public.strider_push_devices d where d.user_id=n.recipient and d.updated_at>now()-interval '90 days'),'[]'))),'[]') into result
 from claimed c join public.strider_notifications n on n.id=c.notification_id left join public.strider_profiles p on p.user_id=n.actor
 join public.strider_duels duel on duel.id=n.duel_id where duel.status='open' and (duel.invitation_status='pending' or duel.invitation_status is null) and duel.ends_at>now();
 -- Convites encerrados deixam de ser entregues.
 update public.strider_push_outbox o set sent_at=now(),last_error='Invitation no longer pending' from public.strider_notifications n join public.strider_duels d on d.id=n.duel_id
 where o.notification_id=n.id and o.sent_at is null and (d.status<>'open' or d.invitation_status='declined' or d.ends_at<=now());
 return result;
end $$;
create function public.strider_finish_push(p_id uuid,p_error text default null) returns void language sql security definer set search_path='' as $$
 update public.strider_push_outbox set locked_until=null,sent_at=case when p_error is null then now() else null end,last_error=left(p_error,200),available_at=now()+interval '5 minutes' where notification_id=p_id;
$$;
do $$declare f regprocedure;begin
 foreach f in array array['public.strider_public_activity(uuid)'::regprocedure,'public.strider_watch_contacts(text[],boolean)'::regprocedure,'public.strider_contact_alerts_enabled()'::regprocedure,'public.strider_register_push(text,text,boolean)'::regprocedure] loop
 execute format('revoke all on function %s from public,anon',f);execute format('grant execute on function %s to authenticated',f);end loop;
end $$;
revoke all on function public.strider_contact_join_event(),public.strider_enqueue_push(),public.strider_claim_push(),public.strider_finish_push(uuid,text) from public,anon,authenticated;
grant execute on function public.strider_claim_push(),public.strider_finish_push(uuid,text) to service_role;
notify pgrst,'reload schema';
commit;

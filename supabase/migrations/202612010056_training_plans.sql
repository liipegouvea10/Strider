begin;

alter table public.strider_rc_settings add column training_sales_enabled boolean not null default false;

create table public.strider_training_unlocks (
  user_id uuid primary key references public.strider_profiles(user_id) on delete cascade,
  subscription_frames boolean not null default false,
  subscription_training boolean not null default false,
  tester_access boolean not null default false,
  standalone_training boolean not null default false
);
alter table public.strider_training_unlocks enable row level security;
revoke all on public.strider_training_unlocks from public, anon, authenticated;

create function public.strider_training_sales_enabled() returns boolean
language sql stable security definer set search_path='' as $$
 select enabled and training_sales_enabled and public.strider_account_active()
 and (not testers_only or exists(select from public.strider_billing_testers where user_id=auth.uid()))
 from public.strider_rc_settings where id;
$$;

create function public.strider_training_access() returns boolean
language sql stable security definer set search_path='' as $$
 select public.strider_account_active() and exists(
   select from public.strider_training_unlocks where user_id=auth.uid() and (subscription_training or standalone_training or tester_access)
 );
$$;

create table public.strider_training_plans(
 user_id uuid not null references public.strider_profiles(user_id) on delete cascade,
 id uuid not null,
 payload jsonb not null,
 archived boolean not null,
 updated_at timestamptz not null default now(),
 primary key(user_id,id)
);
create unique index strider_training_one_active on public.strider_training_plans(user_id) where not archived;
alter table public.strider_training_plans enable row level security;
revoke all on public.strider_training_plans from public,anon,authenticated;

create function public.strider_training_plans() returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(payload order by updated_at desc),'[]'::jsonb)
 from public.strider_training_plans where user_id=auth.uid() and public.strider_training_access();
$$;

create function public.strider_save_training_plan(p_user uuid,p_plan jsonb) returns void
language plpgsql security definer set search_path='' as $$
declare plan_id uuid; item jsonb; previous jsonb;
begin
 if p_user is null or p_user is distinct from auth.uid() or not public.strider_training_access()
 then raise exception 'Training access required'; end if;
 if jsonb_typeof(p_plan) is distinct from 'object' or pg_column_size(p_plan)>150000
 or coalesce(p_plan->>'goal','') not in ('cinco','dez','folego','rotina','mensal','meia','maratona','peso')
 or jsonb_typeof(p_plan->'archived') is distinct from 'boolean'
 or jsonb_typeof(p_plan->'reminders') is distinct from 'boolean'
 or jsonb_typeof(p_plan->'sessions') is distinct from 'array'
 then raise exception 'Invalid training plan'; end if;
 plan_id:=(p_plan->>'id')::uuid;
 if plan_id is null or jsonb_array_length(p_plan->'sessions') not between 1 and 64
 then raise exception 'Invalid training plan'; end if;
 for item in select value from jsonb_array_elements(p_plan->'sessions') loop
  if coalesce(item->>'id','') !~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$'
   or length(coalesce(item->>'type','')) not between 1 and 60
   or (item->>'at')::timestamptz is null
   or (item->>'date')::timestamp is null
   or coalesce((item->>'week')::int,0) not between 1 and 16
   or jsonb_typeof(item->'steps') is distinct from 'array'
   or jsonb_array_length(item->'steps') not between 1 and 24
  then raise exception 'Invalid training session'; end if;
 end loop;
 if (select count(distinct t->>'id') from jsonb_array_elements(p_plan->'sessions') t)
    <> jsonb_array_length(p_plan->'sessions')
 then raise exception 'Repeated training session'; end if;
 select payload into previous from public.strider_training_plans where user_id=p_user and id=plan_id for update;
 if previous is not null then
  p_plan:=jsonb_set(p_plan,'{sessions}',(
   select jsonb_agg(case when prior->>'run_id' is not null and
     (current_session.item->>'run_id') is distinct from (prior->>'run_id') then prior else current_session.item end order by position)
   from jsonb_array_elements(p_plan->'sessions') with ordinality current_session(item,position)
   left join lateral (select value from jsonb_array_elements(previous->'sessions')
      where value->>'id'=current_session.item->>'id' limit 1) matched(prior) on true
  ));
 end if;
 insert into public.strider_training_plans(user_id,id,payload,archived)
 values(p_user,plan_id,p_plan,(p_plan->>'archived')::boolean)
 on conflict(user_id,id) do update set payload=excluded.payload,archived=excluded.archived,updated_at=now();
 -- Remove future delivery attempts for sessions whose state or schedule changed.
 delete from public.strider_notifications n using public.strider_push_outbox o
 where n.recipient=p_user and n.kind in ('training_due','training_missed')
 and o.notification_id=n.id and exists(
  select from jsonb_array_elements(p_plan->'sessions') s where s->>'id'=n.event_key and (
   (o.sent_at is null and (
    (p_plan->>'archived')::boolean or not (p_plan->>'reminders')::boolean
    or s->>'run_id' is not null or coalesce((s->>'skipped')::boolean,false)
   )) or (s->>'at')::timestamptz + case when n.kind='training_missed' then interval '1 day' else interval '0' end
       not between n.created_at-interval '20 minutes' and n.created_at
  )
 );
end $$;

revoke all on function public.strider_training_sales_enabled(),public.strider_training_access(),
 public.strider_training_plans(),public.strider_save_training_plan(uuid,jsonb) from public,anon;
grant execute on function public.strider_training_sales_enabled(),public.strider_training_access(),
 public.strider_training_plans(),public.strider_save_training_plan(uuid,jsonb) to authenticated;

notify pgrst,'reload schema';
commit;

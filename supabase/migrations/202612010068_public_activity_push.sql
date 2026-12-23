begin;

create function public.strider_pode_enviar_atividade_publica(p_post uuid, p_recipient uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select exists(
  select 1 from public.strider_posts post
  join public.strider_follows f on f.followed=post.user_id and f.follower=p_recipient
  where post.id=p_post and post.visibility='public' and post.post_type='activity'
    and not public.strider_is_blocked(post.user_id,p_recipient)
 );
$$;
revoke all on function public.strider_pode_enviar_atividade_publica(uuid,uuid) from public,anon,authenticated;

create or replace function public.strider_enqueue_push() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if new.kind in ('duel_invite','training_due','training_missed','run') then
  insert into public.strider_push_outbox(notification_id) values(new.id) on conflict do nothing;
 end if;
 return new;
end $$;

create or replace function public.strider_claim_push() returns jsonb
language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 with batch as (
  select notification_id from public.strider_push_outbox
  where sent_at is null and attempts<8 and available_at<=now() and (locked_until is null or locked_until<now())
  order by available_at limit 5 for update skip locked
 ), claimed as (
  update public.strider_push_outbox o set locked_until=now()+interval '2 minutes',attempts=attempts+1
  from batch b where b.notification_id=o.notification_id returning o.notification_id
 )
 select coalesce(jsonb_agg(jsonb_build_object(
  'id',n.id,'recipient',n.recipient,'kind',n.kind,'actor_name',p.nome,'duel_id',n.duel_id,'post_id',n.post_id,
  'session_id',case when n.kind in ('training_due','training_missed') then n.event_key end,
  'training_title',n.training_title,
  'tokens',coalesce((select jsonb_agg(d.token) from public.strider_push_devices d
   where d.user_id=n.recipient and d.updated_at>now()-interval '90 days'),'[]')
 )),'[]') into result
 from claimed c join public.strider_notifications n on n.id=c.notification_id
 left join public.strider_profiles p on p.user_id=n.actor
 left join public.strider_duels duel on duel.id=n.duel_id
 where (n.kind='duel_invite' and duel.status='open' and (duel.invitation_status='pending' or duel.invitation_status is null) and duel.ends_at>now())
 or (n.kind in ('training_due','training_missed') and n.created_at>now()-interval '2 hours')
 or (n.kind='run' and n.created_at>now()-interval '2 hours'
     and public.strider_pode_enviar_atividade_publica(n.post_id,n.recipient));
 update public.strider_push_outbox o set sent_at=now(),last_error='Invitation no longer pending'
 from public.strider_notifications n join public.strider_duels d on d.id=n.duel_id
 where o.notification_id=n.id and o.sent_at is null and (d.status<>'open' or d.invitation_status='declined' or d.ends_at<=now());
 update public.strider_push_outbox o set sent_at=now(),last_error='Training reminder expired'
 from public.strider_notifications n where o.notification_id=n.id and o.sent_at is null
 and n.kind in ('training_due','training_missed') and n.created_at<=now()-interval '2 hours';
 update public.strider_push_outbox o set sent_at=now(),last_error='Public activity no longer eligible'
 from public.strider_notifications n where o.notification_id=n.id and o.sent_at is null
 and n.kind='run' and (n.created_at<=now()-interval '2 hours'
     or not public.strider_pode_enviar_atividade_publica(n.post_id,n.recipient));
 return result;
end $$;

commit;

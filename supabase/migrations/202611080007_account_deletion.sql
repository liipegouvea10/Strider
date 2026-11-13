begin;

-- A conta excluída deixa de ser identificável nos confrontos dos demais atletas.
alter table public.strider_duels alter column creator_id drop not null;
alter table public.strider_duels drop constraint strider_duels_creator_id_fkey;
alter table public.strider_duels add foreign key (creator_id) references public.strider_profiles(user_id) on delete set null;
alter table public.strider_duels drop constraint strider_duels_opponent_id_fkey;
alter table public.strider_duels add foreign key (opponent_id) references public.strider_profiles(user_id) on delete set null;
alter table public.strider_duels drop constraint strider_duels_creator_clan_fkey;
alter table public.strider_duels add foreign key (creator_clan) references public.strider_clans(id) on delete set null;
alter table public.strider_duels drop constraint strider_duels_opponent_clan_fkey;
alter table public.strider_duels add foreign key (opponent_clan) references public.strider_clans(id) on delete set null;
alter table public.strider_clan_members drop constraint strider_clan_members_user_id_fkey;
alter table public.strider_clan_members add foreign key (user_id) references public.strider_profiles(user_id) on delete cascade;
alter table public.strider_duel_roster drop constraint strider_duel_roster_user_id_fkey;
alter table public.strider_duel_roster add foreign key (user_id) references public.strider_profiles(user_id) on delete cascade;
alter table public.strider_arena_ledger drop constraint strider_arena_ledger_user_id_fkey;
alter table public.strider_arena_ledger add foreign key (user_id) references public.strider_profiles(user_id) on delete cascade;
alter table public.strider_clans drop constraint strider_clans_photo_path_fkey;
alter table public.strider_clans add foreign key (photo_path) references public.strider_media(path) on delete set null;

create function public.strider_account_active() returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from auth.users where id=auth.uid());
$$;
revoke all on function public.strider_account_active() from public,anon;
grant execute on function public.strider_account_active() to authenticated;

-- Tokens antigos não podem enviar novas fotos após a remoção do usuário.
drop policy strider_media_upload on storage.objects;
create policy strider_media_upload on storage.objects for insert to authenticated
with check(bucket_id='strider-media' and (storage.foldername(name))[1]=auth.uid()::text and public.strider_account_active());
create policy strider_media_delete_own on storage.objects for delete to authenticated
using(bucket_id='strider-media' and ((storage.foldername(name))[1]=auth.uid()::text or owner_id=auth.uid()::text) and public.strider_account_active());
create policy strider_media_read_own_for_deletion on storage.objects for select to authenticated
using(bucket_id='strider-media' and ((storage.foldername(name))[1]=auth.uid()::text or owner_id=auth.uid()::text) and public.strider_account_active());

create function public.strider_delete_media_paths() returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(name),'[]'::jsonb) from (
  select name from storage.objects where bucket_id='strider-media'
   and auth.uid() is not null and public.strider_account_active()
   and (owner_id=auth.uid()::text or split_part(name,'/',1)=auth.uid()::text)
  order by name limit 100
 ) s;
$$;

create function public.strider_delete_account() returns void
language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); d record; c record; successor uuid; refund record;
begin
 if v_user is null or not public.strider_account_active() then raise exception 'Authentication required'; end if;
 perform 1 from auth.users where id=v_user for update;
 if exists(select 1 from storage.objects where bucket_id='strider-media'
     and (owner_id=v_user::text or split_part(name,'/',1)=v_user::text)) then
  raise exception 'Remove account media first';
 end if;
 -- Cancela confrontos em andamento afetados, devolvendo apenas o escrow retido.
 for d in select * from public.strider_duels x
  where status in ('open','active') and (creator_id=v_user or opponent_id=v_user
    or exists(select 1 from public.strider_duel_roster r where r.duel_id=x.id and r.user_id=v_user))
  order by id for update loop
  for refund in
   insert into public.strider_arena_ledger(user_id,duel_id,kind,amount)
   select l.user_id,d.id,'refund',-l.amount from public.strider_arena_ledger l
   where l.duel_id=d.id and l.kind='escrow' and l.user_id<>v_user
   on conflict(user_id,duel_id,kind) do nothing returning user_id,amount
  loop
   update public.strider_profiles set moedas=moedas+refund.amount where user_id=refund.user_id;
  end loop;
  update public.strider_duels set status='cancelled',winner_side=null where id=d.id;
 end loop;
 -- Mantém equipes existentes: primeiro um gestor, depois o membro mais antigo.
 for c in select id from public.strider_clans where owner_id=v_user order by id for update loop
  successor:=null;
  select user_id into successor from public.strider_clan_members
   where clan_id=c.id and user_id<>v_user order by (role='manager') desc,joined_at,user_id limit 1;
  if successor is null then
   delete from public.strider_clans where id=c.id;
  else
   update public.strider_clans set owner_id=successor where id=c.id;
   update public.strider_clan_members set role='member' where clan_id=c.id and user_id=successor;
  end if;
 end loop;
 -- Cascatas removem perfil, rotas, carteira, operações, mídias e participações.
 -- Autenticação e dados relacionais são removidos na mesma transação.
 delete from auth.users where id=v_user;
end;
$$;
revoke all on function public.strider_delete_media_paths(),public.strider_delete_account() from public,anon;
grant execute on function public.strider_delete_media_paths(),public.strider_delete_account() to authenticated;

create or replace function public.strider_duel_list(p_id uuid default null) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(x order by x.created_at desc),'[]'::jsonb) from (
 select d.*,coalesce(c.name,p.nome,'Conta excluída') as creator_name,
 coalesce(c2.name,p2.nome,case when d.status='open' then 'Vaga aberta' else 'Conta excluída' end) as opponent_name,
 case when d.status='active' then public.strider_duel_distance(d.id,0) else d.creator_km end as score_a,
 case when d.status='active' then public.strider_duel_distance(d.id,1) else d.opponent_km end as score_b
 from public.strider_duels d left join public.strider_profiles p on p.user_id=d.creator_id
 left join public.strider_profiles p2 on p2.user_id=d.opponent_id
 left join public.strider_clans c on c.id=d.creator_clan left join public.strider_clans c2 on c2.id=d.opponent_clan
 where auth.uid() is not null and (p_id is null or d.id=p_id) order by d.created_at desc limit 100
 ) x;
$$;
notify pgrst,'reload schema';
commit;

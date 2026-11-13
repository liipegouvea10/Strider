begin;
create table public.strider_achievement_catalog(
 code text primary key,title text not null,description text not null,category text not null,
 rarity text not null,metric text not null,threshold numeric not null
);
create table public.strider_achievement_unlocks(
 user_id uuid not null references public.strider_profiles(user_id) on delete cascade,
 code text not null references public.strider_achievement_catalog(code),unlocked_at timestamptz not null default now(),
 primary key(user_id,code)
);
insert into public.strider_achievement_catalog(code,title,description,category,rarity,metric,threshold) values
 ('d1','Primeira Passada','Complete sua primeira corrida','Distância','comum','runs',1),
 ('d2','Corredor 5K','Corra 5 km em uma única corrida','Distância','comum','max_km',5),
 ('d3','Corredor 10K','Corra 10 km em uma única corrida','Distância','incomum','max_km',10),
 ('d4','Meio Maratonista','Corra 21 km em uma única corrida','Distância','raro','max_km',21),
 ('d5','Maratonista','Corra 42 km em uma única corrida','Distância','epico','max_km',42),
 ('d6','10 Km Completados','Acumule 10 km no total','Distância','comum','km',10),
 ('d7','50 Km Acumulados','Acumule 50 km no total','Distância','incomum','km',50),
 ('d8','Centenário','Acumule 100 km no total','Distância','raro','km',100),
 ('d9','Explorador','Acumule 250 km no total','Distância','epico','km',250),
 ('d10','Lendário das Pistas','Acumule 500 km no total','Distância','lendario','km',500),
 ('d11','Milha de Ouro','Acumule 1.000 km no total','Distância','lendario','km',1000),
 ('c1','Consistente','Complete 5 corridas','Corridas','comum','runs',5),
 ('c2','Dedicado','Complete 10 corridas','Corridas','incomum','runs',10),
 ('c3','Persistente','Complete 25 corridas','Corridas','raro','runs',25),
 ('c4','Veterano','Complete 50 corridas','Corridas','raro','runs',50),
 ('c5','Centurião','Complete 100 corridas','Corridas','epico','runs',100),
 ('v1','Em Movimento','Corra com pace abaixo de 7 min/km','Velocidade','comum','best_pace',420),
 ('v2','Veloz','Corra com pace abaixo de 6 min/km','Velocidade','incomum','best_pace',360),
 ('v3','Rápido','Corra com pace abaixo de 5:30 min/km','Velocidade','incomum','best_pace',330),
 ('v4','Supersônico','Corra com pace abaixo de 5 min/km','Velocidade','raro','best_pace',300),
 ('v5','Foguete','Corra com pace abaixo de 4:30 min/km','Velocidade','epico','best_pace',270),
 ('v6','Elite','Corra com pace abaixo de 4 min/km','Velocidade','lendario','best_pace',240),
 ('du1','Primeiro Duelo','Participe do seu primeiro duelo','Duelos','comum','duels',1),
 ('du2','Primeiro Sangue','Vença seu primeiro duelo','Duelos','comum','wins',1),
 ('du3','Duelista','Vença 3 duelos','Duelos','incomum','wins',3),
 ('du4','Gladiador','Vença 5 duelos','Duelos','raro','wins',5),
 ('du5','Campeão','Vença 10 duelos','Duelos','epico','wins',10),
 ('du6','Invicto','Vença 25 duelos','Duelos','epico','wins',25),
 ('du7','Lenda dos Duelos','Vença 50 duelos','Duelos','lendario','wins',50),
 ('m1','Trocados','Acumule 50 moedas','Moedas','comum','earned',50),
 ('m2','Primeiras Moedas','Acumule 100 moedas','Moedas','comum','earned',100),
 ('m3','Poupador','Acumule 500 moedas','Moedas','incomum','earned',500),
 ('m4','Rico em Km','Acumule 1.000 moedas','Moedas','incomum','earned',1000),
 ('m5','Investidor','Acumule 2.500 moedas','Moedas','raro','earned',2500),
 ('m6','Tesouro do Corredor','Acumule 5.000 moedas','Moedas','epico','earned',5000),
 ('m7','Milionário das Pistas','Acumule 10.000 moedas','Moedas','lendario','earned',10000),
 ('du8','Invicto da Semana','Vença ao menos um duelo na semana sem derrotas.','Duelos','lendario','week_unbeaten',1);

alter table public.strider_achievement_catalog enable row level security;
alter table public.strider_achievement_unlocks enable row level security;
revoke all on public.strider_achievement_catalog,public.strider_achievement_unlocks from public,anon,authenticated;
grant select on public.strider_achievement_catalog,public.strider_achievement_unlocks to authenticated;
create policy strider_achievement_catalog_read on public.strider_achievement_catalog for select to authenticated using(true);
create policy strider_unlock_read on public.strider_achievement_unlocks for select to authenticated using(user_id=auth.uid());
create function public.strider_achievements() returns jsonb
language plpgsql security definer set search_path='' as $$
declare stats jsonb;v_week timestamptz:=public.strider_period_start('week');
begin
 if not public.strider_account_active() then raise exception 'Authentication required';end if;
 select jsonb_build_object('km',coalesce(sum(distancia_km),0),'max_km',coalesce(max(distancia_km),0),
  'runs',count(*),'best_pace',coalesce(min(segundos_totais/distancia_km),999999)) into stats
 from public.strider_runs where user_id=auth.uid();
 stats:=stats||jsonb_build_object(
  'earned',coalesce((select sum(amount) from public.strider_wallet_ledger where user_id=auth.uid()),0)
   +coalesce((select sum(bonus) from public.strider_run_boosts where user_id=auth.uid()),0)
   +coalesce((select sum(amount) from public.strider_arena_ledger where user_id=auth.uid() and kind='win'),0),
  'duels',(select count(*) from public.strider_duels where auth.uid() in(creator_id,opponent_id) and accepted_at is not null),
  'wins',(select count(*) from public.strider_duels where status='finished' and
    case when winner_side=0 then creator_id else opponent_id end=auth.uid()),
  'week_unbeaten',case when exists(select 1 from public.strider_duels where status='finished' and ends_at>=v_week and ends_at<=now()
    and case when winner_side=0 then creator_id else opponent_id end=auth.uid())
   and not exists(select 1 from public.strider_duels where status='finished' and ends_at>=v_week and ends_at<=now()
    and auth.uid() in(creator_id,opponent_id) and case when winner_side=0 then creator_id else opponent_id end<>auth.uid()) then 1 else 0 end
 );
 insert into public.strider_achievement_unlocks(user_id,code)
 select auth.uid(),code from public.strider_achievement_catalog
 where case when metric='best_pace' then (stats->>metric)::numeric>0 and (stats->>metric)::numeric<threshold
  else coalesce((stats->>metric)::numeric,0)>=threshold end
 on conflict do nothing;
 return jsonb_build_object('stats',stats,'items',coalesce((select jsonb_agg(jsonb_build_object(
  'id',c.code,'title',c.title,'description',c.description,'category',c.category,'rarity',c.rarity,
  'unlocked',u.code is not null,'unlocked_at',u.unlocked_at) order by c.category,c.threshold,c.code)
  from public.strider_achievement_catalog c left join public.strider_achievement_unlocks u on u.code=c.code and u.user_id=auth.uid()),'[]'::jsonb));
end; $$;
revoke all on function public.strider_achievements() from public,anon;
grant execute on function public.strider_achievements() to authenticated;
notify pgrst,'reload schema';
commit;

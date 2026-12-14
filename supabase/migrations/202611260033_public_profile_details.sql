begin;
create or replace function public.strider_public_profile_details(p_user uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
 'km_total',p.km_total,'runs',p.corridas,'prestige',p.prestige,'prestige_base_km',p.prestige_base_km,
 'seconds',coalesce((select sum(segundos_totais) from public.strider_runs where user_id=p.user_id),0),
 'trophies',coalesce((select jsonb_agg(jsonb_build_object('id',c.code,'title',c.title,'description',c.description,
 'rarity',c.rarity,'unlocked',true,'unlocked_at',u.unlocked_at) order by u.unlocked_at desc,c.code)
 from public.strider_achievement_unlocks u join public.strider_achievement_catalog c on c.code=u.code where u.user_id=p.user_id),'[]'::jsonb))
 from public.strider_profiles p where p.user_id=p_user and public.strider_account_active();
$$;
create or replace function public.strider_public_gallery(p_user uuid,p_offset integer default 0) returns jsonb
language sql stable security definer set search_path='' as $$
 with photos as (
 select p.id,p.created_at,p.caption,p.photo_path,
 (select jsonb_agg(jsonb_build_object('kind','photo','storage',m->>'storage')) from jsonb_array_elements(coalesce(a.details->'media','[]')) m
 where m->>'kind'='photo' and m->>'storage' is not null) media
 from public.strider_posts p left join public.strider_activity_details a on a.user_id=p.user_id and a.run_id=coalesce(p.run_id,p.activity_id)
 where p.user_id=p_user and p.visibility='public' and public.strider_account_active() and public.strider_can_view_post(p.id)
 ), page as (select * from photos where media is not null or photo_path is not null order by created_at desc,id desc offset greatest(0,p_offset) limit 20)
 select jsonb_build_object('items',coalesce((select jsonb_agg(to_jsonb(page) order by created_at desc,id desc) from page),'[]'),
 'count',(select count(*) from photos where media is not null or photo_path is not null));
$$;
do $$
declare original text;
begin
 original:=pg_get_functiondef('public.strider_public_runs(uuid,integer)'::regprocedure);
 if position('p.photo_path' in original)=0 then
  execute replace(original,'select p.id,p.caption,p.created_at,','select p.id,p.caption,p.created_at,p.photo_path,coalesce(a.details->''media'',''[]''::jsonb) media,');
 end if;
end; $$;
revoke all on function public.strider_public_profile_details(uuid),public.strider_public_gallery(uuid,integer) from public,anon;
grant execute on function public.strider_public_profile_details(uuid),public.strider_public_gallery(uuid,integer) to authenticated;
notify pgrst,'reload schema';
commit;

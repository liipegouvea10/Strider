begin;

delete from public.strider_achievement_unlocks
where code in ('m1', 'm2', 'm3', 'm4', 'm5', 'm6', 'm7');

delete from public.strider_achievement_catalog
where code in ('m1', 'm2', 'm3', 'm4', 'm5', 'm6', 'm7');

commit;

insert into auth.users(id,email,email_confirmed_at) values('99999999-5555-4555-8555-000000000001','legacy-clock@example.invalid',now());
insert into public.strider_profiles(user_id,nome) values('99999999-5555-4555-8555-000000000001','Legacy clock');
insert into public.strider_duels(id,creator_id,stake,period,status,starts_at,ends_at,accepted_at) values('99999999-6666-4666-8666-000000000001','99999999-5555-4555-8555-000000000001',0,'day','active','2026-11-20T10:00:00Z','2026-12-01T10:00:00Z','2026-11-20T10:00:00Z');

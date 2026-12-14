begin;
create extension if not exists pg_net;
-- Sem credenciais em Vault, o agendador não faz nenhuma chamada externa.
create function public.strider_dispatch_push() returns void language plpgsql security definer set search_path='' as $$
declare endpoint text;worker_secret text;
begin
 if to_regclass('vault.decrypted_secrets') is null then return;end if;
 select decrypted_secret into endpoint from vault.decrypted_secrets where name='strider_push_url' limit 1;
 select decrypted_secret into worker_secret from vault.decrypted_secrets where name='strider_push_worker_secret' limit 1;
 if endpoint is null or worker_secret is null then return;end if;
 if endpoint !~ '^https://[a-z0-9]+\.supabase\.co/functions/v1/strider-push$' then raise exception 'Invalid push endpoint';end if;
 perform net.http_post(url:=endpoint,headers:=jsonb_build_object('Content-Type','application/json','Authorization','Bearer '||worker_secret),body:='{}'::jsonb,timeout_milliseconds:=60000);
end $$;
revoke all on function public.strider_dispatch_push() from public,anon,authenticated;
grant execute on function public.strider_dispatch_push() to service_role;
select cron.schedule('strider-social-push','* * * * *','select public.strider_dispatch_push()');
commit;

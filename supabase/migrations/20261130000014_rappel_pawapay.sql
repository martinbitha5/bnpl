-- Étape 5 : rappel pawaPay et relecture automatique des demandes restées en attente.
insert into core.settings (key, value, note) values
  ('pawapay_callback_requests_per_ip_per_minute', '120', 'Valeur proposée'),
  ('pawapay_recheck_after_minutes', '2', 'Valeur proposée : relecture automatique d''une demande sans nouvelle');

-- Environnement d'une demande encore en attente (service_role, appelée par la fonction de rappel).
create or replace function public.pawapay_pending_env(p_deposit uuid, p_ip text)
returns public.environment language plpgsql volatile security definer set search_path = '' as $$
declare e public.environment;
begin
  if not core.hit_rate_limit('pawapay_cb:' || coalesce(p_ip, 'unknown'), (core.setting('pawapay_callback_requests_per_ip_per_minute'))::int, interval '1 minute') then
    raise exception using errcode = 'P0001', message = 'rate_limited'; end if;
  select environment into e from core.provider_payments where id = p_deposit and status in ('initiated', 'accepted');
  return e;
end $$;
revoke all on function public.pawapay_pending_env(uuid, text) from public, anon, authenticated;
grant execute on function public.pawapay_pending_env(uuid, text) to service_role;

-- Relecture automatique : chaque minute, les demandes sans nouvelle depuis N minutes sont renvoyées à la fonction de rappel,
-- qui relit chez pawaPay. Aucun secret n'est nécessaire : la fonction ne fait que relire (un appel de plus est sans danger).
create extension if not exists pg_net;
select cron.schedule('relecture-pawapay', '* * * * *', $$
  select net.http_post(
    url := 'https://pndadmwzujhbaqhfvdmf.supabase.co/functions/v1/pawapay-callback',
    body := jsonb_build_object('depositId', p.id),
    headers := '{"Content-Type": "application/json"}'::jsonb,
    timeout_milliseconds := 20000)
  from core.provider_payments p
  where p.status in ('initiated', 'accepted')
    and p.updated_at < now() - make_interval(mins => (core.setting('pawapay_recheck_after_minutes'))::int)
  limit 50
$$);

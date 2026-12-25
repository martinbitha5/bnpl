-- L'envoi toutes les 10 s écrit 8 640 lignes par jour dans le journal de pg_cron : on le purge après 7 jours.
select cron.schedule('nettoyage-webhooks', '41 * * * *', $$
  with x as (update core.webhook_endpoints set previous_secret_id = null, previous_secret_expires_at = null
             where previous_secret_id is not null and previous_secret_expires_at < now() returning previous_secret_id)
  select 1;
  delete from vault.secrets s where s.name like 'webhook\_%' and s.description = 'Goblaire Pay : secret de signature de webhook'
    and not exists (select 1 from core.webhook_endpoints e where e.secret_id = s.id or e.previous_secret_id = s.id);
  delete from core.webhook_events where created_at < now() - make_interval(days => (core.setting('webhook_retention_days'))::int)
    and not exists (select 1 from core.webhook_deliveries d where d.event_id = core.webhook_events.id and d.status = 'pending');
  delete from pgmq.a_webhooks where archived_at < now() - interval '7 days';
  delete from cron.job_run_details where end_time < now() - interval '7 days';
$$);

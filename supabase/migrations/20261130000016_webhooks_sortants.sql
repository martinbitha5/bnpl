-- Étape 6 (docs/plan-systeme.md) : webhooks sortants vers les marchands.
-- Règles (cahier-securite §3 et §6, doc développeur « Webhooks ») :
-- - événements créés DANS la même transaction SQL que le changement d'état (rien de perdu, rien d'inventé) ;
-- - signature HMAC-SHA256 horodatée : en-tête GP-Signature: t=<secondes>,v1=<hex> sur "{t}.{corps brut}" ;
-- - secret propre à chaque adresse, rangé dans le coffre Supabase (Vault), montré une seule fois, renouvelable
--   avec une période où l'ancien et le nouveau signent tous les deux (deux v1 dans l'en-tête) ;
-- - file pgmq avec nouvelles tentatives à intervalles croissants pendant 72 h au plus ; historique de chaque essai ;
-- - adresses en HTTPS uniquement, sans adresse IP, sans nom interne (contrôle SSRF complété à l'envoi par la
--   résolution DNS : toute adresse privée ou réservée est refusée) ; redirections jamais suivies ;
-- - données personnelles absentes des messages (identifiants, montants et statuts seulement).

insert into core.settings (key, value, note) values
  ('webhook_timeout_seconds', '10', 'Valeur proposée (la doc développeur dit « délai maximum à définir »)'),
  ('webhook_retry_delays_minutes', '[1, 5, 15, 30, 60, 120, 240, 480, 720, 720, 720, 720]', 'Valeur proposée : intervalles croissants'),
  ('webhook_retry_max_hours', '72', 'Doc développeur : nouvelles tentatives pendant 72 heures'),
  ('webhook_secret_overlap_hours', '24', 'Valeur proposée : durée où l''ancien secret signe encore après un renouvellement'),
  ('webhook_retention_days', '90', 'Valeur proposée : durée de conservation des événements et de l''historique'),
  ('webhook_manual_sends_per_merchant_per_hour', '30', 'Valeur proposée : renvois et tests depuis le portail'),
  ('webhook_dispatch_url', '"https://pndadmwzujhbaqhfvdmf.supabase.co/functions/v1/webhooks-dispatch"', 'Adresse actuelle (domaine propre à définir)');

-- ───────────────────────── File d'attente
create extension if not exists pgmq;
select pgmq.create('webhooks');
revoke all on schema pgmq from public, anon, authenticated;
revoke all on all tables in schema pgmq from public, anon, authenticated;
revoke all on all functions in schema pgmq from public, anon, authenticated;

-- Jeton qui autorise le planificateur à réveiller la fonction d'envoi (jamais montré, comparé par haché).
select vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'webhook_dispatch_token',
  'Goblaire Pay : jeton interne pg_cron → Edge Function webhooks-dispatch');

-- ───────────────────────── Adresses de réception (une active par marchand et par environnement)
create table core.webhook_endpoints (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  environment public.environment not null,
  url text not null,
  secret_id uuid not null,                 -- secret dans vault.secrets
  previous_secret_id uuid,                 -- ancien secret encore valable pendant la transition
  previous_secret_expires_at timestamptz,
  secret_last4 char(4) not null,
  created_by uuid references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  disabled_at timestamptz
);
create unique index webhook_endpoints_one_active on core.webhook_endpoints (merchant_id, environment) where disabled_at is null;
create index webhook_endpoints_created_by_idx on core.webhook_endpoints (created_by);
create trigger webhook_endpoints_touch before update on core.webhook_endpoints for each row execute function core.touch_updated_at();
alter table core.webhook_endpoints enable row level security;

-- ───────────────────────── Événements (jamais modifiés ; effacés seulement après la durée de conservation)
create table core.webhook_events (
  id text primary key check (id ~ '^evt_[0-9a-f]{24}$'),
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  environment public.environment not null,
  type text not null check (type ~ '^[a-z_]+\.[a-z_]+$'),
  payload jsonb not null,
  created_at timestamptz not null default now()
);
create index webhook_events_merchant_idx on core.webhook_events (merchant_id, environment, created_at desc);
create index webhook_events_created_idx on core.webhook_events (created_at);
create or replace function core.forbid_update() returns trigger
language plpgsql set search_path = '' as $$
begin raise exception 'Modification interdite sur %', tg_table_name; end $$;
create trigger webhook_events_no_update before update on core.webhook_events for each row execute function core.forbid_update();
alter table core.webhook_events enable row level security;

-- ───────────────────────── Envois (un par événement et par adresse) et essais (ajout seul)
create table core.webhook_deliveries (
  id uuid primary key default gen_random_uuid(),
  event_id text not null references core.webhook_events (id) on delete cascade,
  endpoint_id uuid not null references core.webhook_endpoints (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'succeeded', 'failed', 'canceled')),
  attempts int not null default 0,
  msg_id bigint,
  last_http_status int,
  last_error text check (length(last_error) <= 60),
  next_attempt_at timestamptz default now(),
  created_at timestamptz not null default now(),
  finished_at timestamptz
);
create index webhook_deliveries_event_idx on core.webhook_deliveries (event_id);
create index webhook_deliveries_endpoint_idx on core.webhook_deliveries (endpoint_id, created_at desc);
alter table core.webhook_deliveries enable row level security;

create table core.webhook_attempts (
  id bigint generated always as identity primary key,
  delivery_id uuid not null references core.webhook_deliveries (id) on delete cascade,
  attempt int not null,
  at timestamptz not null default now(),
  url text not null,
  http_status int,
  error text check (length(error) <= 60),
  duration_ms int
);
create index webhook_attempts_delivery_idx on core.webhook_attempts (delivery_id);
create trigger webhook_attempts_no_update before update on core.webhook_attempts for each row execute function core.forbid_update();
alter table core.webhook_attempts enable row level security;

-- ───────────────────────── Contrôle d'une adresse (première barrière SSRF ; la seconde est à l'envoi, après DNS)
create or replace function core.valid_webhook_url(p_url text) returns boolean
language sql immutable set search_path = '' as $$
  select p_url is not null and length(p_url) <= 500
    and p_url !~ '[\s<>"''`\\#]'
    -- https://, nom de domaine (pas d'IP : le dernier label est alphabétique), port absent ou 443, pas d'identifiants
    and p_url ~* '^https://([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}(:443)?(/[^?]*)?(\?.*)?$'
    and lower(substring(p_url from '^https://([^/:?]+)')) !~ '(^|\.)(localhost|local|internal|intranet|lan|home|corp|test|example|invalid|onion|arpa)$'
    -- jamais nos propres fonctions (boucle, appel interne)
    and lower(substring(p_url from '^https://([^/:?]+)')) <> 'pndadmwzujhbaqhfvdmf.supabase.co'
$$;

-- ───────────────────────── Création d'un événement (+ envoi en file si une adresse est active)
create or replace function core.emit_webhook_event(p_merchant uuid, p_env public.environment, p_type text, p_data jsonb)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare eid text := 'evt_' || encode(extensions.gen_random_bytes(12), 'hex'); ep core.webhook_endpoints; did uuid; mid bigint;
begin
  insert into core.webhook_events (id, merchant_id, environment, type, payload)
  values (eid, p_merchant, p_env, p_type, jsonb_build_object('id', eid, 'type', p_type,
    'created', to_char(now() at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), 'livemode', p_env = 'live', 'data', p_data));
  select * into ep from core.webhook_endpoints where merchant_id = p_merchant and environment = p_env and disabled_at is null;
  if ep.id is not null then
    insert into core.webhook_deliveries (event_id, endpoint_id) values (eid, ep.id) returning id into did;
    select pgmq.send('webhooks', jsonb_build_object('delivery_id', did)) into mid;
    update core.webhook_deliveries set msg_id = mid where id = did;
  end if;
  return eid;
end $$;

-- ───────────────────────── Sources des événements (déclencheurs : atomiques avec le changement d'état)
-- Transactions : autorisée, payée en totalité, annulée.
create or replace function core.wh_transactions() returns trigger
language plpgsql security definer set search_path = '' as $$
declare d jsonb := jsonb_build_object('transaction_id', new.id, 'order_id', new.order_id, 'checkout_id', new.checkout_id,
  'amount', new.amount, 'amount_paid', new.amount_paid, 'currency', new.currency, 'plan_type', new.plan_type, 'status', new.status);
begin
  if tg_op = 'INSERT' then
    perform core.emit_webhook_event(new.merchant_id, new.environment, 'transaction.authorized', d);
  elsif new.status is distinct from old.status and new.status in ('paid', 'voided') then
    perform core.emit_webhook_event(new.merchant_id, new.environment, 'transaction.' || new.status, d);
  end if;
  return null;
end $$;
create trigger transactions_webhooks after insert or update of status on public.transactions
  for each row execute function core.wh_transactions();

-- Échéances : payée, échouée.
create or replace function core.wh_installments() returns trigger
language plpgsql security definer set search_path = '' as $$
declare t public.transactions; fc text; remaining bigint;
begin
  if new.status is not distinct from old.status or new.status not in ('paid', 'failed') then return null; end if;
  select * into t from public.transactions where id = new.transaction_id;
  select coalesce(sum(amount), 0) into remaining from public.installments where transaction_id = t.id and status not in ('paid', 'canceled');
  if new.status = 'failed' then
    select failure_code into fc from core.provider_payments where installment_id = new.id order by updated_at desc limit 1;
  end if;
  perform core.emit_webhook_event(t.merchant_id, t.environment, 'installment.' || new.status, jsonb_strip_nulls(jsonb_build_object(
    'transaction_id', t.id, 'order_id', t.order_id, 'seq', new.seq, 'due_date', new.due_date, 'amount', new.amount,
    'currency', t.currency, 'paid_at', to_char(new.paid_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
    'remaining', remaining, 'failure_code', fc)));
  return null;
end $$;
create trigger installments_webhooks after update of status on public.installments
  for each row execute function core.wh_installments();

-- Remboursements : terminé ou échoué. Différé à la fin de la transaction SQL pour lire les totaux à jour.
create or replace function core.wh_refunds() returns trigger
language plpgsql security definer set search_path = '' as $$
declare t public.transactions; r core.provider_refunds;
begin
  select * into r from core.provider_refunds where id = new.id;
  if r.status is not distinct from old.status or r.status not in ('completed', 'failed', 'rejected') then return null; end if;
  -- un même remboursement ne produit qu'un événement final
  if exists (select 1 from core.webhook_events e where e.payload #>> '{data,refund_id}' = r.id::text) then return null; end if;
  select * into t from public.transactions where id = r.transaction_id;
  perform core.emit_webhook_event(t.merchant_id, t.environment,
    case when r.status = 'completed' then 'transaction.refunded' else 'transaction.refund_failed' end,
    jsonb_strip_nulls(jsonb_build_object('transaction_id', t.id, 'order_id', t.order_id, 'refund_id', r.id, 'amount', r.amount,
      'currency', r.currency, 'amount_refunded', t.amount_refunded, 'status', t.status, 'failure_code', r.failure_code)));
  return null;
end $$;
create constraint trigger provider_refunds_webhooks after update of status on core.provider_refunds
  deferrable initially deferred for each row execute function core.wh_refunds();
create index webhook_events_refund_idx on core.webhook_events ((payload #>> '{data,refund_id}')) where type like 'transaction.refund%';

-- Liens de paiement : ouvert, expiré (« confirmé » est émis par confirm_checkout, qui seul connaît le checkout_token).
create or replace function core.wh_checkout_events() returns trigger
language plpgsql security definer set search_path = '' as $$
declare c public.checkouts;
begin
  if new.type not in ('opened', 'expired') then return null; end if;
  select * into c from public.checkouts where id = new.checkout_id;
  perform core.emit_webhook_event(c.merchant_id, c.environment, 'checkout_link.' || new.type, jsonb_build_object(
    'checkout_id', c.id, 'order_id', c.order_id, 'total', c.total, 'currency', c.currency, 'status', new.type));
  return null;
end $$;
create trigger checkout_events_webhooks after insert on core.checkout_events
  for each row execute function core.wh_checkout_events();

-- confirm_checkout (migration …010) inchangée, sauf l'événement checkout_link.confirmed qui porte le checkout_token
-- (inutilisable sans la clé privée du marchand : l'autorisation vérifie le marchand et l'environnement).
create or replace function public.confirm_checkout(p_token text, p_installments int)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); cu public.customers; c public.checkouts; plan jsonb; ct text;
begin
  if uid is null then raise exception using errcode = '42501', message = 'not_authenticated'; end if;
  select * into cu from public.customers where id = uid;
  if cu.id is null then raise exception using errcode = '42501', message = 'profile_required'; end if;
  if cu.status = 'blocked' then raise exception using errcode = '42501', message = 'customer_blocked'; end if;
  if (core.setting('prepayment_requires_verified_identity'))::boolean and cu.status <> 'verified' then
    raise exception using errcode = '42501', message = 'identity_verification_required'; end if;
  if not core.hit_rate_limit('confirm:' || uid, 20, interval '1 hour') then raise exception using errcode = 'P0001', message = 'rate_limited'; end if;

  select * into c from public.checkouts where link_token_hash = extensions.digest(coalesce(p_token, ''), 'sha256') for update;
  if c.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if c.status not in ('created', 'opened') then raise exception using errcode = 'P0001', message = 'checkout_' || c.status; end if;
  if c.expires_at < now() then raise exception using errcode = 'P0001', message = 'checkout_expired'; end if;
  if c.customer ->> 'phone_number' <> cu.phone then raise exception using errcode = '42501', message = 'phone_mismatch'; end if;

  select p into plan from jsonb_array_elements(core.checkout_plans(c.merchant_id, c.total, c.service_date)) p
  where (p ->> 'installments')::int = p_installments;
  if plan is null then raise exception using errcode = 'P0001', message = 'plan_not_available'; end if;

  ct := 'ct_' || encode(extensions.gen_random_bytes(24), 'hex');
  update public.checkouts set status = 'confirmed', confirmed_at = now(), selected_plan = plan, customer_id = uid,
    checkout_token_hash = extensions.digest(ct, 'sha256') where id = c.id;
  insert into core.checkout_events (checkout_id, type, details) values (c.id, 'confirmed', jsonb_build_object('installments', p_installments));
  perform core.audit('user', uid::text, 'checkout.confirmed', 'checkout', c.id::text, jsonb_build_object('installments', p_installments));
  perform core.emit_webhook_event(c.merchant_id, c.environment, 'checkout_link.confirmed', jsonb_build_object(
    'checkout_id', c.id, 'order_id', c.order_id, 'total', c.total, 'currency', c.currency, 'status', 'confirmed',
    'installments', p_installments, 'checkout_token', ct));
  return jsonb_strip_nulls(jsonb_build_object('checkout_token', ct, 'confirmation_url', c.confirmation_url, 'plan', plan));
end $$;

-- ───────────────────────── Portail : gestion des adresses (double authentification et rôles exigés)
create or replace function core.webhook_roles(p_env public.environment) returns public.member_role[]
language sql immutable set search_path = '' as $$
  select case when p_env = 'live' then array['owner', 'admin']::public.member_role[]
              else array['owner', 'admin', 'developer']::public.member_role[] end
$$;

create or replace function core.new_webhook_secret(p_endpoint uuid, out secret text, out secret_id uuid)
language plpgsql volatile security definer set search_path = '' as $$
begin
  secret := 'whsec_' || encode(extensions.gen_random_bytes(32), 'hex');
  secret_id := vault.create_secret(secret, 'webhook_' || p_endpoint || '_' || encode(extensions.gen_random_bytes(4), 'hex'),
    'Goblaire Pay : secret de signature de webhook');
end $$;

-- Crée l'adresse ; le secret est renvoyé UNE seule fois.
create or replace function public.create_webhook_endpoint(p_merchant uuid, p_env public.environment, p_url text)
returns table (endpoint_id uuid, secret text)
language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := core.require_role(p_merchant, core.webhook_roles(p_env)); eid uuid := gen_random_uuid(); s record; st public.merchant_status;
begin
  select status into st from public.merchants where id = p_merchant;
  if st in ('suspended', 'closed') or (p_env = 'live' and st <> 'active') then raise exception using errcode = 'P0001', message = 'merchant_not_allowed'; end if;
  if not core.valid_webhook_url(p_url) then raise exception using errcode = '22023', message = 'invalid_field:url'; end if;
  if exists (select 1 from core.webhook_endpoints where merchant_id = p_merchant and environment = p_env and disabled_at is null) then
    raise exception using errcode = 'P0001', message = 'endpoint_exists'; end if;
  s := core.new_webhook_secret(eid);
  insert into core.webhook_endpoints (id, merchant_id, environment, url, secret_id, secret_last4, created_by)
  values (eid, p_merchant, p_env, p_url, s.secret_id, right(s.secret, 4), uid);
  perform core.audit('user', uid::text, 'webhook_endpoint.created', 'merchant', p_merchant::text, jsonb_build_object('endpoint', eid, 'url', p_url), p_env);
  return query select eid, s.secret;
end $$;

create or replace function core.webhook_endpoint_for(p_endpoint uuid) returns core.webhook_endpoints
language plpgsql stable security definer set search_path = '' as $$
declare e core.webhook_endpoints;
begin
  select * into e from core.webhook_endpoints where id = p_endpoint and disabled_at is null;
  if e.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  perform core.require_role(e.merchant_id, core.webhook_roles(e.environment));
  return e;
end $$;

create or replace function public.update_webhook_endpoint(p_endpoint uuid, p_url text)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare e core.webhook_endpoints := core.webhook_endpoint_for(p_endpoint);
begin
  if not core.valid_webhook_url(p_url) then raise exception using errcode = '22023', message = 'invalid_field:url'; end if;
  update core.webhook_endpoints set url = p_url where id = e.id;
  perform core.audit('user', auth.uid()::text, 'webhook_endpoint.updated', 'merchant', e.merchant_id::text,
    jsonb_build_object('endpoint', e.id, 'old_url', e.url, 'url', p_url), e.environment);
end $$;

-- Renouvelle le secret : le nouveau est renvoyé une fois ; l'ancien signe encore pendant la période de transition.
create or replace function public.rotate_webhook_secret(p_endpoint uuid)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare e core.webhook_endpoints := core.webhook_endpoint_for(p_endpoint); s record;
begin
  if e.previous_secret_id is not null then delete from vault.secrets where id = e.previous_secret_id; end if;
  s := core.new_webhook_secret(e.id);
  update core.webhook_endpoints set previous_secret_id = e.secret_id,
    previous_secret_expires_at = now() + make_interval(hours => (core.setting('webhook_secret_overlap_hours'))::int),
    secret_id = s.secret_id, secret_last4 = right(s.secret, 4) where id = e.id;
  perform core.audit('user', auth.uid()::text, 'webhook_endpoint.secret_rotated', 'merchant', e.merchant_id::text, jsonb_build_object('endpoint', e.id), e.environment);
  return s.secret;
end $$;

-- Désactive l'adresse : secrets effacés du coffre, envois en attente annulés.
create or replace function public.disable_webhook_endpoint(p_endpoint uuid)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare e core.webhook_endpoints := core.webhook_endpoint_for(p_endpoint);
begin
  update core.webhook_endpoints set disabled_at = now(), previous_secret_id = null, previous_secret_expires_at = null where id = e.id;
  delete from vault.secrets where id in (e.secret_id, e.previous_secret_id);
  perform pgmq.delete('webhooks', d.msg_id) from core.webhook_deliveries d where d.endpoint_id = e.id and d.status = 'pending' and d.msg_id is not null;
  update core.webhook_deliveries set status = 'canceled', finished_at = now(), next_attempt_at = null where endpoint_id = e.id and status = 'pending';
  perform core.audit('user', auth.uid()::text, 'webhook_endpoint.disabled', 'merchant', e.merchant_id::text, jsonb_build_object('endpoint', e.id), e.environment);
end $$;

create or replace function public.list_webhook_endpoints(p_merchant uuid)
returns table (endpoint_id uuid, environment public.environment, url text, secret_last4 text, previous_secret_expires_at timestamptz,
               created_at timestamptz, disabled_at timestamptz)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform core.require_role(p_merchant, array['owner', 'admin', 'developer']::public.member_role[]);
  return query select e.id, e.environment, e.url, e.secret_last4::text, e.previous_secret_expires_at, e.created_at, e.disabled_at
  from core.webhook_endpoints e
  where e.merchant_id = p_merchant and (e.environment = 'sandbox' or core.is_member(p_merchant, array['owner', 'admin']::public.member_role[]))
  order by e.created_at desc;
end $$;

-- Historique pour le portail : événements, état de l'envoi, essais (sans le contenu des réponses du marchand).
create or replace function public.list_webhook_events(p_merchant uuid, p_env public.environment, p_limit int default 50, p_before timestamptz default null)
returns table (event_id text, type text, created_at timestamptz, payload jsonb, delivery_status text, attempts int,
               last_http_status int, last_error text, next_attempt_at timestamptz, history jsonb)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform core.require_role(p_merchant, core.webhook_roles(p_env));
  return query
  select ev.id, ev.type, ev.created_at, ev.payload, d.status, d.attempts, d.last_http_status, d.last_error, d.next_attempt_at,
         (select coalesce(jsonb_agg(jsonb_build_object('attempt', a.attempt, 'at', a.at, 'url', a.url, 'http_status', a.http_status,
                  'error', a.error, 'duration_ms', a.duration_ms) order by a.id), '[]'::jsonb)
          from core.webhook_attempts a join core.webhook_deliveries d2 on d2.id = a.delivery_id where d2.event_id = ev.id)
  from core.webhook_events ev
  left join lateral (select * from core.webhook_deliveries x where x.event_id = ev.id order by x.created_at desc limit 1) d on true
  where ev.merchant_id = p_merchant and ev.environment = p_env and (p_before is null or ev.created_at < p_before)
  order by ev.created_at desc
  limit least(greatest(coalesce(p_limit, 50), 1), 100);
end $$;

-- Renvoyer un événement (même id, même contenu) à l'adresse active.
create or replace function public.resend_webhook_event(p_event text)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare ev core.webhook_events; ep core.webhook_endpoints; did uuid; mid bigint;
begin
  select * into ev from core.webhook_events where id = p_event;
  if ev.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  perform core.require_role(ev.merchant_id, core.webhook_roles(ev.environment));
  if not core.hit_rate_limit('whsend:' || ev.merchant_id, (core.setting('webhook_manual_sends_per_merchant_per_hour'))::int, interval '1 hour') then
    raise exception using errcode = 'P0001', message = 'rate_limited'; end if;
  select * into ep from core.webhook_endpoints where merchant_id = ev.merchant_id and environment = ev.environment and disabled_at is null;
  if ep.id is null then raise exception using errcode = 'P0001', message = 'no_endpoint'; end if;
  if exists (select 1 from core.webhook_deliveries where event_id = ev.id and endpoint_id = ep.id and status = 'pending') then
    raise exception using errcode = 'P0001', message = 'delivery_pending'; end if;
  insert into core.webhook_deliveries (event_id, endpoint_id) values (ev.id, ep.id) returning id into did;
  select pgmq.send('webhooks', jsonb_build_object('delivery_id', did)) into mid;
  update core.webhook_deliveries set msg_id = mid where id = did;
  perform core.audit('user', auth.uid()::text, 'webhook_event.resent', 'merchant', ev.merchant_id::text, jsonb_build_object('event', ev.id), ev.environment);
end $$;

-- Événement de test « webhook.test » pour vérifier la réception et la signature.
create or replace function public.send_test_webhook(p_endpoint uuid)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare e core.webhook_endpoints := core.webhook_endpoint_for(p_endpoint);
begin
  if not core.hit_rate_limit('whsend:' || e.merchant_id, (core.setting('webhook_manual_sends_per_merchant_per_hour'))::int, interval '1 hour') then
    raise exception using errcode = 'P0001', message = 'rate_limited'; end if;
  return core.emit_webhook_event(e.merchant_id, e.environment, 'webhook.test', jsonb_build_object('message', 'Test Goblaire Pay'));
end $$;

-- ───────────────────────── Envoi (service_role uniquement, appelé par la fonction webhooks-dispatch)
create or replace function core.check_dispatch_token(p_token text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from vault.decrypted_secrets where name = 'webhook_dispatch_token'
                 and extensions.digest(decrypted_secret, 'sha256') = extensions.digest(coalesce(p_token, ''), 'sha256'))
$$;

-- Prend jusqu'à N envois dans la file (invisibles le temps de l'essai) et renvoie de quoi signer et envoyer.
create or replace function public.webhook_claim(p_token text, p_limit int)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare m record; d core.webhook_deliveries; e core.webhook_endpoints; ev core.webhook_events; out jsonb := '[]'::jsonb; secrets jsonb;
        vt int := (core.setting('webhook_timeout_seconds'))::int + 60;
begin
  if not core.check_dispatch_token(p_token) then raise exception using errcode = '42501', message = 'forbidden'; end if;
  for m in select * from pgmq.read('webhooks', vt, least(greatest(p_limit, 1), 50)) loop
    select * into d from core.webhook_deliveries where id = (m.message ->> 'delivery_id')::uuid for update;
    if d.id is null or d.status <> 'pending' then perform pgmq.delete('webhooks', m.msg_id); continue; end if;
    select * into e from core.webhook_endpoints where id = d.endpoint_id;
    if e.disabled_at is not null then
      update core.webhook_deliveries set status = 'canceled', finished_at = now(), next_attempt_at = null where id = d.id;
      perform pgmq.delete('webhooks', m.msg_id); continue;
    end if;
    select * into ev from core.webhook_events where id = d.event_id;
    select jsonb_agg(s.decrypted_secret order by s.id = e.secret_id desc) into secrets from vault.decrypted_secrets s
    where s.id = e.secret_id or (s.id = e.previous_secret_id and e.previous_secret_expires_at > now());
    out := out || jsonb_build_object('delivery_id', d.id, 'msg_id', m.msg_id, 'attempt', d.attempts + 1, 'url', e.url,
      'event_id', ev.id, 'event_type', ev.type, 'payload', ev.payload, 'secrets', secrets,
      'timeout_ms', (core.setting('webhook_timeout_seconds'))::int * 1000);
  end loop;
  return out;
end $$;

-- Résultat d'un essai : succès (2xx) → terminé ; sinon nouvelle tentative plus tard, ou échec définitif après 72 h.
create or replace function public.webhook_result(p_token text, p_delivery uuid, p_msg bigint, p_url text, p_http int, p_error text, p_ms int)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare d core.webhook_deliveries; ev core.webhook_events; delays jsonb := core.setting('webhook_retry_delays_minutes'); n int; delay int; nxt timestamptz;
begin
  if not core.check_dispatch_token(p_token) then raise exception using errcode = '42501', message = 'forbidden'; end if;
  select * into d from core.webhook_deliveries where id = p_delivery for update;
  if d.id is null or d.status <> 'pending' then return 'ignored'; end if;
  n := d.attempts + 1;
  insert into core.webhook_attempts (delivery_id, attempt, url, http_status, error, duration_ms)
  values (d.id, n, left(p_url, 500), p_http, left(p_error, 60), p_ms);
  if p_http between 200 and 299 then
    update core.webhook_deliveries set status = 'succeeded', attempts = n, last_http_status = p_http, last_error = null,
      finished_at = now(), next_attempt_at = null where id = d.id;
    perform pgmq.delete('webhooks', p_msg);
    return 'succeeded';
  end if;
  delay := coalesce((delays ->> least(n - 1, jsonb_array_length(delays) - 1))::int, 720);
  nxt := now() + make_interval(mins => delay);
  if nxt > d.created_at + make_interval(hours => (core.setting('webhook_retry_max_hours'))::int) then
    update core.webhook_deliveries set status = 'failed', attempts = n, last_http_status = p_http, last_error = left(p_error, 60),
      finished_at = now(), next_attempt_at = null where id = d.id;
    perform pgmq.archive('webhooks', p_msg);
    select * into ev from core.webhook_events where id = d.event_id;
    perform core.audit('system', 'webhooks', 'webhook_delivery.failed', 'merchant', ev.merchant_id::text,
      jsonb_build_object('event', ev.id, 'delivery', d.id, 'attempts', n), ev.environment);
    return 'failed';
  end if;
  update core.webhook_deliveries set attempts = n, last_http_status = p_http, last_error = left(p_error, 60), next_attempt_at = nxt where id = d.id;
  perform pgmq.set_vt('webhooks', p_msg, delay * 60);
  return 'retry';
end $$;

-- ───────────────────────── Planification
-- Toutes les 10 s : réveille la fonction d'envoi seulement s'il y a quelque chose à envoyer.
select cron.schedule('envoi-webhooks', '10 seconds', $$
  select net.http_post(
    url := core.setting('webhook_dispatch_url') #>> '{}',
    body := '{}'::jsonb,
    headers := jsonb_build_object('Content-Type', 'application/json',
      'X-Dispatch-Token', (select decrypted_secret from vault.decrypted_secrets where name = 'webhook_dispatch_token')),
    timeout_milliseconds := 60000)
  where exists (select 1 from pgmq.q_webhooks where vt <= now())
$$);

-- Chaque heure : anciens secrets expirés effacés du coffre ; événements au-delà de la durée de conservation effacés.
select cron.schedule('nettoyage-webhooks', '41 * * * *', $$
  with x as (update core.webhook_endpoints set previous_secret_id = null, previous_secret_expires_at = null
             where previous_secret_id is not null and previous_secret_expires_at < now() returning previous_secret_id)
  select 1;
  delete from vault.secrets s where s.name like 'webhook\_%' and s.description = 'Goblaire Pay : secret de signature de webhook'
    and not exists (select 1 from core.webhook_endpoints e where e.secret_id = s.id or e.previous_secret_id = s.id);
  delete from core.webhook_events where created_at < now() - make_interval(days => (core.setting('webhook_retention_days'))::int)
    and not exists (select 1 from core.webhook_deliveries d where d.event_id = core.webhook_events.id and d.status = 'pending');
  delete from pgmq.a_webhooks where archived_at < now() - interval '7 days';
$$);

-- ───────────────────────── Droits
revoke all on function core.valid_webhook_url(text), core.emit_webhook_event(uuid, public.environment, text, jsonb),
  core.wh_transactions(), core.wh_installments(), core.wh_refunds(), core.wh_checkout_events(), core.forbid_update(),
  core.webhook_roles(public.environment), core.new_webhook_secret(uuid), core.webhook_endpoint_for(uuid),
  core.check_dispatch_token(text) from public, anon, authenticated;
revoke all on function public.create_webhook_endpoint(uuid, public.environment, text), public.update_webhook_endpoint(uuid, text),
  public.rotate_webhook_secret(uuid), public.disable_webhook_endpoint(uuid), public.list_webhook_endpoints(uuid),
  public.list_webhook_events(uuid, public.environment, int, timestamptz), public.resend_webhook_event(text),
  public.send_test_webhook(uuid) from public, anon;
grant execute on function public.create_webhook_endpoint(uuid, public.environment, text), public.update_webhook_endpoint(uuid, text),
  public.rotate_webhook_secret(uuid), public.disable_webhook_endpoint(uuid), public.list_webhook_endpoints(uuid),
  public.list_webhook_events(uuid, public.environment, int, timestamptz), public.resend_webhook_event(text),
  public.send_test_webhook(uuid) to authenticated;
revoke all on function public.webhook_claim(text, int), public.webhook_result(text, uuid, bigint, text, int, text, int) from public, anon, authenticated;
grant execute on function public.webhook_claim(text, int), public.webhook_result(text, uuid, bigint, text, int, text, int) to service_role;
grant select on core.webhook_endpoints, core.webhook_events, core.webhook_deliveries, core.webhook_attempts to service_role;

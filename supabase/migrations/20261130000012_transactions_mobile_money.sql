-- Étape 5 (docs/plan-systeme.md), partie 1 : transactions, échéances, encaissement Mobile Money via pawaPay (sandbox).
-- Faits pawaPay (docs.pawapay.io, lus le 30/11/2026) : RDC = VODACOM_MPESA_COD, AIRTEL_COD, ORANGE_COD, en CDF et USD ;
-- Vodacom n'accepte AUCUNE décimale en CDF ; montants envoyés en unités principales (texte).
-- Chaîne de confiance reprise du projet meet : un dépôt n'est crédité qu'après RELECTURE chez pawaPay (GET /v2/deposits/{id}),
-- statut COMPLETED, montant et devise identiques ; un rappel (callback) ne crédite jamais rien par lui-même.

insert into core.settings (key, value, note) values
  ('pawapay_providers_cod', '["VODACOM_MPESA_COD", "AIRTEL_COD", "ORANGE_COD"]', 'docs.pawapay.io/v2/docs/providers, lu le 30/11/2026'),
  ('pawapay_api_base_sandbox', '"https://api.sandbox.pawapay.io"', 'docs.pawapay.io (repris du projet meet)'),
  ('pawapay_api_base_live', '"https://api.pawapay.io"', 'docs.pawapay.io ; jeton de production non fourni'),
  ('collect_requests_per_transaction_per_hour', '10', 'Valeur proposée');

create type public.transaction_status as enum ('authorized', 'paid', 'voided', 'refunded');
create type public.installment_status as enum ('due', 'pending', 'paid', 'failed');

create table public.transactions (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid not null references public.merchants (id) on delete restrict,
  environment public.environment not null,
  checkout_id uuid not null unique references public.checkouts (id) on delete restrict,
  order_id text not null check (length(order_id) between 1 and 100),
  customer_id uuid not null references public.customers (id) on delete restrict,
  currency public.currency not null,
  amount bigint not null check (amount > 0),
  amount_paid bigint not null default 0 check (amount_paid >= 0),
  plan_type public.plan_type not null,
  status public.transaction_status not null default 'authorized',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint paid_not_over check (amount_paid <= amount)
);
create index transactions_merchant_idx on public.transactions (merchant_id, environment, created_at desc);
create index transactions_customer_idx on public.transactions (customer_id);
create trigger transactions_touch before update on public.transactions for each row execute function core.touch_updated_at();
alter table public.transactions enable row level security;
create policy "membres du marchand ou client concerné lisent la transaction" on public.transactions
  for select to authenticated using (customer_id = (select auth.uid()) or (select core.is_member(merchant_id)));
grant select on public.transactions to authenticated;

create table public.installments (
  id uuid primary key default gen_random_uuid(),
  transaction_id uuid not null references public.transactions (id) on delete restrict,
  seq int not null check (seq between 1 and 24),
  due_date date not null,
  amount bigint not null check (amount > 0),
  status public.installment_status not null default 'due',
  paid_at timestamptz,
  unique (transaction_id, seq)
);
alter table public.installments enable row level security;
create policy "lecteurs de la transaction lisent ses échéances" on public.installments
  for select to authenticated using (exists (select 1 from public.transactions t where t.id = transaction_id
    and (t.customer_id = (select auth.uid()) or core.is_member(t.merchant_id))));
grant select on public.installments to authenticated;

-- Chaque demande de paiement envoyée à pawaPay (identifiant = depositId, UUID non devinable).
create table core.provider_payments (
  id uuid primary key,
  installment_id uuid not null references public.installments (id) on delete restrict,
  environment public.environment not null,
  provider text not null check (provider = 'pawapay'),
  mmo text not null,
  phone text not null check (phone ~ '^243[0-9]{9}$'),
  amount bigint not null check (amount > 0),
  currency public.currency not null,
  status text not null default 'initiated' check (status in ('initiated', 'accepted', 'rejected', 'completed', 'failed')),
  failure_code text,
  last_payload jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
-- Une seule demande en cours par échéance : pas de double débit si le marchand clique deux fois.
create unique index provider_payments_one_active on core.provider_payments (installment_id) where status in ('initiated', 'accepted');
create index provider_payments_installment_idx on core.provider_payments (installment_id);
alter table core.provider_payments enable row level security;

-- Configuration pawaPay pour un environnement (service_role uniquement). Jamais renvoyée au client.
create or replace function public.pawapay_config(p_env public.environment)
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'base', case when p_env = 'live' then core.setting('pawapay_api_base_live') #>> '{}' else core.setting('pawapay_api_base_sandbox') #>> '{}' end,
    'token', (select decrypted_secret from vault.decrypted_secrets where name = case when p_env = 'live' then 'pawapay_live_token' else 'pawapay_sandbox_token' end))
$$;

-- Autorisation : le marchand transforme un paiement confirmé (checkout_token) en transaction avec ses échéances.
create or replace function public.api_authorize(p_key uuid, p_body jsonb)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare k core.api_keys; c public.checkouts; t uuid; s jsonb;
begin
  select * into k from core.api_keys where id = p_key and revoked_at is null;
  if coalesce(p_body ->> 'checkout_token', '') !~ '^ct_[0-9a-f]{48}$' then raise exception using errcode = '22023', message = 'invalid_field:checkout_token'; end if;
  select * into c from public.checkouts where checkout_token_hash = extensions.digest(p_body ->> 'checkout_token', 'sha256') for update;
  if c.id is null or c.merchant_id <> k.merchant_id or c.environment <> k.environment then
    raise exception using errcode = 'P0002', message = 'checkout_not_found'; end if;
  if c.status <> 'confirmed' then raise exception using errcode = 'P0001', message = 'checkout_not_confirmed'; end if;
  if p_body ? 'order_id' and (p_body ->> 'order_id') <> c.order_id then raise exception using errcode = '22023', message = 'invalid_field:order_id'; end if;
  select id into t from public.transactions where checkout_id = c.id;
  if t is null then
    insert into public.transactions (merchant_id, environment, checkout_id, order_id, customer_id, currency, amount, plan_type)
    values (c.merchant_id, c.environment, c.id, c.order_id, c.customer_id, c.currency, c.total, (c.selected_plan ->> 'type')::public.plan_type)
    returning id into t;
    for s in select * from jsonb_array_elements(c.selected_plan -> 'schedule') loop
      insert into public.installments (transaction_id, seq, due_date, amount)
      values (t, (s ->> 'seq')::int, (s ->> 'due_date')::date, (s ->> 'amount')::bigint);
    end loop;
    perform core.audit('api_key', p_key::text, 'transaction.authorized', 'transaction', t::text, '{}'::jsonb, k.environment);
  end if;
  return public.api_get_transaction(p_key, t);
end $$;

create or replace function public.api_get_transaction(p_key uuid, p_transaction uuid)
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('object', 'transaction', 'id', t.id, 'status', t.status, 'environment', t.environment, 'order_id', t.order_id,
    'checkout_id', t.checkout_id, 'currency', t.currency, 'amount', t.amount, 'amount_paid', t.amount_paid, 'plan_type', t.plan_type,
    'created', t.created_at,
    'installments', (select jsonb_agg(jsonb_build_object('seq', i.seq, 'due_date', i.due_date, 'amount', i.amount, 'status', i.status, 'paid_at', i.paid_at) order by i.seq)
                     from public.installments i where i.transaction_id = t.id))
  from public.transactions t join core.api_keys k on k.id = p_key
  where t.id = p_transaction and t.merchant_id = k.merchant_id and t.environment = k.environment
$$;

-- Prépare une demande de paiement de la prochaine échéance non payée (service_role, appelée par l'API).
-- Renvoie ce qu'il faut envoyer à pawaPay ; la ligne est créée AVANT l'appel (statut initiated).
create or replace function public.collect_prepare(p_key uuid, p_transaction uuid, p_mmo text)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare k core.api_keys; t public.transactions; i public.installments; ph text; dep uuid := gen_random_uuid();
begin
  select * into k from core.api_keys where id = p_key and revoked_at is null;
  select * into t from public.transactions where id = p_transaction and merchant_id = k.merchant_id and environment = k.environment for update;
  if t.id is null then raise exception using errcode = 'P0002', message = 'transaction_not_found'; end if;
  if t.status <> 'authorized' then raise exception using errcode = 'P0001', message = 'transaction_' || t.status; end if;
  if not (core.setting('pawapay_providers_cod') ? coalesce(p_mmo, '')) then raise exception using errcode = '22023', message = 'invalid_field:provider'; end if;
  if not core.hit_rate_limit('collect:' || t.id, (core.setting('collect_requests_per_transaction_per_hour'))::int, interval '1 hour') then
    raise exception using errcode = 'P0001', message = 'rate_limited'; end if;
  select * into i from public.installments where transaction_id = t.id and status in ('due', 'failed') order by seq limit 1 for update;
  if i.id is null then raise exception using errcode = 'P0001', message = 'nothing_to_collect'; end if;
  if exists (select 1 from core.provider_payments where installment_id = i.id and status in ('initiated', 'accepted')) then
    raise exception using errcode = 'P0001', message = 'payment_in_progress'; end if;
  -- Vodacom M-Pesa n'accepte aucune décimale en CDF (docs pawaPay).
  if p_mmo = 'VODACOM_MPESA_COD' and t.currency = 'CDF' and i.amount % 100 <> 0 then
    raise exception using errcode = 'P0001', message = 'amount_needs_whole_francs'; end if;
  select ltrim(phone, '+') into ph from public.customers where id = t.customer_id;
  insert into core.provider_payments (id, installment_id, environment, provider, mmo, phone, amount, currency)
  values (dep, i.id, t.environment, 'pawapay', p_mmo, ph, i.amount, t.currency);
  update public.installments set status = 'pending' where id = i.id;
  perform core.audit('api_key', p_key::text, 'installment.collect_requested', 'transaction', t.id::text, jsonb_build_object('seq', i.seq, 'deposit', dep), t.environment);
  return jsonb_build_object('deposit_id', dep, 'environment', t.environment, 'seq', i.seq,
    'request', jsonb_build_object('depositId', dep,
      'amount', case when t.currency = 'CDF' and p_mmo = 'VODACOM_MPESA_COD' then (i.amount / 100)::text else to_char(i.amount / 100.0, 'FM999999999990.00') end,
      'currency', t.currency, 'payer', jsonb_build_object('type', 'MMO', 'accountDetails', jsonb_build_object('phoneNumber', ph, 'provider', p_mmo)),
      'clientReferenceId', left(t.order_id || ':' || i.seq, 64)));
end $$;

-- Résultat de l'envoi à pawaPay (accepté ou refusé tout de suite).
create or replace function public.collect_sent(p_deposit uuid, p_status text, p_payload jsonb)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare p core.provider_payments;
begin
  select * into p from core.provider_payments where id = p_deposit for update;
  if p.id is null or p.status <> 'initiated' then return; end if;
  if p_status in ('ACCEPTED', 'DUPLICATE_IGNORED') then
    update core.provider_payments set status = 'accepted', last_payload = p_payload, updated_at = now() where id = p.id;
  else
    update core.provider_payments set status = 'rejected', failure_code = coalesce(p_payload #>> '{failureReason,failureCode}', p_status), last_payload = p_payload, updated_at = now() where id = p.id;
    update public.installments set status = 'failed' where id = p.installment_id and status = 'pending';
  end if;
end $$;

-- Règlement après RELECTURE chez pawaPay (seule porte du crédit). Atomique et rejouable sans double crédit.
create or replace function public.collect_settle(p_deposit uuid, p_status text, p_data jsonb)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare p core.provider_payments; i public.installments; t public.transactions; amt bigint; lt uuid; a_cash uuid; a_merchant uuid;
begin
  select * into p from core.provider_payments where id = p_deposit for update;
  if p.id is null then return 'unknown'; end if;
  if p.status in ('completed', 'failed') then return 'already_' || p.status; end if;
  if p_status = 'FAILED' then
    update core.provider_payments set status = 'failed', failure_code = p_data #>> '{failureReason,failureCode}', last_payload = p_data, updated_at = now() where id = p.id;
    update public.installments set status = 'failed' where id = p.installment_id and status = 'pending';
    return 'failed';
  end if;
  if p_status <> 'COMPLETED' then return 'pending'; end if;
  -- Montant et devise confirmés par pawaPay doivent être EXACTEMENT ceux demandés.
  amt := round((p_data ->> 'amount')::numeric * 100);
  if (p_data ->> 'currency') is distinct from p.currency::text or amt is distinct from p.amount then
    perform core.audit('provider', 'pawapay', 'payment.amount_mismatch', 'deposit', p.id::text, jsonb_build_object('expected', p.amount, 'got', p_data ->> 'amount'));
    return 'mismatch';
  end if;
  select * into i from public.installments where id = p.installment_id for update;
  select * into t from public.transactions where id = i.transaction_id for update;
  update core.provider_payments set status = 'completed', last_payload = p_data, updated_at = now() where id = p.id;
  update public.installments set status = 'paid', paid_at = now() where id = i.id;
  update public.transactions set amount_paid = amount_paid + p.amount,
    status = case when amount_paid + p.amount >= amount then 'paid'::public.transaction_status else status end where id = t.id;
  -- Grand livre : argent reçu chez pawaPay (actif) / dû au marchand (passif). Frais pawaPay : à définir.
  insert into core.ledger_accounts (code, kind, owner_type, currency, environment)
  values ('provider:pawapay:' || t.environment || ':' || t.currency, 'asset', 'provider', t.currency, t.environment),
         ('merchant:' || t.merchant_id || ':payable:' || t.environment || ':' || t.currency, 'liability', 'merchant', t.currency, t.environment)
  on conflict (code) do nothing;
  select id into a_cash from core.ledger_accounts where code = 'provider:pawapay:' || t.environment || ':' || t.currency;
  select id into a_merchant from core.ledger_accounts where code = 'merchant:' || t.merchant_id || ':payable:' || t.environment || ':' || t.currency;
  insert into core.ledger_transactions (environment, kind, reference_type, reference_id) values (t.environment, 'installment_collected', 'deposit', p.id::text) returning id into lt;
  insert into core.ledger_entries (transaction_id, account_id, direction, amount, currency) values (lt, a_cash, 'D', p.amount, t.currency), (lt, a_merchant, 'C', p.amount, t.currency);
  perform core.audit('provider', 'pawapay', 'installment.paid', 'transaction', t.id::text, jsonb_build_object('seq', i.seq, 'deposit', p.id), t.environment);
  return 'completed';
end $$;

-- Demandes encore en attente d'une transaction (pour relire leur statut chez pawaPay).
create or replace function public.pending_deposits(p_transaction uuid)
returns table (deposit_id uuid, environment public.environment) language sql stable security definer set search_path = '' as $$
  select p.id, p.environment from core.provider_payments p join public.installments i on i.id = p.installment_id
  where i.transaction_id = p_transaction and p.status in ('initiated', 'accepted')
$$;

revoke all on function public.pawapay_config(public.environment), public.api_authorize(uuid, jsonb), public.api_get_transaction(uuid, uuid),
  public.collect_prepare(uuid, uuid, text), public.collect_sent(uuid, text, jsonb), public.collect_settle(uuid, text, jsonb),
  public.pending_deposits(uuid) from public, anon, authenticated;
grant execute on function public.pawapay_config(public.environment), public.api_authorize(uuid, jsonb), public.api_get_transaction(uuid, uuid),
  public.collect_prepare(uuid, uuid, text), public.collect_sent(uuid, text, jsonb), public.collect_settle(uuid, text, jsonb),
  public.pending_deposits(uuid) to service_role;
grant select, insert, update on core.provider_payments to service_role;

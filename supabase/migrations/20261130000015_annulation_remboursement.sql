-- Étape 5, partie 2 : annulation (void), remboursements pawaPay, échéances en retard.
-- Faits pawaPay (docs.pawapay.io/v2/docs/refunds, lus le 30/11/2026) : POST /v2/refunds {refundId, depositId, [amount, currency]} ;
-- remboursement total ou partiel d'un dépôt payé, plusieurs partiels possibles sans dépasser le dépôt ;
-- un seul remboursement à la fois par dépôt (REFUND_IN_PROGRESS) ; aucune action du client ; décimales selon l'opérateur.
-- Règles commerciales (montant à rembourser après annulation, pénalités) : décidées par le marchand à chaque fois ; rien d'automatique.

alter type public.installment_status add value if not exists 'canceled';
alter table public.transactions add column amount_refunded bigint not null default 0 check (amount_refunded >= 0);
alter table public.transactions add constraint refunded_not_over check (amount_refunded <= amount_paid);

create table core.provider_refunds (
  id uuid primary key,                         -- refundId envoyé à pawaPay, enregistré AVANT l'appel
  deposit_id uuid not null references core.provider_payments (id) on delete restrict,
  transaction_id uuid not null references public.transactions (id) on delete restrict,
  environment public.environment not null,
  amount bigint not null check (amount > 0),
  currency public.currency not null,
  status text not null default 'initiated' check (status in ('initiated', 'accepted', 'rejected', 'completed', 'failed')),
  failure_code text,
  last_payload jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index provider_refunds_one_active on core.provider_refunds (deposit_id) where status in ('initiated', 'accepted');
create index provider_refunds_transaction_idx on core.provider_refunds (transaction_id);
alter table core.provider_refunds enable row level security;
grant select, insert, update on core.provider_refunds to service_role;

-- Montant déjà engagé en remboursement (terminé ou en cours) pour un dépôt.
create or replace function core.deposit_refunded(p_deposit uuid) returns bigint
language sql stable security definer set search_path = '' as $$
  select coalesce(sum(amount), 0) from core.provider_refunds where deposit_id = p_deposit and status in ('initiated', 'accepted', 'completed')
$$;

-- Annulation : les échéances non payées sont annulées, plus aucune demande de paiement possible.
-- Ce qui a déjà été encaissé n'est PAS remboursé automatiquement : le marchand décide du montant avec /refund.
create or replace function public.api_void(p_key uuid, p_transaction uuid)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare k core.api_keys; t public.transactions;
begin
  select * into k from core.api_keys where id = p_key and revoked_at is null;
  select * into t from public.transactions where id = p_transaction and merchant_id = k.merchant_id and environment = k.environment for update;
  if t.id is null then raise exception using errcode = 'P0002', message = 'transaction_not_found'; end if;
  if t.status <> 'authorized' then raise exception using errcode = 'P0001', message = 'transaction_' || t.status; end if;
  if core.transaction_has_pending_payment(t.id) then raise exception using errcode = 'P0001', message = 'payment_in_progress'; end if;
  update public.installments set status = 'canceled' where transaction_id = t.id and status in ('due', 'failed');
  update public.transactions set status = 'voided' where id = t.id;
  perform core.audit('api_key', p_key::text, 'transaction.voided', 'transaction', t.id::text, jsonb_build_object('amount_paid', t.amount_paid), t.environment);
  return public.api_get_transaction(p_key, t.id);
end $$;

-- Remboursement d'un montant (total ou partiel) : réparti sur les dépôts payés, du plus récent au plus ancien.
-- Renvoie la liste des demandes à envoyer à pawaPay (une par dépôt), enregistrées AVANT l'envoi.
create or replace function public.refund_prepare(p_key uuid, p_transaction uuid, p_amount bigint)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare k core.api_keys; t public.transactions; left_to bigint; d record; part bigint; rid uuid; reqs jsonb := '[]'::jsonb; avail bigint;
begin
  select * into k from core.api_keys where id = p_key and revoked_at is null;
  select * into t from public.transactions where id = p_transaction and merchant_id = k.merchant_id and environment = k.environment for update;
  if t.id is null then raise exception using errcode = 'P0002', message = 'transaction_not_found'; end if;
  if t.status not in ('authorized', 'paid', 'voided') then raise exception using errcode = 'P0001', message = 'transaction_' || t.status; end if;
  if core.transaction_has_pending_payment(t.id) then raise exception using errcode = 'P0001', message = 'payment_in_progress'; end if;
  if exists (select 1 from core.provider_refunds where transaction_id = t.id and status in ('initiated', 'accepted')) then
    raise exception using errcode = 'P0001', message = 'refund_in_progress'; end if;
  select coalesce(sum(p.amount - core.deposit_refunded(p.id)), 0) into avail
  from core.provider_payments p join public.installments i on i.id = p.installment_id where i.transaction_id = t.id and p.status = 'completed';
  if p_amount is null then p_amount := avail; end if;                   -- sans montant : tout ce qui reste
  if p_amount <= 0 or p_amount > avail then raise exception using errcode = '22023', message = 'invalid_field:amount'; end if;
  left_to := p_amount;
  for d in select p.* from core.provider_payments p join public.installments i on i.id = p.installment_id
           where i.transaction_id = t.id and p.status = 'completed' order by i.seq desc loop
    exit when left_to = 0;
    part := least(left_to, d.amount - core.deposit_refunded(d.id));
    continue when part <= 0;
    -- Vodacom M-Pesa : aucune décimale en CDF.
    if d.mmo = 'VODACOM_MPESA_COD' and d.currency = 'CDF' and part % 100 <> 0 then
      raise exception using errcode = 'P0001', message = 'amount_needs_whole_francs'; end if;
    rid := gen_random_uuid();
    insert into core.provider_refunds (id, deposit_id, transaction_id, environment, amount, currency)
    values (rid, d.id, t.id, t.environment, part, d.currency);
    reqs := reqs || jsonb_build_object('refundId', rid, 'depositId', d.id, 'currency', d.currency,
      'amount', case when d.currency = 'CDF' and d.mmo = 'VODACOM_MPESA_COD' then (part / 100)::text else to_char(part / 100.0, 'FM999999999990.00') end);
    left_to := left_to - part;
  end loop;
  perform core.audit('api_key', p_key::text, 'transaction.refund_requested', 'transaction', t.id::text, jsonb_build_object('amount', p_amount), t.environment);
  return jsonb_build_object('environment', t.environment, 'amount', p_amount, 'requests', reqs);
end $$;

create or replace function public.refund_sent(p_refund uuid, p_status text, p_payload jsonb)
returns void language plpgsql volatile security definer set search_path = '' as $$
begin
  if p_status = 'ACCEPTED' or p_status = 'DUPLICATE_IGNORED' then
    update core.provider_refunds set status = 'accepted', last_payload = p_payload, updated_at = now() where id = p_refund and status = 'initiated';
  else
    update core.provider_refunds set status = 'rejected', failure_code = coalesce(p_payload #>> '{rejectionReason,rejectionCode}', p_status),
      last_payload = p_payload, updated_at = now() where id = p_refund and status = 'initiated';
  end if;
end $$;

-- Règlement d'un remboursement après RELECTURE chez pawaPay (montant et devise vérifiés, sans double écriture).
create or replace function public.refund_settle(p_refund uuid, p_status text, p_data jsonb)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare r core.provider_refunds; t public.transactions; amt bigint; lt uuid; a_cash uuid; a_merchant uuid;
begin
  select * into r from core.provider_refunds where id = p_refund for update;
  if r.id is null then return 'unknown'; end if;
  if r.status in ('completed', 'failed', 'rejected') then return 'already_' || r.status; end if;
  if p_status = 'FAILED' then
    update core.provider_refunds set status = 'failed', failure_code = p_data #>> '{failureReason,failureCode}', last_payload = p_data, updated_at = now() where id = r.id;
    return 'failed';
  end if;
  if p_status <> 'COMPLETED' then return 'pending'; end if;
  amt := round((p_data ->> 'amount')::numeric * 100);
  if (p_data ->> 'currency') is distinct from r.currency::text or amt is distinct from r.amount then
    perform core.audit('provider', 'pawapay', 'refund.amount_mismatch', 'refund', r.id::text, jsonb_build_object('expected', r.amount, 'got', p_data ->> 'amount'));
    return 'mismatch';
  end if;
  select * into t from public.transactions where id = r.transaction_id for update;
  update core.provider_refunds set status = 'completed', last_payload = p_data, updated_at = now() where id = r.id;
  update public.transactions set amount_refunded = amount_refunded + r.amount,
    status = case when amount_refunded + r.amount >= amount_paid then 'refunded'::public.transaction_status else status end where id = t.id;
  -- Grand livre : la dette envers le marchand diminue, l'argent sort de chez pawaPay.
  select id into a_cash from core.ledger_accounts where code = 'provider:pawapay:' || t.environment || ':' || t.currency;
  select id into a_merchant from core.ledger_accounts where code = 'merchant:' || t.merchant_id || ':payable:' || t.environment || ':' || t.currency;
  insert into core.ledger_transactions (environment, kind, reference_type, reference_id) values (t.environment, 'refund', 'refund', r.id::text) returning id into lt;
  insert into core.ledger_entries (transaction_id, account_id, direction, amount, currency) values (lt, a_merchant, 'D', r.amount, t.currency), (lt, a_cash, 'C', r.amount, t.currency);
  perform core.audit('provider', 'pawapay', 'refund.completed', 'transaction', t.id::text, jsonb_build_object('refund', r.id, 'amount', r.amount), t.environment);
  return 'completed';
end $$;

create or replace function public.pending_refunds(p_transaction uuid)
returns table (refund_id uuid, environment public.environment) language sql stable security definer set search_path = '' as $$
  select id, environment from core.provider_refunds where transaction_id = p_transaction and status in ('initiated', 'accepted')
$$;

-- Lecture enrichie : montant remboursé, échéance en retard (date passée dans le fuseau du marchand, non payée).
create or replace function public.api_get_transaction(p_key uuid, p_transaction uuid)
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('object', 'transaction', 'id', t.id, 'status', t.status, 'environment', t.environment, 'order_id', t.order_id,
    'checkout_id', t.checkout_id, 'currency', t.currency, 'amount', t.amount, 'amount_paid', t.amount_paid, 'amount_refunded', t.amount_refunded,
    'plan_type', t.plan_type, 'created', t.created_at,
    'installments', (select jsonb_agg(jsonb_build_object('seq', i.seq, 'due_date', i.due_date, 'amount', i.amount, 'status', i.status, 'paid_at', i.paid_at,
                       'overdue', i.status in ('due', 'failed') and i.due_date < (now() at time zone coalesce(mp.timezone, 'Africa/Kinshasa'))::date) order by i.seq)
                     from public.installments i where i.transaction_id = t.id),
    'refunds', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'amount', r.amount, 'status', r.status, 'failure_code', r.failure_code, 'created', r.created_at) order by r.created_at), '[]'::jsonb)
                from core.provider_refunds r where r.transaction_id = t.id))
  from public.transactions t join core.api_keys k on k.id = p_key
  left join core.merchant_plans mp on mp.merchant_id = t.merchant_id and mp.plan_type = t.plan_type
  where t.id = p_transaction and t.merchant_id = k.merchant_id and t.environment = k.environment
$$;

-- La fonction de rappel relit aussi les remboursements (relecture planifiée ci-dessous).
create or replace function public.pawapay_pending_refund_env(p_refund uuid, p_ip text)
returns public.environment language plpgsql volatile security definer set search_path = '' as $$
declare e public.environment;
begin
  if not core.hit_rate_limit('pawapay_cb:' || coalesce(p_ip, 'unknown'), (core.setting('pawapay_callback_requests_per_ip_per_minute'))::int, interval '1 minute') then
    raise exception using errcode = 'P0001', message = 'rate_limited'; end if;
  select environment into e from core.provider_refunds where id = p_refund and status in ('initiated', 'accepted');
  return e;
end $$;

select cron.schedule('relecture-remboursements-pawapay', '* * * * *', $$
  select net.http_post(
    url := 'https://pndadmwzujhbaqhfvdmf.supabase.co/functions/v1/pawapay-callback',
    body := jsonb_build_object('refundId', r.id),
    headers := '{"Content-Type": "application/json"}'::jsonb,
    timeout_milliseconds := 20000)
  from core.provider_refunds r
  where r.status in ('initiated', 'accepted')
    and r.updated_at < now() - make_interval(mins => (core.setting('pawapay_recheck_after_minutes'))::int)
  limit 50
$$);

revoke all on function public.api_void(uuid, uuid), public.refund_prepare(uuid, uuid, bigint), public.refund_sent(uuid, text, jsonb),
  public.refund_settle(uuid, text, jsonb), public.pending_refunds(uuid), public.api_get_transaction(uuid, uuid),
  public.pawapay_pending_refund_env(uuid, text), core.deposit_refunded(uuid) from public, anon, authenticated;
grant execute on function public.api_void(uuid, uuid), public.refund_prepare(uuid, uuid, bigint), public.refund_sent(uuid, text, jsonb),
  public.refund_settle(uuid, text, jsonb), public.pending_refunds(uuid), public.api_get_transaction(uuid, uuid),
  public.pawapay_pending_refund_env(uuid, text) to service_role;

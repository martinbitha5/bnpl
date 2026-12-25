-- Étape 10 (docs/plan-systeme.md) : litiges, preuves en PDF, décision, écritures.
-- Règles reprises TELLES QUELLES de ce qui est déjà publié (rien de nouveau inventé) :
-- - doc développeur « Litiges » : statuts action_required, under_review, won, lost, partially_lost ; motifs not_received,
--   not_as_described, wrong_amount, cancellation_not_processed, refund_not_processed, unrecognized ; preuves PDF 11 Mo
--   via POST /files puis POST /disputes/{id}/evidence (file_ids[], comment, delivery) ; POST /disputes/{id}/accept ;
--   webhooks dispute.opened / updated / resolved ; « tant qu'un litige est ouvert, la transaction ne peut pas être
--   remboursée par l'API » (403 transaction_disputed) ; lien de téléchargement d'un fichier valable 15 min ;
-- - centre d'aide « Ouvrir un litige » : 60 jours après l'achat, le marchand a 15 jours pour répondre, échéances
--   suspendues pendant l'examen ; décision en faveur du client = remboursement ; en faveur du marchand = le calendrier
--   reprend. Ces délais sont des RÉGLAGES (valeurs publiées, à confirmer avec le juriste).
-- Décision de l'équipe = geste d'argent : proposée par une personne, confirmée par une autre (cahier-securite §4).
-- Le remboursement qui suit une décision passe par le même chemin que les autres (pawaPay, relecture, grand livre).

insert into core.settings (key, value, note) values
  ('dispute_window_days', '60', 'Publié dans le centre d''aide (« Ouvrir un litige ») ; à confirmer avec le juriste'),
  ('dispute_merchant_response_days', '15', 'Publié dans le centre d''aide ; la doc développeur dit « délai à définir »'),
  ('dispute_file_max_bytes', '11534336', 'Doc développeur : PDF de 11 Mo maximum'),
  ('dispute_file_link_seconds', '900', 'Doc développeur : lien de téléchargement valable 15 minutes'),
  ('disputes_per_customer_per_day', '5', 'Valeur proposée');

create type public.dispute_status as enum ('action_required', 'under_review', 'won', 'lost', 'partially_lost');
create type public.dispute_reason as enum ('not_received', 'not_as_described', 'wrong_amount', 'cancellation_not_processed',
  'refund_not_processed', 'unrecognized');

-- ───────────────────────── Stockage privé des preuves (aucun accès direct depuis un navigateur)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('dispute-files', 'dispute-files', false, 11534336, array['application/pdf']);

create table core.files (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  environment public.environment not null,
  purpose text not null check (purpose in ('dispute_evidence')),
  storage_path text not null unique,
  content_type text not null check (content_type = 'application/pdf'),
  size_bytes int not null check (size_bytes > 0),
  sha256 bytea not null,
  created_at timestamptz not null default now()
);
create index files_merchant_idx on core.files (merchant_id, environment, created_at desc);
alter table core.files enable row level security;

-- ───────────────────────── Litiges
create table core.disputes (
  id uuid primary key default gen_random_uuid(),
  transaction_id uuid not null references public.transactions (id) on delete restrict,
  merchant_id uuid not null references public.merchants (id) on delete restrict,
  environment public.environment not null,
  customer_id uuid not null references public.customers (id) on delete restrict,
  reason public.dispute_reason not null,
  description text not null check (length(description) between 10 and 2000),
  amount bigint not null check (amount > 0),
  currency public.currency not null,
  status public.dispute_status not null default 'action_required',
  response_due_by timestamptz not null,
  merchant_responded_at timestamptz,
  merchant_accepted boolean not null default false,
  proposed_outcome public.dispute_status check (proposed_outcome in ('won', 'lost', 'partially_lost')),
  proposed_amount bigint check (proposed_amount >= 0),
  proposed_comment text check (length(proposed_comment) <= 2000),
  proposed_by uuid references auth.users (id),
  customer_won_amount bigint check (customer_won_amount >= 0),
  decided_by uuid references auth.users (id),
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);
create unique index disputes_one_open on core.disputes (transaction_id) where status in ('action_required', 'under_review');
create index disputes_merchant_idx on core.disputes (merchant_id, environment, created_at desc);
create index disputes_customer_idx on core.disputes (customer_id);
create index disputes_due_idx on core.disputes (response_due_by) where status = 'action_required';
create index disputes_proposed_by_idx on core.disputes (proposed_by);
create index disputes_decided_by_idx on core.disputes (decided_by);
alter table core.disputes enable row level security;

-- Historique et preuves : ajout seul.
create table core.dispute_events (
  id bigint generated always as identity primary key,
  dispute_id uuid not null references core.disputes (id) on delete restrict,
  type text not null check (length(type) between 3 and 60),
  actor_type text not null check (actor_type in ('customer', 'merchant', 'staff', 'system')),
  actor_id text,
  at timestamptz not null default now(),
  details jsonb not null default '{}'::jsonb
);
create index dispute_events_dispute_idx on core.dispute_events (dispute_id);
create trigger dispute_events_append_only before update or delete on core.dispute_events for each row execute function core.forbid_change();
alter table core.dispute_events enable row level security;

create table core.dispute_evidence (
  id uuid primary key default gen_random_uuid(),
  dispute_id uuid not null references core.disputes (id) on delete restrict,
  submitted_by text not null check (submitted_by in ('customer', 'merchant')),
  comment text not null check (length(comment) between 3 and 5000),
  delivery jsonb,
  file_ids uuid[] not null default '{}',
  created_at timestamptz not null default now()
);
create index dispute_evidence_dispute_idx on core.dispute_evidence (dispute_id);
create trigger dispute_evidence_append_only before update or delete on core.dispute_evidence for each row execute function core.forbid_change();
alter table core.dispute_evidence enable row level security;

alter table core.money_approvals drop constraint money_approvals_object_type_check;
alter table core.money_approvals add constraint money_approvals_object_type_check
  check (object_type in ('fee_rule', 'payout', 'issue', 'bank_confirmation', 'dispute'));

-- ───────────────────────── Litige ouvert = argent gelé sur la transaction
create or replace function core.transaction_disputed(p_transaction uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from core.disputes where transaction_id = p_transaction and status in ('action_required', 'under_review'))
$$;

-- Aucun encaissement (échéances suspendues) ni remboursement à l'initiative du marchand pendant un litige ouvert.
-- Seul le remboursement décidé dans le litige passe (marqué par un réglage local à la transaction SQL).
create or replace function core.block_money_on_dispute() returns trigger
language plpgsql security definer set search_path = '' as $$
declare tid uuid;
begin
  if tg_table_name = 'provider_payments' then
    select transaction_id into tid from public.installments where id = new.installment_id;
  else
    tid := new.transaction_id;
    if current_setting('gp.dispute_refund', true) = tid::text then return new; end if;
  end if;
  if core.transaction_disputed(tid) then raise exception using errcode = '42501', message = 'transaction_disputed'; end if;
  return new;
end $$;
create trigger provider_payments_dispute_block before insert on core.provider_payments for each row execute function core.block_money_on_dispute();
create trigger provider_refunds_dispute_block before insert on core.provider_refunds for each row execute function core.block_money_on_dispute();

-- Pas de versement au marchand de l'argent d'une transaction en litige.
create or replace function core.payout_candidates(p_merchant uuid, p_env public.environment, p_currency public.currency)
returns table (transaction_id uuid, kind text, gross bigint)
language sql stable security definer set search_path = '' as $$
  with settled as (
    select i.transaction_id, sum(i.gross) s
    from core.payout_items i join core.payouts p on p.id = i.payout_id
    where p.status not in ('failed', 'canceled') and i.transaction_id is not null
      and p.id::text is distinct from nullif(current_setting('gp.exclude_payout', true), '')
    group by i.transaction_id
  )
  select t.id,
         case when st.s is null then 'transaction' else 'adjustment' end,
         (case when t.status in ('paid', 'refunded') then t.amount_paid - t.amount_refunded else 0 end) - coalesce(st.s, 0)
  from public.transactions t
  left join settled st on st.transaction_id = t.id
  where t.merchant_id = p_merchant and t.environment = p_env and t.currency = p_currency
    and (t.status in ('paid', 'refunded') or st.s is not null)
    and not core.transaction_has_pending_payment(t.id)
    and not exists (select 1 from core.provider_refunds r where r.transaction_id = t.id and r.status in ('initiated', 'accepted'))
    and not core.transaction_disputed(t.id)
    and (case when t.status in ('paid', 'refunded') then t.amount_paid - t.amount_refunded else 0 end) - coalesce(st.s, 0) <> 0
$$;

-- Remboursement décidé dans un litige : mêmes règles que refund_prepare (réparti sur les dépôts payés, du plus récent
-- au plus ancien, Vodacom sans décimale en CDF), enregistré AVANT l'envoi ; envoyé par la fonction payouts-v1.
create or replace function core.dispute_refund(p_dispute uuid, p_amount bigint) returns void
language plpgsql volatile security definer set search_path = '' as $$
declare dsp core.disputes; t public.transactions; left_to bigint; d record; part bigint; avail bigint;
begin
  select * into dsp from core.disputes where id = p_dispute;
  select * into t from public.transactions where id = dsp.transaction_id for update;
  if core.transaction_has_pending_payment(t.id) then raise exception using errcode = 'P0001', message = 'payment_in_progress'; end if;
  if exists (select 1 from core.provider_refunds where transaction_id = t.id and status in ('initiated', 'accepted')) then
    raise exception using errcode = 'P0001', message = 'refund_in_progress'; end if;
  select coalesce(sum(p.amount - core.deposit_refunded(p.id)), 0) into avail
  from core.provider_payments p join public.installments i on i.id = p.installment_id where i.transaction_id = t.id and p.status = 'completed';
  if p_amount <= 0 or p_amount > avail then raise exception using errcode = '22023', message = 'invalid_field:amount'; end if;
  perform set_config('gp.dispute_refund', t.id::text, true);
  left_to := p_amount;
  for d in select p.* from core.provider_payments p join public.installments i on i.id = p.installment_id
           where i.transaction_id = t.id and p.status = 'completed' order by i.seq desc loop
    exit when left_to = 0;
    part := least(left_to, d.amount - core.deposit_refunded(d.id));
    continue when part <= 0;
    if d.mmo = 'VODACOM_MPESA_COD' and d.currency = 'CDF' and part % 100 <> 0 then
      raise exception using errcode = 'P0001', message = 'amount_needs_whole_francs'; end if;
    insert into core.provider_refunds (id, deposit_id, transaction_id, environment, amount, currency)
    values (gen_random_uuid(), d.id, t.id, t.environment, part, d.currency);
    left_to := left_to - part;
  end loop;
  perform set_config('gp.dispute_refund', '', true);
  perform core.audit('system', 'disputes', 'transaction.refund_requested', 'transaction', t.id::text, jsonb_build_object('amount', p_amount, 'dispute', p_dispute), t.environment);
end $$;

-- Remboursements enregistrés en base sans avoir encore été envoyés à pawaPay (décisions de litige) : pris par payouts-v1.
create or replace function public.refunds_claim(p_token text)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare out jsonb;
begin
  if not core.check_payouts_token(p_token) then raise exception using errcode = '42501', message = 'forbidden'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('refund_id', r.id, 'environment', r.environment, 'request', jsonb_build_object(
      'refundId', r.id, 'depositId', r.deposit_id, 'currency', r.currency,
      'amount', case when r.currency = 'CDF' and p.mmo = 'VODACOM_MPESA_COD' then (r.amount / 100)::text
                     else to_char(r.amount / 100.0, 'FM999999999990.00') end))), '[]'::jsonb) into out
  from core.provider_refunds r join core.provider_payments p on p.id = r.deposit_id
  where r.status = 'initiated' and r.last_payload is null and r.created_at < now() - interval '20 seconds'
    and (r.environment = 'sandbox' or exists (select 1 from vault.secrets where name = 'pawapay_live_token'));
  return out;
end $$;

create or replace function public.refund_sent_internal(p_token text, p_refund uuid, p_status text, p_payload jsonb)
returns void language plpgsql volatile security definer set search_path = '' as $$
begin
  if not core.check_payouts_token(p_token) then raise exception using errcode = '42501', message = 'forbidden'; end if;
  perform public.refund_sent(p_refund, p_status, p_payload);
end $$;

-- ───────────────────────── Événements et webhooks
create or replace function core.dispute_json(p_dispute uuid, p_full boolean) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_strip_nulls(jsonb_build_object('object', 'dispute', 'id', d.id, 'transaction_id', d.transaction_id, 'order_id', t.order_id,
    'status', d.status, 'reason', d.reason, 'amount', d.amount, 'currency', d.currency,
    'response_due_by', to_char(d.response_due_by at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
    'customer_won_amount', d.customer_won_amount, 'merchant_accepted', d.merchant_accepted,
    'created', to_char(d.created_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
    'resolved', to_char(d.resolved_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
    'customer_description', case when p_full then d.description end,
    'evidence', case when p_full then (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('submitted_by', e.submitted_by,
        'comment', e.comment, 'delivery', e.delivery,
        'file_ids', case when e.submitted_by = 'merchant' then to_jsonb(e.file_ids) end,
        'created', to_char(e.created_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'))) order by e.created_at), '[]'::jsonb)
      from core.dispute_evidence e where e.dispute_id = d.id) end,
    'transition_logs', case when p_full then (select jsonb_agg(jsonb_build_object('type', v.type, 'by', v.actor_type,
        'created', to_char(v.at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')) order by v.id) from core.dispute_events v where v.dispute_id = d.id) end))
  from core.disputes d join public.transactions t on t.id = d.transaction_id where d.id = p_dispute
$$;

create or replace function core.dispute_log(p_dispute uuid, p_type text, p_actor_type text, p_actor text, p_details jsonb, p_webhook text)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare d core.disputes;
begin
  select * into d from core.disputes where id = p_dispute;
  insert into core.dispute_events (dispute_id, type, actor_type, actor_id, details) values (p_dispute, p_type, p_actor_type, p_actor, coalesce(p_details, '{}'::jsonb));
  if p_webhook is not null then
    perform core.emit_webhook_event(d.merchant_id, d.environment, p_webhook, core.dispute_json(d.id, false) - 'object');
  end if;
end $$;

-- ───────────────────────── Client : ouvrir un litige (espace client, connexion par SMS à venir)
create or replace function public.customer_open_dispute(p_transaction uuid, p_reason public.dispute_reason, p_description text)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); t public.transactions; amt bigint; did uuid;
begin
  if uid is null then raise exception using errcode = '42501', message = 'not_authenticated'; end if;
  if not core.hit_rate_limit('dispute_open:' || uid, (core.setting('disputes_per_customer_per_day'))::int, interval '1 day') then
    raise exception using errcode = 'P0001', message = 'rate_limited'; end if;
  if coalesce(length(btrim(p_description)), 0) not between 10 and 2000 then raise exception using errcode = '22023', message = 'invalid_field:description'; end if;
  select * into t from public.transactions where id = p_transaction and customer_id = uid for update;
  if t.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;   -- jamais la transaction d'un autre
  if t.created_at < now() - make_interval(days => (core.setting('dispute_window_days'))::int) then
    raise exception using errcode = 'P0001', message = 'dispute_window_closed'; end if;
  amt := t.amount_paid - t.amount_refunded;
  if amt <= 0 then raise exception using errcode = 'P0001', message = 'nothing_paid'; end if;
  if core.transaction_disputed(t.id) then raise exception using errcode = 'P0001', message = 'dispute_already_open'; end if;
  if core.transaction_has_pending_payment(t.id) then raise exception using errcode = 'P0001', message = 'payment_in_progress'; end if;
  insert into core.disputes (transaction_id, merchant_id, environment, customer_id, reason, description, amount, currency, response_due_by)
  values (t.id, t.merchant_id, t.environment, uid, p_reason, btrim(p_description), amt, t.currency,
          now() + make_interval(days => (core.setting('dispute_merchant_response_days'))::int))
  returning id into did;
  perform core.audit('user', uid::text, 'dispute.opened', 'transaction', t.id::text, jsonb_build_object('dispute', did, 'reason', p_reason), t.environment);
  perform core.dispute_log(did, 'opened', 'customer', uid::text, jsonb_build_object('reason', p_reason), 'dispute.opened');
  return jsonb_build_object('dispute_id', did, 'status', 'action_required', 'amount', amt, 'currency', t.currency,
    'merchant_response_due_by', now() + make_interval(days => (core.setting('dispute_merchant_response_days'))::int));
end $$;

create or replace function public.customer_add_dispute_comment(p_dispute uuid, p_comment text)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); d core.disputes;
begin
  if uid is null then raise exception using errcode = '42501', message = 'not_authenticated'; end if;
  if coalesce(length(btrim(p_comment)), 0) not between 3 and 5000 then raise exception using errcode = '22023', message = 'invalid_field:comment'; end if;
  select * into d from core.disputes where id = p_dispute and customer_id = uid;
  if d.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if d.status not in ('action_required', 'under_review') then raise exception using errcode = 'P0001', message = 'dispute_closed'; end if;
  if not core.hit_rate_limit('dispute_comment:' || uid, 20, interval '1 day') then raise exception using errcode = 'P0001', message = 'rate_limited'; end if;
  insert into core.dispute_evidence (dispute_id, submitted_by, comment) values (d.id, 'customer', btrim(p_comment));
  perform core.dispute_log(d.id, 'customer_evidence', 'customer', uid::text, '{}'::jsonb, null);
end $$;

create or replace function public.customer_disputes()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare uid uuid := (select auth.uid());
begin
  if uid is null then raise exception using errcode = '42501', message = 'not_authenticated'; end if;
  return coalesce((select jsonb_agg(core.dispute_json(d.id, false) || jsonb_build_object('merchant',
      (select coalesce(m.trade_name, m.legal_name) from public.merchants m where m.id = d.merchant_id)) order by d.created_at desc)
    from core.disputes d where d.customer_id = uid), '[]'::jsonb);
end $$;

-- ───────────────────────── Marchand (API, service_role) : lire, répondre, accepter
create or replace function public.api_list_disputes(p_key uuid, p_status text, p_limit int)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare k core.api_keys;
begin
  select * into k from core.api_keys where id = p_key and revoked_at is null;
  if p_status is not null and p_status not in ('action_required', 'under_review', 'won', 'lost', 'partially_lost') then
    raise exception using errcode = '22023', message = 'invalid_field:status'; end if;
  return jsonb_build_object('object', 'list', 'data', coalesce((select jsonb_agg(core.dispute_json(d.id, false) order by d.created_at desc)
    from (select id, created_at from core.disputes where merchant_id = k.merchant_id and environment = k.environment
            and (p_status is null or status::text = p_status) order by created_at desc limit least(greatest(coalesce(p_limit, 50), 1), 100)) d), '[]'::jsonb));
end $$;

create or replace function public.api_get_dispute(p_key uuid, p_dispute uuid)
returns jsonb language sql stable security definer set search_path = '' as $$
  select core.dispute_json(d.id, true) from core.disputes d join core.api_keys k on k.id = p_key
  where d.id = p_dispute and d.merchant_id = k.merchant_id and d.environment = k.environment
$$;

-- Fichier déposé par l'API dans le stockage privé (la fonction a vérifié le contenu PDF et la taille).
create or replace function public.api_register_file(p_key uuid, p_path text, p_size int, p_sha256 text)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare k core.api_keys; fid uuid;
begin
  select * into k from core.api_keys where id = p_key and revoked_at is null;
  if p_path !~ ('^m/' || k.merchant_id || '/[0-9a-f]{32}\.pdf$') then raise exception using errcode = '22023', message = 'invalid_field:path'; end if;
  if p_size <= 0 or p_size > (core.setting('dispute_file_max_bytes'))::int then raise exception using errcode = '22023', message = 'invalid_field:size'; end if;
  if not core.hit_rate_limit('files:' || k.merchant_id, 100, interval '1 hour') then raise exception using errcode = 'P0001', message = 'rate_limited'; end if;
  insert into core.files (merchant_id, environment, purpose, storage_path, content_type, size_bytes, sha256)
  values (k.merchant_id, k.environment, 'dispute_evidence', p_path, 'application/pdf', p_size, decode(p_sha256, 'hex')) returning id into fid;
  perform core.audit('api_key', p_key::text, 'file.uploaded', 'merchant', k.merchant_id::text, jsonb_build_object('file', fid, 'size', p_size), k.environment);
  return jsonb_build_object('object', 'file', 'id', fid, 'purpose', 'dispute_evidence', 'size', p_size, 'type', 'application/pdf');
end $$;

create or replace function public.api_file_path(p_key uuid, p_file uuid)
returns text language sql stable security definer set search_path = '' as $$
  select f.storage_path from core.files f join core.api_keys k on k.id = p_key
  where f.id = p_file and f.merchant_id = k.merchant_id and f.environment = k.environment
$$;

create or replace function public.api_dispute_evidence(p_key uuid, p_dispute uuid, p_body jsonb)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare k core.api_keys; d core.disputes; files uuid[] := '{}'; f text; dl jsonb;
begin
  select * into k from core.api_keys where id = p_key and revoked_at is null;
  select * into d from core.disputes where id = p_dispute and merchant_id = k.merchant_id and environment = k.environment for update;
  if d.id is null then raise exception using errcode = 'P0002', message = 'dispute_not_found'; end if;
  if d.status not in ('action_required', 'under_review') then raise exception using errcode = 'P0001', message = 'dispute_closed'; end if;
  if coalesce(length(btrim(p_body ->> 'comment')), 0) not between 3 and 5000 then raise exception using errcode = '22023', message = 'invalid_field:comment'; end if;
  if p_body ? 'file_ids' then
    if jsonb_typeof(p_body -> 'file_ids') <> 'array' or jsonb_array_length(p_body -> 'file_ids') > 20 then
      raise exception using errcode = '22023', message = 'invalid_field:file_ids'; end if;
    for f in select jsonb_array_elements_text(p_body -> 'file_ids') loop
      if f !~ '^[0-9a-f-]{36}$' or not exists (select 1 from core.files where id = f::uuid and merchant_id = k.merchant_id and environment = k.environment) then
        raise exception using errcode = '22023', message = 'invalid_field:file_ids'; end if;
      files := files || f::uuid;
    end loop;
  end if;
  if p_body ? 'delivery' then
    if jsonb_typeof(p_body -> 'delivery') <> 'object' or length((p_body -> 'delivery')::text) > 1000
       or exists (select 1 from jsonb_object_keys(p_body -> 'delivery') x where x not in ('carrier', 'tracking_number', 'delivered_on')) then
      raise exception using errcode = '22023', message = 'invalid_field:delivery'; end if;
    dl := p_body -> 'delivery';
  end if;
  insert into core.dispute_evidence (dispute_id, submitted_by, comment, delivery, file_ids) values (d.id, 'merchant', btrim(p_body ->> 'comment'), dl, files);
  update core.disputes set status = 'under_review', merchant_responded_at = coalesce(merchant_responded_at, now()) where id = d.id;
  perform core.audit('api_key', p_key::text, 'dispute.evidence_submitted', 'dispute', d.id::text, jsonb_build_object('files', cardinality(files)), k.environment);
  perform core.dispute_log(d.id, 'merchant_evidence', 'merchant', p_key::text, jsonb_build_object('files', cardinality(files)), 'dispute.updated');
  return core.dispute_json(d.id, true);
end $$;

-- Le marchand accepte : décision en faveur du client, remboursement du montant contesté, échéances restantes annulées.
create or replace function public.api_dispute_accept(p_key uuid, p_dispute uuid)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare k core.api_keys; d core.disputes;
begin
  select * into k from core.api_keys where id = p_key and revoked_at is null;
  select * into d from core.disputes where id = p_dispute and merchant_id = k.merchant_id and environment = k.environment for update;
  if d.id is null then raise exception using errcode = 'P0002', message = 'dispute_not_found'; end if;
  if d.status not in ('action_required', 'under_review') then raise exception using errcode = 'P0001', message = 'dispute_closed'; end if;
  perform core.dispute_apply(d.id, 'lost', d.amount, 'merchant', p_key::text);
  update core.disputes set merchant_accepted = true, merchant_responded_at = coalesce(merchant_responded_at, now()) where id = d.id;
  perform core.audit('api_key', p_key::text, 'dispute.accepted', 'dispute', d.id::text, '{}'::jsonb, k.environment);
  return core.dispute_json(d.id, true);
end $$;

-- ───────────────────────── Application d'une décision (commune au marchand qui accepte et à l'équipe)
-- won : le calendrier reprend. lost : remboursement du montant contesté et échéances restantes annulées.
-- partially_lost : remboursement du montant décidé ; le calendrier reprend (à confirmer avec le juriste).
create or replace function core.dispute_apply(p_dispute uuid, p_outcome public.dispute_status, p_amount bigint, p_actor_type text, p_actor text)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare d core.disputes; t public.transactions;
begin
  select * into d from core.disputes where id = p_dispute for update;
  if p_outcome = 'won' then p_amount := 0; end if;
  if p_outcome = 'lost' then p_amount := d.amount; end if;
  if p_outcome = 'partially_lost' and (p_amount is null or p_amount <= 0 or p_amount >= d.amount) then
    raise exception using errcode = '22023', message = 'invalid_field:amount'; end if;
  update core.disputes set status = p_outcome, customer_won_amount = p_amount, resolved_at = now() where id = d.id;
  if p_amount > 0 then perform core.dispute_refund(d.id, p_amount); end if;
  if p_outcome = 'lost' then
    select * into t from public.transactions where id = d.transaction_id for update;
    if t.status = 'authorized' then
      update public.installments set status = 'canceled' where transaction_id = t.id and status in ('due', 'failed');
      update public.transactions set status = 'voided' where id = t.id;
    end if;
  end if;
  perform core.dispute_log(d.id, 'resolved_' || p_outcome, p_actor_type, p_actor, jsonb_build_object('customer_won_amount', p_amount), 'dispute.resolved');
end $$;

-- ───────────────────────── Équipe : examen et décision à deux
create or replace function public.staff_list_disputes(p_status text default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform core.require_staff();
  return coalesce((select jsonb_agg(core.dispute_json(d.id, true) || jsonb_build_object('merchant', coalesce(m.trade_name, m.legal_name),
      'environment', d.environment, 'proposed_outcome', d.proposed_outcome, 'proposed_amount', d.proposed_amount, 'proposed_comment', d.proposed_comment,
      'customer_evidence', (select jsonb_agg(jsonb_build_object('comment', e.comment, 'created', e.created_at)) from core.dispute_evidence e
                            where e.dispute_id = d.id and e.submitted_by = 'customer')) order by d.created_at)
    from core.disputes d join public.merchants m on m.id = d.merchant_id
    where p_status is null or d.status::text = p_status), '[]'::jsonb);
end $$;

create or replace function public.staff_propose_dispute_decision(p_dispute uuid, p_outcome public.dispute_status, p_amount bigint, p_comment text)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff_admin(); d core.disputes;
begin
  if p_outcome not in ('won', 'lost', 'partially_lost') then raise exception using errcode = '22023', message = 'invalid_field:outcome'; end if;
  if coalesce(length(btrim(p_comment)), 0) not between 10 and 2000 then raise exception using errcode = '22023', message = 'invalid_field:comment'; end if;
  select * into d from core.disputes where id = p_dispute for update;
  if d.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if d.status not in ('action_required', 'under_review') then raise exception using errcode = 'P0001', message = 'dispute_closed'; end if;
  if d.status = 'action_required' and d.response_due_by > now() then raise exception using errcode = 'P0001', message = 'merchant_still_has_time'; end if;
  if p_outcome = 'partially_lost' and (p_amount is null or p_amount <= 0 or p_amount >= d.amount) then
    raise exception using errcode = '22023', message = 'invalid_field:amount'; end if;
  if exists (select 1 from public.merchant_members where merchant_id = d.merchant_id and user_id = sid) or sid = d.customer_id then
    raise exception using errcode = '42501', message = 'conflict_of_interest'; end if;
  update core.disputes set proposed_outcome = p_outcome, proposed_amount = case when p_outcome = 'partially_lost' then p_amount end,
    proposed_comment = btrim(p_comment), proposed_by = sid where id = d.id;
  perform core.audit('staff', sid::text, 'dispute.decision_proposed', 'dispute', d.id::text, jsonb_build_object('outcome', p_outcome, 'amount', p_amount), d.environment);
  perform core.dispute_log(d.id, 'decision_proposed', 'staff', sid::text, jsonb_build_object('outcome', p_outcome), null);
end $$;

-- La 2e personne confirme (ou rejette) la proposition avec staff_decide_money('dispute', …).
create or replace function public.staff_decide_money(p_object_type text, p_object_id uuid, p_decision text, p_comment text default null)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff(); fr core.merchant_fee_rules; p core.payouts; iss core.reconciliation_issues; dsp core.disputes;
        author uuid; needed int; n int; b text; pv jsonb; mid uuid;
begin
  if p_decision not in ('approve', 'reject') then raise exception using errcode = 'P0001', message = 'invalid_decision'; end if;
  if p_object_type = 'fee_rule' then
    select * into fr from core.merchant_fee_rules where id = p_object_id for update;
    if fr.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
    if fr.status <> 'proposed' then raise exception using errcode = 'P0001', message = 'already_decided'; end if;
    author := fr.proposed_by; needed := (core.setting('approvals_required'))::int; mid := fr.merchant_id;
  elsif p_object_type = 'payout' then
    select * into p from core.payouts where id = p_object_id for update;
    if p.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
    if p.status <> 'proposed' then raise exception using errcode = 'P0001', message = 'already_decided'; end if;
    author := p.prepared_by; needed := (core.setting('payout_approvals_required'))::int; mid := p.merchant_id;
  elsif p_object_type = 'issue' then
    select * into iss from core.reconciliation_issues where id = p_object_id for update;
    if iss.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
    if iss.status <> 'resolution_proposed' then raise exception using errcode = 'P0001', message = 'no_resolution_proposed'; end if;
    author := iss.resolution_by; needed := 1; mid := iss.merchant_id;
  elsif p_object_type = 'dispute' then
    select * into dsp from core.disputes where id = p_object_id for update;
    if dsp.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
    if dsp.status not in ('action_required', 'under_review') then raise exception using errcode = 'P0001', message = 'dispute_closed'; end if;
    if dsp.proposed_outcome is null then raise exception using errcode = 'P0001', message = 'no_decision_proposed'; end if;
    if sid = dsp.customer_id then raise exception using errcode = '42501', message = 'conflict_of_interest'; end if;
    author := dsp.proposed_by; needed := 1; mid := dsp.merchant_id;
  else raise exception using errcode = 'P0001', message = 'invalid_object'; end if;
  if sid = author then raise exception using errcode = '42501', message = 'author_cannot_approve'; end if;
  if mid is not null and exists (select 1 from public.merchant_members where merchant_id = mid and user_id = sid) then
    raise exception using errcode = '42501', message = 'conflict_of_interest'; end if;

  -- Pour un litige, une même personne ne donne qu'un avis : une proposition rejetée puis refaite passe devant quelqu'un d'autre.
  insert into core.money_approvals (object_type, object_id, staff_id, decision, comment) values (p_object_type, p_object_id, sid, p_decision, p_comment);
  perform core.audit('staff', sid::text, p_object_type || '.' || p_decision, p_object_type, p_object_id::text, jsonb_build_object('comment', p_comment));

  if p_decision = 'reject' then
    if p_object_type = 'fee_rule' then update core.merchant_fee_rules set status = 'rejected' where id = fr.id;
    elsif p_object_type = 'payout' then update core.payouts set status = 'canceled' where id = p.id;
    elsif p_object_type = 'issue' then update core.reconciliation_issues set status = 'open', resolution = null, resolution_by = null where id = iss.id;
    else
      update core.disputes set proposed_outcome = null, proposed_amount = null, proposed_comment = null, proposed_by = null where id = dsp.id;
      perform core.dispute_log(dsp.id, 'decision_rejected', 'staff', sid::text, '{}'::jsonb, null);
    end if;
    return 'rejected';
  end if;
  if p_object_type <> 'dispute' then
    select count(*) into n from core.money_approvals where object_type = p_object_type and object_id = p_object_id and decision = 'approve';
    if n < needed then return 'awaiting_second_approval'; end if;
  end if;

  if p_object_type = 'fee_rule' then
    update core.merchant_fee_rules set status = 'retired', retired_at = now() where merchant_id = fr.merchant_id and currency = fr.currency and status = 'approved';
    update core.merchant_fee_rules set status = 'approved', approved_at = now() where id = fr.id;
  elsif p_object_type = 'payout' then
    b := core.payout_blocker(p.merchant_id, p.environment, p.currency);
    if b is not null then raise exception using errcode = 'P0001', message = b; end if;
    pv := core.payout_preview_excluding(p.id);
    if (pv ->> 'amount')::bigint is distinct from p.amount or (pv ->> 'fees')::bigint is distinct from p.fees
       or (pv ->> 'payout_account_id')::uuid is distinct from p.payout_account_id or (pv ->> 'fee_rule_id')::uuid is distinct from p.fee_rule_id then
      update core.payouts set status = 'canceled', failure_code = 'balance_changed' where id = p.id;
      return 'canceled_balance_changed';
    end if;
    update core.payouts set status = 'approved', approved_by = sid where id = p.id;
  elsif p_object_type = 'issue' then
    update core.reconciliation_issues set status = 'resolved', resolved_at = now() where id = iss.id;
  else
    update core.disputes set decided_by = sid where id = dsp.id;
    perform core.dispute_apply(dsp.id, dsp.proposed_outcome, dsp.proposed_amount, 'staff', sid::text);
  end if;
  perform core.audit('system', null, p_object_type || '.activated', p_object_type, p_object_id::text);
  return 'activated';
end $$;

-- ───────────────────────── Délai dépassé : le dossier passe en examen sans réponse du marchand
select cron.schedule('litiges-delais', '7 * * * *', $$
  with d as (update core.disputes set status = 'under_review' where status = 'action_required' and response_due_by < now() returning id)
  select core.dispute_log(d.id, 'merchant_no_response', 'system', null, '{}'::jsonb, 'dispute.updated') from d
$$);

-- Le réveil des versements prend aussi les remboursements de litige à envoyer.
select cron.schedule('versements-pawapay', '* * * * *', $$
  select net.http_post(
    url := core.setting('payouts_function_url') #>> '{}',
    body := '{"action": "tick"}'::jsonb,
    headers := jsonb_build_object('Content-Type', 'application/json',
      'X-Dispatch-Token', (select decrypted_secret from vault.decrypted_secrets where name = 'payouts_dispatch_token')),
    timeout_milliseconds := 60000)
  where exists (select 1 from core.payouts where status in ('approved', 'sending', 'accepted'))
     or exists (select 1 from core.provider_refunds where status = 'initiated' and last_payload is null)
$$);

-- ───────────────────────── Droits
revoke all on function core.transaction_disputed(uuid), core.block_money_on_dispute(), core.dispute_refund(uuid, bigint),
  core.dispute_json(uuid, boolean), core.dispute_log(uuid, text, text, text, jsonb, text),
  core.dispute_apply(uuid, public.dispute_status, bigint, text, text) from public, anon, authenticated;
revoke all on function public.customer_open_dispute(uuid, public.dispute_reason, text), public.customer_add_dispute_comment(uuid, text),
  public.customer_disputes(), public.staff_list_disputes(text), public.staff_propose_dispute_decision(uuid, public.dispute_status, bigint, text),
  public.staff_decide_money(text, uuid, text, text) from public, anon;
grant execute on function public.customer_open_dispute(uuid, public.dispute_reason, text), public.customer_add_dispute_comment(uuid, text),
  public.customer_disputes(), public.staff_list_disputes(text), public.staff_propose_dispute_decision(uuid, public.dispute_status, bigint, text),
  public.staff_decide_money(text, uuid, text, text) to authenticated;
revoke all on function public.api_list_disputes(uuid, text, int), public.api_get_dispute(uuid, uuid), public.api_register_file(uuid, text, int, text),
  public.api_file_path(uuid, uuid), public.api_dispute_evidence(uuid, uuid, jsonb), public.api_dispute_accept(uuid, uuid),
  public.refunds_claim(text), public.refund_sent_internal(text, uuid, text, jsonb) from public, anon, authenticated;
grant execute on function public.api_list_disputes(uuid, text, int), public.api_get_dispute(uuid, uuid), public.api_register_file(uuid, text, int, text),
  public.api_file_path(uuid, uuid), public.api_dispute_evidence(uuid, uuid, jsonb), public.api_dispute_accept(uuid, uuid),
  public.refunds_claim(text), public.refund_sent_internal(text, uuid, text, jsonb) to service_role;
grant select, insert, update on core.disputes to service_role;
grant select, insert on core.dispute_events, core.dispute_evidence, core.files to service_role;

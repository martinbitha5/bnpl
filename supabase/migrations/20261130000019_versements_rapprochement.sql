-- Étape 9 (docs/plan-systeme.md) : versements aux marchands, rapports, rapprochement.
-- Décisions du porteur du projet (30/11/2026) :
-- - prépaiement : l'argent d'une transaction devient versable quand elle est PAYÉE EN ENTIER (rien avant) ;
-- - frais : réglage PAR MARCHAND et par devise (taux en points de base + montant fixe par versement), fixé par l'équipe
--   avec double validation ; sans réglage validé, les versements de ce marchand sont bloqués ;
-- - un versement est préparé par un membre de l'équipe et validé par un second, puis part par pawaPay (Mobile Money).
-- Faits pawaPay (docs.pawapay.io/v2, lus le 30/11/2026) : POST /v2/payouts {payoutId UUID, amount texte, currency,
-- recipient {type MMO, accountDetails {phoneNumber, provider}}, clientReferenceId, customerMessage 4-22 car.} ;
-- payoutId rend l'appel rejouable (DUPLICATE_IGNORED) ; statut relu par GET /v2/payouts/{id} (FOUND / NOT_FOUND ;
-- COMPLETED et FAILED finaux) ; Vodacom sans décimale en CDF ; montant sans zéro final après la virgule.
-- Chaîne de confiance identique aux encaissements : rien n'est écrit au grand livre avant RELECTURE chez pawaPay.
-- Rapprochement quotidien : chaque opération finale relue chez pawaPay + grand livre comparé aux opérations ;
-- tout écart ouvre un incident qui BLOQUE les versements concernés jusqu'à sa résolution à deux personnes.

insert into core.settings (key, value, note) values
  ('payout_approvals_required', '1', 'Décidé le 30/11/2026 : préparé par un membre de l''équipe, validé par un second'),
  ('payout_account_min_age_hours', '48', 'Valeur proposée : délai de sécurité après activation d''un compte de versement (cahier-securite §5)'),
  ('payout_requires_reconciliation_within_hours', '36', 'Valeur proposée : un versement exige un rapprochement complet récent'),
  ('reconciliation_lookback_days', '3', 'Valeur proposée : opérations relues chez pawaPay à chaque rapprochement'),
  ('pawapay_payout_providers', '{"mpesa": "VODACOM_MPESA_COD", "airtel_money": "AIRTEL_COD", "orange_money": "ORANGE_COD"}',
   'docs.pawapay.io/v2/docs/providers (lu le 30/11/2026) ; Afrimoney non proposé par pawaPay'),
  ('payout_customer_message', '"Goblaire Pay"', 'Texte affiché au marchand par l''opérateur (4 à 22 caractères, lettres et chiffres)'),
  ('payouts_function_url', '"https://pndadmwzujhbaqhfvdmf.supabase.co/functions/v1/payouts-v1"', 'Adresse actuelle (domaine propre à définir)');

select vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'payouts_dispatch_token',
  'Goblaire Pay : jeton interne pg_cron → Edge Function payouts-v1');

-- ───────────────────────── Validations de l'équipe (ajout seul)
create table core.money_approvals (
  id uuid primary key default gen_random_uuid(),
  object_type text not null check (object_type in ('fee_rule', 'payout', 'issue')),
  object_id uuid not null,
  staff_id uuid not null references core.staff (user_id),
  decision text not null check (decision in ('approve', 'reject')),
  comment text check (length(comment) <= 1000),
  created_at timestamptz not null default now(),
  unique (object_type, object_id, staff_id)
);
create index money_approvals_staff_idx on core.money_approvals (staff_id);
create trigger money_approvals_append_only before update or delete on core.money_approvals for each row execute function core.forbid_change();
alter table core.money_approvals enable row level security;

-- ───────────────────────── Frais par marchand et par devise (versionnés, figés)
create table core.merchant_fee_rules (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  currency public.currency not null,
  rate_bps int not null check (rate_bps between 0 and 10000),           -- 100 = 1 %
  fixed_per_payout bigint not null check (fixed_per_payout >= 0),       -- unités mineures
  status text not null default 'proposed' check (status in ('proposed', 'approved', 'rejected', 'retired')),
  proposed_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  approved_at timestamptz,
  retired_at timestamptz
);
create unique index merchant_fee_rules_one_approved on core.merchant_fee_rules (merchant_id, currency) where status = 'approved';
create index merchant_fee_rules_merchant_idx on core.merchant_fee_rules (merchant_id);
create index merchant_fee_rules_proposed_by_idx on core.merchant_fee_rules (proposed_by);
create trigger merchant_fee_rules_frozen before update or delete on core.merchant_fee_rules for each row execute function core.freeze_versioned();
alter table core.merchant_fee_rules enable row level security;

-- ───────────────────────── Versements
create table core.payouts (
  id uuid primary key,                          -- payoutId envoyé à pawaPay (UUID v4), enregistré AVANT l'appel
  merchant_id uuid not null references public.merchants (id) on delete restrict,
  environment public.environment not null,
  currency public.currency not null,
  payout_account_id uuid not null references public.payout_accounts (id) on delete restrict,
  provider text not null,
  phone text not null check (phone ~ '^243[0-9]{9}$'),
  gross bigint not null,                        -- somme des lignes (transactions et ajustements)
  fees bigint not null check (fees >= 0),
  amount bigint not null check (amount > 0),    -- montant envoyé au marchand = gross − fees
  fee_rule_id uuid not null references core.merchant_fee_rules (id),
  status text not null default 'proposed' check (status in ('proposed', 'approved', 'sending', 'accepted', 'completed', 'failed', 'canceled')),
  failure_code text check (length(failure_code) <= 60),
  last_payload jsonb,
  prepared_by uuid not null references auth.users (id),
  approved_by uuid references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  sent_at timestamptz,
  completed_at timestamptz,
  constraint payout_amounts check (amount = gross - fees)
);
create unique index payouts_one_open on core.payouts (merchant_id, environment, currency) where status in ('proposed', 'approved', 'sending', 'accepted');
create index payouts_merchant_idx on core.payouts (merchant_id, environment, created_at desc);
create index payouts_status_idx on core.payouts (status) where status in ('approved', 'sending', 'accepted');
create index payouts_account_idx on core.payouts (payout_account_id);
create index payouts_fee_rule_idx on core.payouts (fee_rule_id);
create index payouts_prepared_by_idx on core.payouts (prepared_by);
create index payouts_approved_by_idx on core.payouts (approved_by);
create trigger payouts_touch before update on core.payouts for each row execute function core.touch_updated_at();
alter table core.payouts enable row level security;

-- Lignes d'un versement : une par transaction (rattrapage = dû − déjà versé) et les frais fixes. Ajout seul.
create table core.payout_items (
  id uuid primary key default gen_random_uuid(),
  payout_id uuid not null references core.payouts (id) on delete restrict,
  kind text not null check (kind in ('transaction', 'adjustment', 'fixed_fee')),
  transaction_id uuid references public.transactions (id) on delete restrict,
  gross bigint not null,
  fee bigint not null check (fee >= 0),
  net bigint not null,
  constraint payout_item_net check (net = gross - fee),
  constraint payout_item_tx check ((kind = 'fixed_fee') = (transaction_id is null))
);
create index payout_items_payout_idx on core.payout_items (payout_id);
create index payout_items_transaction_idx on core.payout_items (transaction_id);
create trigger payout_items_append_only before update or delete on core.payout_items for each row execute function core.forbid_change();
alter table core.payout_items enable row level security;

-- ───────────────────────── Rapprochement
create table core.reconciliation_runs (
  id uuid primary key default gen_random_uuid(),
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  status text not null default 'running' check (status in ('running', 'complete', 'incomplete')),
  operations_checked int not null default 0,
  fetch_failures int not null default 0,
  issues_opened int not null default 0
);
alter table core.reconciliation_runs enable row level security;

create table core.reconciliation_issues (
  id uuid primary key default gen_random_uuid(),
  run_id uuid references core.reconciliation_runs (id) on delete restrict,
  environment public.environment not null,
  currency public.currency,
  merchant_id uuid references public.merchants (id) on delete restrict,   -- null = touche tout l'environnement et la devise
  kind text not null check (length(kind) between 3 and 60),
  object_type text,
  object_id text,
  expected jsonb,
  found jsonb,
  status text not null default 'open' check (status in ('open', 'resolution_proposed', 'resolved')),
  resolution text check (length(resolution) <= 1000),
  resolution_by uuid references auth.users (id),
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);
create index reconciliation_issues_open_idx on core.reconciliation_issues (environment, merchant_id) where status <> 'resolved';
create index reconciliation_issues_run_idx on core.reconciliation_issues (run_id);
create index reconciliation_issues_merchant_idx on core.reconciliation_issues (merchant_id);
create index reconciliation_issues_resolution_by_idx on core.reconciliation_issues (resolution_by);
alter table core.reconciliation_issues enable row level security;

-- ───────────────────────── Ce qui est versable (calcul serveur, jamais fourni par un client)
-- Pour chaque transaction : dû au marchand = encaissé − remboursé, seulement si elle est payée en entier
-- (statut paid ou refunded) ; déjà réglé = somme des lignes des versements non échoués ni annulés.
-- Ligne = dû − déjà réglé (positive : vente à verser ; négative : remboursement après versement, à retenir).
-- Une transaction avec un paiement ou un remboursement en cours est laissée de côté.
create or replace function core.payout_candidates(p_merchant uuid, p_env public.environment, p_currency public.currency)
returns table (transaction_id uuid, kind text, gross bigint)
language sql stable security definer set search_path = '' as $$
  with settled as (
    select i.transaction_id, sum(i.gross) s
    from core.payout_items i join core.payouts p on p.id = i.payout_id
    where p.status not in ('failed', 'canceled') and i.transaction_id is not null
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
    and (case when t.status in ('paid', 'refunded') then t.amount_paid - t.amount_refunded else 0 end) - coalesce(st.s, 0) <> 0
$$;

-- Ce qui bloque un versement (null si rien).
create or replace function core.payout_blocker(p_merchant uuid, p_env public.environment, p_currency public.currency)
returns text language plpgsql stable security definer set search_path = '' as $$
declare st public.merchant_status; acc public.payout_accounts; last_run timestamptz;
begin
  select status into st from public.merchants where id = p_merchant;
  if st is null then return 'not_found'; end if;
  if st in ('suspended', 'closed') or (p_env = 'live' and st <> 'active') then return 'merchant_not_allowed'; end if;
  select * into acc from public.payout_accounts where merchant_id = p_merchant and currency = p_currency and status = 'active';
  if acc.id is null then return 'no_payout_account'; end if;
  if acc.method <> 'mobile_money' or not (core.setting('pawapay_payout_providers') ? acc.operator::text) then return 'payout_method_unavailable'; end if;
  if acc.activated_at > now() - make_interval(hours => (core.setting('payout_account_min_age_hours'))::int) then return 'payout_account_too_recent'; end if;
  if not exists (select 1 from core.merchant_fee_rules where merchant_id = p_merchant and currency = p_currency and status = 'approved') then
    return 'fee_rule_missing'; end if;
  if exists (select 1 from core.reconciliation_issues i where i.status <> 'resolved' and i.environment = p_env
             and (i.merchant_id = p_merchant or (i.merchant_id is null and (i.currency is null or i.currency = p_currency)))) then
    return 'reconciliation_issue_open'; end if;
  select max(finished_at) into last_run from core.reconciliation_runs where status = 'complete';
  if last_run is null or last_run < now() - make_interval(hours => (core.setting('payout_requires_reconciliation_within_hours'))::int) then
    return 'reconciliation_missing'; end if;
  return null;
end $$;

-- Calcule les lignes d'un versement (frais compris) sans rien écrire.
create or replace function core.payout_preview(p_merchant uuid, p_env public.environment, p_currency public.currency)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare fr core.merchant_fee_rules; acc public.payout_accounts; items jsonb := '[]'::jsonb; c record; fee bigint;
        gross bigint := 0; fees bigint := 0; net bigint; r bigint; biggest int; i int; prov text;
begin
  select * into fr from core.merchant_fee_rules where merchant_id = p_merchant and currency = p_currency and status = 'approved';
  select * into acc from public.payout_accounts where merchant_id = p_merchant and currency = p_currency and status = 'active';
  prov := core.setting('pawapay_payout_providers') ->> acc.operator::text;
  for c in select * from core.payout_candidates(p_merchant, p_env, p_currency) order by gross desc loop
    fee := case when c.kind = 'transaction' and c.gross > 0 and fr.id is not null then round(c.gross * fr.rate_bps / 10000.0)::bigint else 0 end;
    items := items || jsonb_build_object('kind', c.kind, 'transaction_id', c.transaction_id, 'gross', c.gross, 'fee', fee);
  end loop;
  if jsonb_array_length(items) > 0 and fr.id is not null and fr.fixed_per_payout > 0 then
    items := items || jsonb_build_object('kind', 'fixed_fee', 'transaction_id', null, 'gross', 0, 'fee', fr.fixed_per_payout);
  end if;
  -- Vodacom M-Pesa : aucune décimale en CDF. On retire le reste de la plus grande ligne : il sera versé la fois suivante.
  for i in 1..10 loop
    select coalesce(sum((x ->> 'gross')::bigint), 0), coalesce(sum((x ->> 'fee')::bigint), 0) into gross, fees from jsonb_array_elements(items) x;
    net := gross - fees;
    exit when not (prov = 'VODACOM_MPESA_COD' and p_currency = 'CDF') or net <= 0 or net % 100 = 0;
    r := net % 100;
    select o - 1 into biggest from jsonb_array_elements(items) with ordinality e(x, o)
      where x ->> 'kind' = 'transaction' and (x ->> 'gross')::bigint > r order by (x ->> 'gross')::bigint desc limit 1;
    exit when biggest is null;
    items := jsonb_set(items, array[biggest::text, 'gross'], to_jsonb((items -> biggest ->> 'gross')::bigint - r));
    items := jsonb_set(items, array[biggest::text, 'fee'],
      to_jsonb(round((items -> biggest ->> 'gross')::bigint * coalesce(fr.rate_bps, 0) / 10000.0)::bigint));
  end loop;
  return jsonb_build_object('items', items, 'gross', gross, 'fees', fees, 'amount', net, 'fee_rule_id', fr.id,
    'payout_account_id', acc.id, 'provider', prov, 'phone', ltrim(acc.phone_number, '+'));
end $$;

-- ───────────────────────── Équipe : frais
create or replace function public.staff_propose_fee_rule(p_merchant uuid, p_currency public.currency, p_rate_bps int, p_fixed_per_payout bigint)
returns uuid language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff_admin(); rid uuid;
begin
  if not exists (select 1 from public.merchants where id = p_merchant) then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if p_rate_bps is null or p_rate_bps not between 0 and 10000 then raise exception using errcode = '22023', message = 'invalid_field:rate_bps'; end if;
  if p_fixed_per_payout is null or p_fixed_per_payout < 0 or p_fixed_per_payout > 100000000 then raise exception using errcode = '22023', message = 'invalid_field:fixed_per_payout'; end if;
  if exists (select 1 from core.merchant_fee_rules where merchant_id = p_merchant and currency = p_currency and status = 'proposed') then
    raise exception using errcode = 'P0001', message = 'proposal_pending'; end if;
  insert into core.merchant_fee_rules (merchant_id, currency, rate_bps, fixed_per_payout, proposed_by)
  values (p_merchant, p_currency, p_rate_bps, p_fixed_per_payout, sid) returning id into rid;
  perform core.audit('staff', sid::text, 'fee_rule.proposed', 'merchant', p_merchant::text,
    jsonb_build_object('fee_rule', rid, 'currency', p_currency, 'rate_bps', p_rate_bps, 'fixed_per_payout', p_fixed_per_payout));
  return rid;
end $$;

-- ───────────────────────── Équipe : préparer un versement (rien ne part encore)
create or replace function public.staff_prepare_payout(p_merchant uuid, p_env public.environment, p_currency public.currency)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff_admin(); b text; pv jsonb; pid uuid := gen_random_uuid(); it jsonb;
begin
  perform 1 from public.merchants where id = p_merchant for update;   -- un seul calcul à la fois par marchand
  b := core.payout_blocker(p_merchant, p_env, p_currency);
  if b is not null then raise exception using errcode = 'P0001', message = b; end if;
  if exists (select 1 from core.payouts where merchant_id = p_merchant and environment = p_env and currency = p_currency
             and status in ('proposed', 'approved', 'sending', 'accepted')) then
    raise exception using errcode = 'P0001', message = 'payout_in_progress'; end if;
  pv := core.payout_preview(p_merchant, p_env, p_currency);
  if jsonb_array_length(pv -> 'items') = 0 or (pv ->> 'amount')::bigint <= 0 then
    raise exception using errcode = 'P0001', message = 'nothing_to_pay'; end if;
  if exists (select 1 from public.merchant_members where merchant_id = p_merchant and user_id = sid) then
    raise exception using errcode = '42501', message = 'conflict_of_interest'; end if;
  insert into core.payouts (id, merchant_id, environment, currency, payout_account_id, provider, phone, gross, fees, amount, fee_rule_id, prepared_by)
  values (pid, p_merchant, p_env, p_currency, (pv ->> 'payout_account_id')::uuid, pv ->> 'provider', pv ->> 'phone',
          (pv ->> 'gross')::bigint, (pv ->> 'fees')::bigint, (pv ->> 'amount')::bigint, (pv ->> 'fee_rule_id')::uuid, sid);
  for it in select * from jsonb_array_elements(pv -> 'items') loop
    insert into core.payout_items (payout_id, kind, transaction_id, gross, fee, net)
    values (pid, it ->> 'kind', (it ->> 'transaction_id')::uuid, (it ->> 'gross')::bigint, (it ->> 'fee')::bigint,
            (it ->> 'gross')::bigint - (it ->> 'fee')::bigint);
  end loop;
  perform core.audit('staff', sid::text, 'payout.prepared', 'merchant', p_merchant::text,
    jsonb_build_object('payout', pid, 'amount', pv -> 'amount', 'fees', pv -> 'fees', 'currency', p_currency), p_env);
  return jsonb_build_object('payout_id', pid, 'gross', pv -> 'gross', 'fees', pv -> 'fees', 'amount', pv -> 'amount',
    'currency', p_currency, 'provider', pv ->> 'provider', 'phone_hint', '•••• ' || right(pv ->> 'phone', 3), 'items', pv -> 'items');
end $$;

-- ───────────────────────── Équipe : décisions (frais, versement, incident) — jamais par l'auteur
create or replace function public.staff_decide_money(p_object_type text, p_object_id uuid, p_decision text, p_comment text default null)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff(); fr core.merchant_fee_rules; p core.payouts; iss core.reconciliation_issues;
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
  else raise exception using errcode = 'P0001', message = 'invalid_object'; end if;
  if sid = author then raise exception using errcode = '42501', message = 'author_cannot_approve'; end if;
  if mid is not null and exists (select 1 from public.merchant_members where merchant_id = mid and user_id = sid) then
    raise exception using errcode = '42501', message = 'conflict_of_interest'; end if;

  insert into core.money_approvals (object_type, object_id, staff_id, decision, comment) values (p_object_type, p_object_id, sid, p_decision, p_comment);
  perform core.audit('staff', sid::text, p_object_type || '.' || p_decision, p_object_type, p_object_id::text, jsonb_build_object('comment', p_comment));

  if p_decision = 'reject' then
    if p_object_type = 'fee_rule' then update core.merchant_fee_rules set status = 'rejected' where id = fr.id;
    elsif p_object_type = 'payout' then update core.payouts set status = 'canceled' where id = p.id;
    else update core.reconciliation_issues set status = 'open', resolution = null, resolution_by = null where id = iss.id;
    end if;
    return 'rejected';
  end if;
  select count(*) into n from core.money_approvals where object_type = p_object_type and object_id = p_object_id and decision = 'approve';
  if n < needed then return 'awaiting_second_approval'; end if;

  if p_object_type = 'fee_rule' then
    update core.merchant_fee_rules set status = 'retired', retired_at = now() where merchant_id = fr.merchant_id and currency = fr.currency and status = 'approved';
    update core.merchant_fee_rules set status = 'approved', approved_at = now() where id = fr.id;
  elsif p_object_type = 'payout' then
    -- Tout est revérifié au moment de valider : blocages, compte, frais et montants doivent être identiques.
    b := core.payout_blocker(p.merchant_id, p.environment, p.currency);
    if b is not null then raise exception using errcode = 'P0001', message = b; end if;
    pv :=core.payout_preview_excluding(p.id);
    if (pv ->> 'amount')::bigint is distinct from p.amount or (pv ->> 'fees')::bigint is distinct from p.fees
       or (pv ->> 'payout_account_id')::uuid is distinct from p.payout_account_id or (pv ->> 'fee_rule_id')::uuid is distinct from p.fee_rule_id then
      update core.payouts set status = 'canceled', failure_code = 'balance_changed' where id = p.id;
      return 'canceled_balance_changed';
    end if;
    update core.payouts set status = 'approved', approved_by = sid where id = p.id;
  else
    update core.reconciliation_issues set status = 'resolved', resolved_at = now() where id = iss.id;
  end if;
  perform core.audit('system', null, p_object_type || '.activated', p_object_type, p_object_id::text);
  return 'activated';
end $$;

-- Recalcul d'un versement préparé comme s'il n'existait pas (pour la vérification à la validation).
create or replace function core.payout_preview_excluding(p_payout uuid)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare p core.payouts; pv jsonb;
begin
  select * into p from core.payouts where id = p_payout;
  update core.payouts set status = 'canceled' where id = p.id;          -- retiré le temps du calcul…
  pv := core.payout_preview(p.merchant_id, p.environment, p.currency);
  update core.payouts set status = 'proposed' where id = p.id;          -- …puis remis tel quel (même transaction SQL)
  return pv;
end $$;

create or replace function public.staff_cancel_payout(p_payout uuid, p_reason text)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff_admin(); p core.payouts;
begin
  if coalesce(length(btrim(p_reason)), 0) not between 3 and 1000 then raise exception using errcode = '22023', message = 'invalid_field:reason'; end if;
  select * into p from core.payouts where id = p_payout for update;
  if p.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if p.status not in ('proposed', 'approved') then raise exception using errcode = 'P0001', message = 'payout_' || p.status; end if;
  update core.payouts set status = 'canceled', failure_code = 'canceled_by_staff' where id = p.id;
  perform core.audit('staff', sid::text, 'payout.canceled', 'merchant', p.merchant_id::text, jsonb_build_object('payout', p.id, 'reason', p_reason), p.environment);
end $$;

-- ───────────────────────── Équipe : incidents de rapprochement
create or replace function public.staff_list_reconciliation()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform core.require_staff();
  return jsonb_build_object(
    'last_runs', (select coalesce(jsonb_agg(to_jsonb(r) order by r.started_at desc), '[]'::jsonb)
                  from (select * from core.reconciliation_runs order by started_at desc limit 10) r),
    'issues', (select coalesce(jsonb_agg(to_jsonb(i) order by i.created_at desc), '[]'::jsonb)
               from core.reconciliation_issues i where i.status <> 'resolved' or i.resolved_at > now() - interval '30 days'));
end $$;

-- 1re personne : propose la résolution (explication obligatoire) ; 2e personne : la confirme avec staff_decide_money('issue', …).
create or replace function public.staff_propose_issue_resolution(p_issue uuid, p_resolution text)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff_admin(); iss core.reconciliation_issues;
begin
  if coalesce(length(btrim(p_resolution)), 0) not between 10 and 1000 then raise exception using errcode = '22023', message = 'invalid_field:resolution'; end if;
  select * into iss from core.reconciliation_issues where id = p_issue for update;
  if iss.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if iss.status <> 'open' then raise exception using errcode = 'P0001', message = 'issue_' || iss.status; end if;
  update core.reconciliation_issues set status = 'resolution_proposed', resolution = btrim(p_resolution), resolution_by = sid where id = iss.id;
  perform core.audit('staff', sid::text, 'reconciliation_issue.resolution_proposed', 'issue', iss.id::text, jsonb_build_object('resolution', p_resolution), iss.environment);
end $$;

-- ───────────────────────── Envoi et règlement (service_role, fonction payouts-v1, jeton interne)
create or replace function core.check_payouts_token(p_token text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from vault.decrypted_secrets where name = 'payouts_dispatch_token'
                 and extensions.digest(decrypted_secret, 'sha256') = extensions.digest(coalesce(p_token, ''), 'sha256'))
$$;

create or replace function core.pawapay_amount(p_amount bigint, p_currency public.currency, p_provider text) returns text
language sql immutable set search_path = '' as $$
  select case when p_currency = 'CDF' and p_provider = 'VODACOM_MPESA_COD' then (p_amount / 100)::text
              else rtrim(rtrim(to_char(p_amount / 100.0, 'FM999999999990.00'), '0'), '.') end
$$;

-- Prend les versements validés à envoyer et ceux à relire. Un versement « sending » est renvoyé avec le MÊME payoutId
-- (pawaPay répond DUPLICATE_IGNORED s'il l'a déjà) : jamais de double versement.
create or replace function public.payouts_claim(p_token text)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare out_send jsonb := '[]'::jsonb; out_check jsonb := '[]'::jsonb; p core.payouts;
begin
  if not core.check_payouts_token(p_token) then raise exception using errcode = '42501', message = 'forbidden'; end if;
  for p in select * from core.payouts where status = 'approved' or (status = 'sending' and updated_at < now() - interval '2 minutes')
           order by created_at limit 10 for update skip locked loop
    if p.environment = 'live' and not exists (select 1 from vault.secrets where name = 'pawapay_live_token') then continue; end if;
    update core.payouts set status = 'sending', sent_at = coalesce(sent_at, now()) where id = p.id;
    out_send := out_send || jsonb_build_object('payout_id', p.id, 'environment', p.environment, 'request', jsonb_build_object(
      'payoutId', p.id, 'amount', core.pawapay_amount(p.amount, p.currency, p.provider), 'currency', p.currency,
      'recipient', jsonb_build_object('type', 'MMO', 'accountDetails', jsonb_build_object('phoneNumber', p.phone, 'provider', p.provider)),
      'clientReferenceId', 'GP-' || left(p.id::text, 8), 'customerMessage', core.setting('payout_customer_message') #>> '{}'));
  end loop;
  select coalesce(jsonb_agg(jsonb_build_object('payout_id', id, 'environment', environment)), '[]'::jsonb) into out_check
  from (select id, environment from core.payouts where status = 'accepted' and updated_at < now() - interval '1 minute' order by updated_at limit 20) x;
  return jsonb_build_object('send', out_send, 'check', out_check);
end $$;

create or replace function public.payout_sent(p_token text, p_payout uuid, p_status text, p_payload jsonb)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare p core.payouts;
begin
  if not core.check_payouts_token(p_token) then raise exception using errcode = '42501', message = 'forbidden'; end if;
  select * into p from core.payouts where id = p_payout for update;
  if p.id is null or p.status <> 'sending' then return 'ignored'; end if;
  if p_status in ('ACCEPTED', 'DUPLICATE_IGNORED') then
    update core.payouts set status = 'accepted', last_payload = p_payload where id = p.id;
    return 'accepted';
  elsif p_status = 'REJECTED' then
    update core.payouts set status = 'failed', failure_code = left(coalesce(p_payload #>> '{failureReason,failureCode}', 'REJECTED'), 60), last_payload = p_payload where id = p.id;
    perform core.audit('provider', 'pawapay', 'payout.rejected', 'merchant', p.merchant_id::text, jsonb_build_object('payout', p.id, 'code', p_payload #>> '{failureReason,failureCode}'), p.environment);
    return 'failed';
  end if;
  return 'unknown';   -- réponse illisible : reste « sending », relu puis renvoyé avec le même payoutId
end $$;

-- Règlement après RELECTURE chez pawaPay : statut final, montant et devise identiques, écritures au grand livre.
create or replace function public.payout_settle(p_token text, p_payout uuid, p_found text, p_data jsonb)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare p core.payouts; amt bigint; lt uuid; a_cash uuid; a_merchant uuid; a_fees uuid;
begin
  if not core.check_payouts_token(p_token) then raise exception using errcode = '42501', message = 'forbidden'; end if;
  select * into p from core.payouts where id = p_payout for update;
  if p.id is null then return 'unknown'; end if;
  if p.status in ('completed', 'failed', 'canceled') then return 'already_' || p.status; end if;
  if p.status not in ('sending', 'accepted') then return 'ignored'; end if;
  if p_found = 'NOT_FOUND' then
    -- Jamais reçu par pawaPay : on le remet à envoyer (même payoutId), seulement s'il a été tenté il y a plus de 10 minutes.
    if p.status = 'sending' and p.sent_at < now() - interval '10 minutes' then
      update core.payouts set status = 'approved' where id = p.id; return 'requeued'; end if;
    return 'pending';
  end if;
  if p_data ->> 'status' = 'FAILED' then
    update core.payouts set status = 'failed', failure_code = left(p_data #>> '{failureReason,failureCode}', 60), last_payload = p_data where id = p.id;
    perform core.audit('provider', 'pawapay', 'payout.failed', 'merchant', p.merchant_id::text, jsonb_build_object('payout', p.id, 'code', p_data #>> '{failureReason,failureCode}'), p.environment);
    return 'failed';
  end if;
  if p_data ->> 'status' is distinct from 'COMPLETED' then
    if p.status = 'sending' then update core.payouts set status = 'accepted', last_payload = p_data where id = p.id; end if;
    return 'pending';
  end if;
  amt := round((p_data ->> 'amount')::numeric * 100);
  if (p_data ->> 'currency') is distinct from p.currency::text or amt is distinct from p.amount then
    perform core.audit('provider', 'pawapay', 'payout.amount_mismatch', 'payout', p.id::text, jsonb_build_object('expected', p.amount, 'got', p_data ->> 'amount'));
    insert into core.reconciliation_issues (environment, currency, merchant_id, kind, object_type, object_id, expected, found)
    values (p.environment, p.currency, p.merchant_id, 'payout_amount_mismatch', 'payout', p.id::text,
            jsonb_build_object('amount', p.amount, 'currency', p.currency), p_data);
    return 'mismatch';
  end if;
  update core.payouts set status = 'completed', completed_at = now(), last_payload = p_data where id = p.id;
  insert into core.ledger_accounts (code, kind, owner_type, currency, environment)
  values ('provider:pawapay:' || p.environment || ':' || p.currency, 'asset', 'provider', p.currency, p.environment),
         ('merchant:' || p.merchant_id || ':payable:' || p.environment || ':' || p.currency, 'liability', 'merchant', p.currency, p.environment),
         ('platform:fees:' || p.environment || ':' || p.currency, 'revenue', 'platform', p.currency, p.environment)
  on conflict (code) do nothing;
  select id into a_cash from core.ledger_accounts where code = 'provider:pawapay:' || p.environment || ':' || p.currency;
  select id into a_merchant from core.ledger_accounts where code = 'merchant:' || p.merchant_id || ':payable:' || p.environment || ':' || p.currency;
  select id into a_fees from core.ledger_accounts where code = 'platform:fees:' || p.environment || ':' || p.currency;
  insert into core.ledger_transactions (environment, kind, reference_type, reference_id) values (p.environment, 'payout', 'payout', p.id::text) returning id into lt;
  insert into core.ledger_entries (transaction_id, account_id, direction, amount, currency) values (lt, a_merchant, 'D', p.gross, p.currency);
  insert into core.ledger_entries (transaction_id, account_id, direction, amount, currency) values (lt, a_cash, 'C', p.amount, p.currency);
  if p.fees > 0 then
    insert into core.ledger_entries (transaction_id, account_id, direction, amount, currency) values (lt, a_fees, 'C', p.fees, p.currency);
  end if;
  perform core.audit('provider', 'pawapay', 'payout.completed', 'merchant', p.merchant_id::text, jsonb_build_object('payout', p.id, 'amount', p.amount), p.environment);
  perform core.emit_webhook_event(p.merchant_id, p.environment, 'payout.paid', jsonb_build_object(
    'payout_id', p.id, 'amount', p.amount, 'fees', p.fees, 'gross', p.gross, 'currency', p.currency,
    'transactions', (select count(*) from core.payout_items where payout_id = p.id and transaction_id is not null),
    'paid_at', to_char(now() at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')));
  return 'completed';
end $$;

-- ───────────────────────── Rapprochement (service_role, jeton interne)
-- Démarre un passage : renvoie les opérations finales récentes à relire chez pawaPay.
create or replace function public.reconcile_start(p_token text)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare rid uuid; since timestamptz := now() - make_interval(days => (core.setting('reconciliation_lookback_days'))::int); ops jsonb;
begin
  if not core.check_payouts_token(p_token) then raise exception using errcode = '42501', message = 'forbidden'; end if;
  update core.reconciliation_runs set status = 'incomplete', finished_at = now() where status = 'running' and started_at < now() - interval '30 minutes';
  if exists (select 1 from core.reconciliation_runs where status = 'running') then raise exception using errcode = 'P0001', message = 'run_in_progress'; end if;
  insert into core.reconciliation_runs default values returning id into rid;
  select coalesce(jsonb_agg(o), '[]'::jsonb) into ops from (
    select jsonb_build_object('kind', 'deposit', 'id', id, 'environment', environment) o from core.provider_payments
      where status in ('completed', 'failed', 'rejected') and updated_at >= since
    union all
    select jsonb_build_object('kind', 'refund', 'id', id, 'environment', environment) from core.provider_refunds
      where status in ('completed', 'failed', 'rejected') and updated_at >= since
    union all
    select jsonb_build_object('kind', 'payout', 'id', id, 'environment', environment) from core.payouts
      where status in ('completed', 'failed') and updated_at >= since) x;
  return jsonb_build_object('run_id', rid, 'operations', ops);
end $$;

create or replace function core.open_issue(p_run uuid, p_env public.environment, p_currency public.currency, p_merchant uuid,
  p_kind text, p_object_type text, p_object_id text, p_expected jsonb, p_found jsonb)
returns void language plpgsql volatile security definer set search_path = '' as $$
begin
  if exists (select 1 from core.reconciliation_issues where status <> 'resolved' and kind = p_kind
             and object_type is not distinct from p_object_type and object_id is not distinct from p_object_id
             and environment = p_env and currency is not distinct from p_currency and merchant_id is not distinct from p_merchant) then return; end if;
  insert into core.reconciliation_issues (run_id, environment, currency, merchant_id, kind, object_type, object_id, expected, found)
  values (p_run, p_env, p_currency, p_merchant, p_kind, p_object_type, p_object_id, p_expected, p_found);
  update core.reconciliation_runs set issues_opened = issues_opened + 1 where id = p_run;
  perform core.audit('system', 'reconciliation', 'reconciliation_issue.opened', p_object_type, p_object_id,
    jsonb_build_object('kind', p_kind, 'merchant', p_merchant, 'currency', p_currency), p_env);
end $$;

-- Compare une opération à ce que pawaPay en dit (p_found = FOUND / NOT_FOUND, p_data = objet relu).
create or replace function public.reconcile_check_op(p_token text, p_run uuid, p_kind text, p_id uuid, p_found text, p_data jsonb)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare st text; amt bigint; cur public.currency; env public.environment; mid uuid; theirs text; ok boolean;
begin
  if not core.check_payouts_token(p_token) then raise exception using errcode = '42501', message = 'forbidden'; end if;
  if p_kind = 'deposit' then
    select p.status, p.amount, p.currency, p.environment, t.merchant_id into st, amt, cur, env, mid
    from core.provider_payments p join public.installments i on i.id = p.installment_id join public.transactions t on t.id = i.transaction_id where p.id = p_id;
  elsif p_kind = 'refund' then
    select r.status, r.amount, r.currency, r.environment, t.merchant_id into st, amt, cur, env, mid
    from core.provider_refunds r join public.transactions t on t.id = r.transaction_id where r.id = p_id;
  elsif p_kind = 'payout' then
    select status, amount, currency, environment, merchant_id into st, amt, cur, env, mid from core.payouts where id = p_id;
  else return 'invalid'; end if;
  if st is null then return 'unknown'; end if;
  update core.reconciliation_runs set operations_checked = operations_checked + 1 where id = p_run;
  theirs := case when p_found = 'NOT_FOUND' then 'NOT_FOUND' else p_data ->> 'status' end;
  if st = 'completed' then
    ok := theirs = 'COMPLETED' and (p_data ->> 'currency') = cur::text and round((p_data ->> 'amount')::numeric * 100) = amt;
  else   -- échoué ou refusé chez nous : pawaPay ne doit pas l'avoir réussi
    ok := theirs in ('NOT_FOUND', 'FAILED', 'REJECTED');
  end if;
  if ok then return 'ok'; end if;
  perform core.open_issue(p_run, env, cur, mid, p_kind || '_mismatch', p_kind, p_id::text,
    jsonb_build_object('status', st, 'amount', amt, 'currency', cur), coalesce(p_data, jsonb_build_object('status', theirs)));
  return 'issue';
end $$;

-- Fin du passage : contrôle du grand livre contre les opérations, puis clôture.
create or replace function public.reconcile_finish(p_token text, p_run uuid, p_fetch_failures int)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare r record; st text;
begin
  if not core.check_payouts_token(p_token) then raise exception using errcode = '42501', message = 'forbidden'; end if;
  -- 1. Chaque opération terminée a exactement une écriture au grand livre, et aucune écriture sans opération terminée.
  for r in
    select 'deposit' k, p.id::text oid, p.environment env, p.currency cur, t.merchant_id mid,
           (select count(*) from core.ledger_transactions l where l.reference_type = 'deposit' and l.reference_id = p.id::text) n,
           p.status = 'completed' done
    from core.provider_payments p join public.installments i on i.id = p.installment_id join public.transactions t on t.id = i.transaction_id
    union all
    select 'refund', r2.id::text, r2.environment, r2.currency, t.merchant_id,
           (select count(*) from core.ledger_transactions l where l.reference_type = 'refund' and l.reference_id = r2.id::text), r2.status = 'completed'
    from core.provider_refunds r2 join public.transactions t on t.id = r2.transaction_id
    union all
    select 'payout', p.id::text, p.environment, p.currency, p.merchant_id,
           (select count(*) from core.ledger_transactions l where l.reference_type = 'payout' and l.reference_id = p.id::text), p.status = 'completed'
    from core.payouts p
  loop
    if (r.done and r.n <> 1) or (not r.done and r.n <> 0) then
      perform core.open_issue(p_run, r.env, r.cur, r.mid, 'ledger_entry_count', r.k, r.oid,
        jsonb_build_object('entries', case when r.done then 1 else 0 end), jsonb_build_object('entries', r.n));
    end if;
  end loop;
  -- 2. Solde dû à chaque marchand = encaissé − remboursé − versé (frais compris), au centime.
  for r in
    with ops as (
      select t.merchant_id mid, t.environment env, t.currency cur, p.amount v from core.provider_payments p
        join public.installments i on i.id = p.installment_id join public.transactions t on t.id = i.transaction_id where p.status = 'completed'
      union all select t.merchant_id, t.environment, t.currency, -r2.amount from core.provider_refunds r2 join public.transactions t on t.id = r2.transaction_id where r2.status = 'completed'
      union all select merchant_id, environment, currency, -gross from core.payouts where status = 'completed'),
    expected as (select mid, env, cur, sum(v) e from ops group by 1, 2, 3),
    booked as (
      select a.owner_id_txt mid_txt, a.environment env, a.currency cur, sum(case when e.direction = 'C' then e.amount else -e.amount end) b
      from (select id, environment, currency, split_part(code, ':', 2) owner_id_txt from core.ledger_accounts where code like 'merchant:%:payable:%') a
      join core.ledger_entries e on e.account_id = a.id group by 1, 2, 3)
    select coalesce(x.mid::text, y.mid_txt) mid, coalesce(x.env, y.env) env, coalesce(x.cur, y.cur) cur, coalesce(x.e, 0) e, coalesce(y.b, 0) b
    from expected x full join booked y on y.mid_txt = x.mid::text and y.env = x.env and y.cur = x.cur
  loop
    if r.e <> r.b then
      perform core.open_issue(p_run, r.env, r.cur, r.mid::uuid, 'merchant_balance_mismatch', 'merchant', r.mid,
        jsonb_build_object('balance', r.e), jsonb_build_object('balance', r.b));
    end if;
  end loop;
  -- 3. Argent chez pawaPay selon nos livres = encaissé − remboursé − versé au marchand (hors frais, restés chez pawaPay).
  for r in
    with ops as (
      select p.environment env, p.currency cur, p.amount v from core.provider_payments p where p.status = 'completed'
      union all select environment, currency, -amount from core.provider_refunds where status = 'completed'
      union all select environment, currency, -amount from core.payouts where status = 'completed'),
    expected as (select env, cur, sum(v) e from ops group by 1, 2),
    booked as (select a.environment env, a.currency cur, sum(case when e.direction = 'D' then e.amount else -e.amount end) b
               from core.ledger_accounts a join core.ledger_entries e on e.account_id = a.id where a.code like 'provider:pawapay:%' group by 1, 2)
    select coalesce(x.env, y.env) env, coalesce(x.cur, y.cur) cur, coalesce(x.e, 0) e, coalesce(y.b, 0) b
    from expected x full join booked y on y.env = x.env and y.cur = x.cur
  loop
    if r.e <> r.b then
      perform core.open_issue(p_run, r.env, r.cur, null, 'provider_balance_mismatch', 'provider', 'pawapay',
        jsonb_build_object('balance', r.e), jsonb_build_object('balance', r.b));
    end if;
  end loop;
  st := case when coalesce(p_fetch_failures, 0) = 0 then 'complete' else 'incomplete' end;
  update core.reconciliation_runs set status = st, finished_at = now(), fetch_failures = coalesce(p_fetch_failures, 0) where id = p_run;
  return (select to_jsonb(x) from core.reconciliation_runs x where id = p_run);
end $$;

-- ───────────────────────── Portail marchand : soldes et versements (propriétaire, administrateur, comptable)
create or replace function public.merchant_balances(p_merchant uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare roles public.member_role[] := array['owner', 'admin', 'accountant']::public.member_role[];
begin
  perform core.require_role(p_merchant, roles);
  return coalesce((select jsonb_agg(jsonb_build_object(
      'environment', e.env, 'currency', c.cur,
      'balance', coalesce((select sum(case when le.direction = 'C' then le.amount else -le.amount end) from core.ledger_entries le
                 join core.ledger_accounts a on a.id = le.account_id where a.code = 'merchant:' || p_merchant || ':payable:' || e.env || ':' || c.cur), 0),
      'payable_now', (core.payout_preview(p_merchant, e.env, c.cur) ->> 'amount')::bigint,
      'fees_now', (core.payout_preview(p_merchant, e.env, c.cur) ->> 'fees')::bigint,
      'blocked_by', core.payout_blocker(p_merchant, e.env, c.cur),
      'payout_in_progress', exists (select 1 from core.payouts p where p.merchant_id = p_merchant and p.environment = e.env and p.currency = c.cur
                                    and p.status in ('proposed', 'approved', 'sending', 'accepted'))) order by e.env, c.cur)
    from unnest(array['sandbox', 'live']::public.environment[]) e(env), unnest(array['USD', 'CDF']::public.currency[]) c(cur)
    where e.env = 'sandbox' or core.is_member(p_merchant, array['owner', 'admin', 'accountant']::public.member_role[])), '[]'::jsonb);
end $$;

create or replace function public.merchant_payouts(p_merchant uuid, p_env public.environment, p_limit int default 50)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform core.require_role(p_merchant, array['owner', 'admin', 'accountant']::public.member_role[]);
  return coalesce((select jsonb_agg(jsonb_build_object('payout_id', p.id, 'status', p.status, 'currency', p.currency, 'gross', p.gross,
      'fees', p.fees, 'amount', p.amount, 'provider', p.provider, 'phone_hint', '•••• ' || right(p.phone, 3),
      'created', p.created_at, 'completed', p.completed_at, 'failure_code', p.failure_code,
      'items', (select jsonb_agg(jsonb_build_object('kind', i.kind, 'transaction_id', i.transaction_id, 'order_id', t.order_id,
                  'gross', i.gross, 'fee', i.fee, 'net', i.net)) from core.payout_items i left join public.transactions t on t.id = i.transaction_id where i.payout_id = p.id))
    order by p.created_at desc)
    from (select * from core.payouts where merchant_id = p_merchant and environment = p_env order by created_at desc
          limit least(greatest(coalesce(p_limit, 50), 1), 100)) p), '[]'::jsonb);
end $$;

-- ───────────────────────── API : mouvements et résumé quotidien (doc développeur « Versements et rapprochement »)
-- Mouvements : encaissements, remboursements, lignes de versements terminés. Pagination par curseur (date, id).
create or replace function public.api_settlement_events(p_key uuid, p_from date, p_to date, p_limit int, p_after_at timestamptz, p_after_id text)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare k core.api_keys; lim int := least(greatest(coalesce(p_limit, 50), 1), 100); rows jsonb; tz text;
begin
  select * into k from core.api_keys where id = p_key and revoked_at is null;
  select coalesce((select timezone from core.merchant_plans where merchant_id = k.merchant_id limit 1), 'Africa/Kinshasa') into tz;
  with ev as (
    select p.updated_at at_, 'dep_' || p.id id, 'collection' event_type, t.order_id, t.id transaction_id, p.amount sales, 0::bigint refunds,
           0::bigint fees, null::bigint total_settled, null::uuid payout_id, p.currency
    from core.provider_payments p join public.installments i on i.id = p.installment_id join public.transactions t on t.id = i.transaction_id
    where p.status = 'completed' and t.merchant_id = k.merchant_id and t.environment = k.environment
    union all
    select r.updated_at, 'ref_' || r.id, 'refund', t.order_id, t.id, 0, r.amount, 0, null, null, r.currency
    from core.provider_refunds r join public.transactions t on t.id = r.transaction_id
    where r.status = 'completed' and t.merchant_id = k.merchant_id and t.environment = k.environment
    union all
    select po.completed_at, 'poi_' || it.id, case it.kind when 'fixed_fee' then 'payout_fee' when 'adjustment' then 'payout_adjustment' else 'payout' end,
           t.order_id, it.transaction_id, 0, 0, it.fee, it.net, po.id, po.currency
    from core.payout_items it join core.payouts po on po.id = it.payout_id left join public.transactions t on t.id = it.transaction_id
    where po.status = 'completed' and po.merchant_id = k.merchant_id and po.environment = k.environment),
  page as (
    select * from ev
    where (p_from is null or (at_ at time zone tz)::date >= p_from) and (p_to is null or (at_ at time zone tz)::date <= p_to)
      and (p_after_at is null or (at_, id) > (p_after_at, p_after_id))
    order by at_, id limit lim + 1)
  select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', id, 'date', (at_ at time zone tz)::date, 'at', to_char(at_ at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
           'event_type', event_type, 'order_id', order_id, 'transaction_id', transaction_id, 'sales', sales, 'refunds', refunds, 'fees', fees,
           'total_settled', total_settled, 'payout_id', payout_id, 'currency', currency, '_at', at_)) order by at_, id) into rows from page;
  rows := coalesce(rows, '[]'::jsonb);
  return jsonb_build_object('object', 'list', 'data', (select coalesce(jsonb_agg(x - '_at' order by o), '[]'::jsonb) from jsonb_array_elements(rows) with ordinality r(x, o) where o <= lim),
    'has_more', jsonb_array_length(rows) > lim,
    '_next', case when jsonb_array_length(rows) > lim then jsonb_build_object('at', rows -> (lim - 1) -> '_at', 'id', rows -> (lim - 1) ->> 'id') end);
end $$;

-- Résumé par jour (fuseau du marchand) et par devise.
create or replace function public.api_settlement_daily(p_key uuid, p_from date, p_to date)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare k core.api_keys; tz text;
begin
  select * into k from core.api_keys where id = p_key and revoked_at is null;
  select coalesce((select timezone from core.merchant_plans where merchant_id = k.merchant_id limit 1), 'Africa/Kinshasa') into tz;
  return jsonb_build_object('object', 'list', 'data', coalesce((select jsonb_agg(jsonb_build_object('date', d, 'currency', cur, 'sales', s, 'refunds', r,
      'fees', f, 'total_settled', ts, 'payouts', np) order by d, cur) from (
    select d, cur, sum(s) s, sum(r) r, sum(f) f, sum(ts) ts, sum(np) np from (
      select (p.updated_at at time zone tz)::date d, p.currency cur, p.amount s, 0 r, 0 f, 0 ts, 0 np
        from core.provider_payments p join public.installments i on i.id = p.installment_id join public.transactions t on t.id = i.transaction_id
        where p.status = 'completed' and t.merchant_id = k.merchant_id and t.environment = k.environment
      union all
      select (r2.updated_at at time zone tz)::date, r2.currency, 0, r2.amount, 0, 0, 0
        from core.provider_refunds r2 join public.transactions t on t.id = r2.transaction_id
        where r2.status = 'completed' and t.merchant_id = k.merchant_id and t.environment = k.environment
      union all
      select (po.completed_at at time zone tz)::date, po.currency, 0, 0, po.fees, po.amount, 1
        from core.payouts po where po.status = 'completed' and po.merchant_id = k.merchant_id and po.environment = k.environment) u
    where d between coalesce(p_from, '2000-01-01') and coalesce(p_to, '2999-12-31')
    group by d, cur) z), '[]'::jsonb));
end $$;

-- ───────────────────────── Planification
-- Chaque minute : envoi des versements validés et relecture de ceux en cours (seulement s'il y en a).
select cron.schedule('versements-pawapay', '* * * * *', $$
  select net.http_post(
    url := core.setting('payouts_function_url') #>> '{}',
    body := '{"action": "tick"}'::jsonb,
    headers := jsonb_build_object('Content-Type', 'application/json',
      'X-Dispatch-Token', (select decrypted_secret from vault.decrypted_secrets where name = 'payouts_dispatch_token')),
    timeout_milliseconds := 60000)
  where exists (select 1 from core.payouts where status in ('approved', 'sending', 'accepted'))
$$);
-- Chaque jour à 01:30 UTC (02:30 à Kinshasa) : rapprochement automatique (heure proposée).
select cron.schedule('rapprochement-quotidien', '30 1 * * *', $$
  select net.http_post(
    url := core.setting('payouts_function_url') #>> '{}',
    body := '{"action": "reconcile"}'::jsonb,
    headers := jsonb_build_object('Content-Type', 'application/json',
      'X-Dispatch-Token', (select decrypted_secret from vault.decrypted_secrets where name = 'payouts_dispatch_token')),
    timeout_milliseconds := 120000)
$$);

-- ───────────────────────── Droits
revoke all on function core.payout_candidates(uuid, public.environment, public.currency), core.payout_blocker(uuid, public.environment, public.currency),
  core.payout_preview(uuid, public.environment, public.currency), core.payout_preview_excluding(uuid), core.check_payouts_token(text),
  core.pawapay_amount(bigint, public.currency, text), core.open_issue(uuid, public.environment, public.currency, uuid, text, text, text, jsonb, jsonb)
  from public, anon, authenticated;
revoke all on function public.staff_propose_fee_rule(uuid, public.currency, int, bigint), public.staff_prepare_payout(uuid, public.environment, public.currency),
  public.staff_decide_money(text, uuid, text, text), public.staff_cancel_payout(uuid, text), public.staff_list_reconciliation(),
  public.staff_propose_issue_resolution(uuid, text), public.merchant_balances(uuid), public.merchant_payouts(uuid, public.environment, int) from public, anon;
grant execute on function public.staff_propose_fee_rule(uuid, public.currency, int, bigint), public.staff_prepare_payout(uuid, public.environment, public.currency),
  public.staff_decide_money(text, uuid, text, text), public.staff_cancel_payout(uuid, text), public.staff_list_reconciliation(),
  public.staff_propose_issue_resolution(uuid, text), public.merchant_balances(uuid), public.merchant_payouts(uuid, public.environment, int) to authenticated;
revoke all on function public.payouts_claim(text), public.payout_sent(text, uuid, text, jsonb), public.payout_settle(text, uuid, text, jsonb),
  public.reconcile_start(text), public.reconcile_check_op(text, uuid, text, uuid, text, jsonb), public.reconcile_finish(text, uuid, int),
  public.api_settlement_events(uuid, date, date, int, timestamptz, text), public.api_settlement_daily(uuid, date, date) from public, anon, authenticated;
grant execute on function public.payouts_claim(text), public.payout_sent(text, uuid, text, jsonb), public.payout_settle(text, uuid, text, jsonb),
  public.reconcile_start(text), public.reconcile_check_op(text, uuid, text, uuid, text, jsonb), public.reconcile_finish(text, uuid, int),
  public.api_settlement_events(uuid, date, date, int, timestamptz, text), public.api_settlement_daily(uuid, date, date) to service_role;
grant select, insert, update on core.payouts, core.reconciliation_runs, core.reconciliation_issues to service_role;
grant select, insert on core.payout_items, core.merchant_fee_rules, core.money_approvals to service_role;

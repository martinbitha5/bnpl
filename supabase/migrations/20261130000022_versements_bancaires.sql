-- Étape 9, suite (demande du porteur du projet, 30/11/2026) : versements sur COMPTE BANCAIRE, prêts à être branchés.
-- Aucune banque n'offre encore d'API à Goblaire Pay : le mode est « manuel contrôlé » (réglage bank_payout_mode) :
--   1. versement préparé et validé comme un versement Mobile Money (deux personnes) ;
--   2. un administrateur obtient l'ordre de virement (bénéficiaire, banque, compte, montant, référence GP-…) ;
--   3. il passe le virement dans le portail de la banque de Goblaire Pay et enregistre la référence de la banque ;
--   4. une AUTRE personne confirme après l'avoir vu sur le relevé bancaire : alors seulement le grand livre est écrit.
-- Quand une banque fournira une API, son connecteur remplacera les étapes 2 à 4 sans changer le reste.
-- Liste des banques : registre « Banques agréées » de la Banque Centrale du Congo, https://www.bcc.cd/intermediaires-financiers/banques-agreees
-- (lu le 30/11/2026, 16 banques, aucune date de liste affichée). Codes SWIFT/BIC et format du RIB : NON publiés par la BCC, à définir.

insert into core.settings (key, value, note) values
  ('bank_payout_mode', '"manual"', 'Décidé le 30/11/2026 : virement passé à la main par l''équipe en attendant un connecteur bancaire'),
  ('bank_account_number_pattern', '"^[A-Z0-9]{8,34}$"', 'Valeur proposée (contrôle large) : le format exact du RIB congolais n''est pas publié par la BCC, à définir par banque'),
  ('goblaire_bank_account', 'null', 'À définir : banque et compte de Goblaire Pay d''où partent les virements');

-- ───────────────────────── Banques agréées (registre BCC)
create table core.banks (
  code text primary key check (code ~ '^[a-z0-9_]{2,40}$'),
  legal_name text not null,
  short_name text not null,
  license_ref text,                 -- autorisation de fonctionnement, telle que publiée par la BCC
  head_office text,
  swift_bic text check (swift_bic ~ '^[A-Z]{6}[A-Z0-9]{2}([A-Z0-9]{3})?$'),   -- à renseigner quand vérifié
  account_number_pattern text,      -- format propre à la banque, à renseigner quand vérifié
  payouts_enabled boolean not null default true,
  source text not null,
  added_at timestamptz not null default now()
);
alter table core.banks enable row level security;
insert into core.banks (code, legal_name, short_name, license_ref, head_office, source) values
  ('uba', 'United Bank For Africa DRC SA', 'UBA', 'Lettre Gouv. D.14/n°000170 du 06/03/2009', 'Kinshasa', 'BCC, banques agréées, lu le 30/11/2026'),
  ('tmb', 'Trust Merchant Bank', 'TMB', 'Décret Présidentiel N°04/022 du 15/03/2004', 'Lubumbashi', 'BCC, banques agréées, lu le 30/11/2026'),
  ('standard_bank', 'Standard Bank Congo', 'Standard Bank', 'Ordonnance Présidentielle n° 73/215 du 25/07/1973', 'Kinshasa', 'BCC, banques agréées, lu le 30/11/2026'),
  ('solidaire_banque', 'Solidaire Banque SA', 'Solidaire Banque', 'Lettre Gouv. D.14/n°01556 du 12/12/2005', 'Kinshasa', 'BCC, banques agréées, lu le 30/11/2026'),
  ('sofibanque', 'Sofibanque SA', 'Sofibanque', 'Lettre Gouv. D.14/n°1137 du 08/09/2006', 'Kinshasa', 'BCC, banques agréées, lu le 30/11/2026'),
  ('rawbank', 'Rawbank', 'Rawbank', 'Décret Présidentiel N°40/2001 du 08/08/2001', 'Kinshasa', 'BCC, banques agréées, lu le 30/11/2026'),
  ('megabank', 'MEGABANK DRC SA', 'Megabank', null, null, 'BCC, banques agréées, lu le 30/11/2026 (autorisation et siège non affichés)'),
  ('fbnbank', 'FBNBANK DRC SA', 'FBNBank', 'Ordonnance Présidentielle n° 94/035 du 06/04/1994', 'Kinshasa', 'BCC, banques agréées, lu le 30/11/2026'),
  ('equity_bcdc', 'Equity Banque Commerciale du Congo SA', 'Equity BCDC', null, 'Kinshasa', 'BCC, banques agréées, lu le 30/11/2026 (autorisation affichée « -- »)'),
  ('ecobank', 'Ecobank', 'Ecobank', 'Lettre Gouv. D.14/n°001317 du 28/09/2007', 'Kinshasa', 'BCC, banques agréées, lu le 30/11/2026'),
  ('citi', 'Citi Group Congo SA', 'Citi', 'Décret présidentiel N°71/098 du 01/06/1971', 'Kinshasa', 'BCC, banques agréées, lu le 30/11/2026'),
  ('crdb', 'CRDB Bank DR Congo SA', 'CRDB', 'Lettre Gouv. D.120/n°000985 du 28 avril 2023', 'Lubumbashi', 'BCC, banques agréées, lu le 30/11/2026'),
  ('boa', 'Bank Of Africa RDC SA', 'BOA', 'Lettre Gouv. D.14/n°001456 du 12/11/2008', 'Kinshasa', 'BCC, banques agréées, lu le 30/11/2026'),
  ('bgfibank', 'BGFibank', 'BGFIBank', 'Lettre Gouv. D.14/n° 000428 du 05 mars 2010', 'Kinshasa', 'BCC, banques agréées, lu le 30/11/2026'),
  ('afriland', 'Afriland First Bank CD SA', 'Afriland First Bank', 'Lettre Gouv. D.14/n°00297 du 03/03/2005', 'Kinshasa', 'BCC, banques agréées, lu le 30/11/2026'),
  ('access_bank', 'Access Bank RDC', 'Access Bank', 'Lettre Gouv. D.14/n°00799 du 07/06/2005', 'Kinshasa', 'BCC, banques agréées, lu le 30/11/2026');

-- Liste pour le formulaire du portail (aucune donnée sensible).
create or replace function public.list_banks()
returns table (code text, name text, legal_name text, head_office text)
language sql stable security definer set search_path = '' as $$
  select code, short_name, legal_name, head_office from core.banks where payouts_enabled order by short_name
$$;

-- ───────────────────────── Comptes de versement bancaires
alter table public.payout_accounts add column bank_code text references core.banks (code);
alter table public.payout_accounts add constraint payout_bank_code check (method <> 'bank' or bank_code is not null);
create index payout_accounts_bank_idx on public.payout_accounts (bank_code);

drop function public.add_payout_account(uuid, public.payout_method, public.currency, text, public.mobile_operator, text, text, text);
-- Seul le propriétaire propose un compte ; il ne devient actif qu'après double validation par l'équipe (inchangé).
-- Banque : choisie dans la liste BCC ; numéro de compte normalisé (espaces et tirets retirés, majuscules) puis contrôlé.
create or replace function public.add_payout_account(p_merchant uuid, p_method public.payout_method, p_currency public.currency,
  p_account_holder text, p_operator public.mobile_operator default null, p_phone text default null,
  p_bank_code text default null, p_account_number text default null)
returns uuid language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := core.require_role(p_merchant, array['owner']::public.member_role[]); pid uuid; b core.banks; acc text;
begin
  if not core.hit_rate_limit('payout_account:' || p_merchant, 5, interval '1 day') then
    raise exception using errcode = 'P0001', message = 'rate_limited';
  end if;
  if coalesce(length(btrim(p_account_holder)), 0) not between 2 and 200 then raise exception using errcode = '22023', message = 'invalid_field:account_holder'; end if;
  if p_method = 'bank' then
    select * into b from core.banks where code = p_bank_code and payouts_enabled;
    if b.code is null then raise exception using errcode = '22023', message = 'invalid_field:bank_code'; end if;
    acc := upper(regexp_replace(coalesce(p_account_number, ''), '[\s-]', '', 'g'));
    if acc !~ coalesce(b.account_number_pattern, core.setting('bank_account_number_pattern') #>> '{}') then
      raise exception using errcode = '22023', message = 'invalid_field:account_number'; end if;
    insert into public.payout_accounts (merchant_id, method, currency, bank_code, bank_name, account_number, account_holder, created_by)
    values (p_merchant, 'bank', p_currency, b.code, b.legal_name, acc, btrim(p_account_holder), uid) returning id into pid;
  else
    if p_operator is null then raise exception using errcode = '22023', message = 'invalid_field:operator'; end if;
    if coalesce(btrim(p_phone), '') !~ '^\+243[0-9]{9}$' then raise exception using errcode = '22023', message = 'invalid_field:phone'; end if;
    insert into public.payout_accounts (merchant_id, method, currency, operator, phone_number, account_holder, created_by)
    values (p_merchant, 'mobile_money', p_currency, p_operator, btrim(p_phone), btrim(p_account_holder), uid) returning id into pid;
  end if;
  perform core.audit('user', uid::text, 'payout_account.proposed', 'merchant', p_merchant::text,
    jsonb_build_object('payout_account', pid, 'method', p_method, 'bank', p_bank_code));
  return pid;
end $$;

-- ───────────────────────── Versements : canal Mobile Money ou banque
alter table core.payouts add column channel text not null default 'mobile_money' check (channel in ('mobile_money', 'bank'));
alter table core.payouts add column bank_code text references core.banks (code);
alter table core.payouts add column account_number text;
alter table core.payouts add column account_holder text;
alter table core.payouts add column bank_reference text check (length(bank_reference) between 3 and 100);
alter table core.payouts add column executed_by uuid references auth.users (id);
alter table core.payouts add column executed_at timestamptz;
alter table core.payouts alter column phone drop not null;
alter table core.payouts add constraint payout_channel check (
  (channel = 'mobile_money' and phone is not null and bank_code is null and account_number is null)
  or (channel = 'bank' and phone is null and bank_code is not null and account_number is not null and account_holder is not null));
create index payouts_bank_idx on core.payouts (bank_code);
create index payouts_executed_by_idx on core.payouts (executed_by);

-- Figé : la référence et l'exécution bancaires s'ajoutent, rien d'autre ne change.
create or replace function core.freeze_payout() returns trigger
language plpgsql set search_path = '' as $$
declare free text[] := array['status', 'failure_code', 'last_payload', 'approved_by', 'updated_at', 'sent_at', 'completed_at',
                             'bank_reference', 'executed_by', 'executed_at'];
begin
  if tg_op = 'DELETE' then raise exception 'Suppression interdite sur %', tg_table_name; end if;
  if (to_jsonb(new) - free) is distinct from (to_jsonb(old) - free) then
    raise exception 'Versement figé : montants, compte et destinataire ne changent jamais après la préparation';
  end if;
  if old.bank_reference is not null and new.bank_reference is distinct from old.bank_reference then
    raise exception 'Versement figé : la référence bancaire ne change plus';
  end if;
  if old.status in ('completed', 'failed', 'canceled') and new.status is distinct from old.status then
    raise exception 'Versement terminé : statut définitif';
  end if;
  return new;
end $$;

-- Blocages : la banque est acceptée si elle est dans la liste et active ; Afrimoney reste indisponible.
create or replace function core.payout_blocker(p_merchant uuid, p_env public.environment, p_currency public.currency)
returns text language plpgsql stable security definer set search_path = '' as $$
declare st public.merchant_status; acc public.payout_accounts; last_run timestamptz;
begin
  select status into st from public.merchants where id = p_merchant;
  if st is null then return 'not_found'; end if;
  if st in ('suspended', 'closed') or (p_env = 'live' and st <> 'active') then return 'merchant_not_allowed'; end if;
  select * into acc from public.payout_accounts where merchant_id = p_merchant and currency = p_currency and status = 'active';
  if acc.id is null then return 'no_payout_account'; end if;
  if acc.method = 'mobile_money' and not (core.setting('pawapay_payout_providers') ? acc.operator::text) then return 'payout_method_unavailable'; end if;
  if acc.method = 'bank' and not exists (select 1 from core.banks where code = acc.bank_code and payouts_enabled) then return 'payout_method_unavailable'; end if;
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

create or replace function core.payout_preview(p_merchant uuid, p_env public.environment, p_currency public.currency)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare fr core.merchant_fee_rules; acc public.payout_accounts; items jsonb := '[]'::jsonb; c record; fee bigint;
        gross bigint := 0; fees bigint := 0; net bigint; r bigint; biggest int; i int; prov text;
begin
  select * into fr from core.merchant_fee_rules where merchant_id = p_merchant and currency = p_currency and status = 'approved';
  select * into acc from public.payout_accounts where merchant_id = p_merchant and currency = p_currency and status = 'active';
  prov := case when acc.method = 'bank' then 'BANK_' || upper(core.setting('bank_payout_mode') #>> '{}')
               else core.setting('pawapay_payout_providers') ->> acc.operator::text end;
  for c in select * from core.payout_candidates(p_merchant, p_env, p_currency) order by gross desc loop
    fee := case when c.kind = 'transaction' and c.gross > 0 and fr.id is not null then round(c.gross * fr.rate_bps / 10000.0)::bigint else 0 end;
    items := items || jsonb_build_object('kind', c.kind, 'transaction_id', c.transaction_id, 'gross', c.gross, 'fee', fee);
  end loop;
  if jsonb_array_length(items) > 0 and fr.id is not null and fr.fixed_per_payout > 0 then
    items := items || jsonb_build_object('kind', 'fixed_fee', 'transaction_id', null, 'gross', 0, 'fee', fr.fixed_per_payout);
  end if;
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
    'payout_account_id', acc.id, 'provider', prov, 'channel', acc.method,
    'phone', case when acc.method = 'mobile_money' then ltrim(acc.phone_number, '+') end,
    'bank_code', acc.bank_code, 'account_number', acc.account_number, 'account_holder', acc.account_holder);
end $$;

create or replace function public.staff_prepare_payout(p_merchant uuid, p_env public.environment, p_currency public.currency)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff_admin(); b text; pv jsonb; pid uuid := gen_random_uuid(); it jsonb; bank boolean;
begin
  perform 1 from public.merchants where id = p_merchant for update;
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
  bank := pv ->> 'channel' = 'bank';
  insert into core.payouts (id, merchant_id, environment, currency, payout_account_id, provider, channel, phone, bank_code, account_number,
                            account_holder, gross, fees, amount, fee_rule_id, prepared_by)
  values (pid, p_merchant, p_env, p_currency, (pv ->> 'payout_account_id')::uuid, pv ->> 'provider', pv ->> 'channel', pv ->> 'phone',
          case when bank then pv ->> 'bank_code' end, case when bank then pv ->> 'account_number' end, case when bank then pv ->> 'account_holder' end,
          (pv ->> 'gross')::bigint, (pv ->> 'fees')::bigint, (pv ->> 'amount')::bigint, (pv ->> 'fee_rule_id')::uuid, sid);
  for it in select * from jsonb_array_elements(pv -> 'items') loop
    insert into core.payout_items (payout_id, kind, transaction_id, gross, fee, net)
    values (pid, it ->> 'kind', (it ->> 'transaction_id')::uuid, (it ->> 'gross')::bigint, (it ->> 'fee')::bigint,
            (it ->> 'gross')::bigint - (it ->> 'fee')::bigint);
  end loop;
  perform core.audit('staff', sid::text, 'payout.prepared', 'merchant', p_merchant::text,
    jsonb_build_object('payout', pid, 'amount', pv -> 'amount', 'fees', pv -> 'fees', 'currency', p_currency, 'channel', pv ->> 'channel'), p_env);
  return jsonb_build_object('payout_id', pid, 'channel', pv ->> 'channel', 'gross', pv -> 'gross', 'fees', pv -> 'fees', 'amount', pv -> 'amount',
    'currency', p_currency, 'provider', pv ->> 'provider',
    'destination_hint', case when bank then (select short_name from core.banks where code = pv ->> 'bank_code') || ' •••• ' || right(pv ->> 'account_number', 4)
                             else '•••• ' || right(pv ->> 'phone', 3) end,
    'items', pv -> 'items');
end $$;

-- Mobile Money uniquement : les versements bancaires ne passent jamais par pawaPay.
create or replace function public.payouts_claim(p_token text)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare out_send jsonb := '[]'::jsonb; out_check jsonb := '[]'::jsonb; p core.payouts;
begin
  if not core.check_payouts_token(p_token) then raise exception using errcode = '42501', message = 'forbidden'; end if;
  for p in select * from core.payouts where channel = 'mobile_money'
             and (status = 'approved' or (status = 'sending' and updated_at < now() - interval '2 minutes'))
           order by created_at limit 10 for update skip locked loop
    if p.environment = 'live' and not exists (select 1 from vault.secrets where name = 'pawapay_live_token') then continue; end if;
    update core.payouts set status = 'sending', sent_at = coalesce(sent_at, now()) where id = p.id;
    out_send := out_send || jsonb_build_object('payout_id', p.id, 'environment', p.environment, 'request', jsonb_build_object(
      'payoutId', p.id, 'amount', core.pawapay_amount(p.amount, p.currency, p.provider), 'currency', p.currency,
      'recipient', jsonb_build_object('type', 'MMO', 'accountDetails', jsonb_build_object('phoneNumber', p.phone, 'provider', p.provider)),
      'clientReferenceId', 'GP-' || left(p.id::text, 8), 'customerMessage', core.setting('payout_customer_message') #>> '{}'));
  end loop;
  select coalesce(jsonb_agg(jsonb_build_object('payout_id', id, 'environment', environment)), '[]'::jsonb) into out_check
  from (select id, environment from core.payouts where channel = 'mobile_money' and status = 'accepted' and updated_at < now() - interval '1 minute'
        order by updated_at limit 20) x;
  return jsonb_build_object('send', out_send, 'check', out_check);
end $$;

-- Écritures d'un versement terminé (commun aux deux canaux).
-- Mobile Money : l'argent sort de chez pawaPay. Banque : il sort du compte bancaire de Goblaire Pay (banque à définir) ;
-- l'alimentation de ce compte depuis pawaPay se fait hors système (règlement pawaPay) : à définir.
create or replace function core.book_payout(p_payout uuid) returns void
language plpgsql volatile security definer set search_path = '' as $$
declare p core.payouts; lt uuid; a_cash uuid; a_merchant uuid; a_fees uuid; cash_code text;
begin
  select * into p from core.payouts where id = p_payout;
  cash_code := case when p.channel = 'bank' then 'platform:bank:' || p.environment || ':' || p.currency
                    else 'provider:pawapay:' || p.environment || ':' || p.currency end;
  insert into core.ledger_accounts (code, kind, owner_type, currency, environment)
  values (cash_code, 'asset', case when p.channel = 'bank' then 'platform' else 'provider' end, p.currency, p.environment),
         ('merchant:' || p.merchant_id || ':payable:' || p.environment || ':' || p.currency, 'liability', 'merchant', p.currency, p.environment),
         ('platform:fees:' || p.environment || ':' || p.currency, 'revenue', 'platform', p.currency, p.environment)
  on conflict (code) do nothing;
  select id into a_cash from core.ledger_accounts where code = cash_code;
  select id into a_merchant from core.ledger_accounts where code = 'merchant:' || p.merchant_id || ':payable:' || p.environment || ':' || p.currency;
  select id into a_fees from core.ledger_accounts where code = 'platform:fees:' || p.environment || ':' || p.currency;
  insert into core.ledger_transactions (environment, kind, reference_type, reference_id) values (p.environment, 'payout', 'payout', p.id::text) returning id into lt;
  insert into core.ledger_entries (transaction_id, account_id, direction, amount, currency) values (lt, a_merchant, 'D', p.gross, p.currency);
  insert into core.ledger_entries (transaction_id, account_id, direction, amount, currency) values (lt, a_cash, 'C', p.amount, p.currency);
  if p.fees > 0 then
    insert into core.ledger_entries (transaction_id, account_id, direction, amount, currency) values (lt, a_fees, 'C', p.fees, p.currency);
  end if;
  perform core.emit_webhook_event(p.merchant_id, p.environment, 'payout.paid', jsonb_strip_nulls(jsonb_build_object(
    'payout_id', p.id, 'channel', p.channel, 'amount', p.amount, 'fees', p.fees, 'gross', p.gross, 'currency', p.currency,
    'bank_reference', p.bank_reference,
    'transactions', (select count(*) from core.payout_items where payout_id = p.id and transaction_id is not null),
    'paid_at', to_char(now() at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'))));
end $$;

create or replace function public.payout_settle(p_token text, p_payout uuid, p_found text, p_data jsonb)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare p core.payouts; amt bigint;
begin
  if not core.check_payouts_token(p_token) then raise exception using errcode = '42501', message = 'forbidden'; end if;
  select * into p from core.payouts where id = p_payout for update;
  if p.id is null or p.channel <> 'mobile_money' then return 'unknown'; end if;
  if p.status in ('completed', 'failed', 'canceled') then return 'already_' || p.status; end if;
  if p.status not in ('sending', 'accepted') then return 'ignored'; end if;
  if p_found = 'NOT_FOUND' then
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
  perform core.book_payout(p.id);
  perform core.audit('provider', 'pawapay', 'payout.completed', 'merchant', p.merchant_id::text, jsonb_build_object('payout', p.id, 'amount', p.amount), p.environment);
  return 'completed';
end $$;

-- ───────────────────────── Virement bancaire manuel (équipe)
-- Ordre de virement à saisir dans le portail de la banque de Goblaire Pay. Chaque lecture est tracée.
create or replace function public.staff_bank_transfer_order(p_payout uuid)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff_admin(); p core.payouts; b core.banks; m public.merchants;
begin
  select * into p from core.payouts where id = p_payout;
  if p.id is null or p.channel <> 'bank' then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if p.status <> 'approved' then raise exception using errcode = 'P0001', message = 'payout_' || p.status; end if;
  if exists (select 1 from public.merchant_members where merchant_id = p.merchant_id and user_id = sid) then
    raise exception using errcode = '42501', message = 'conflict_of_interest'; end if;
  select * into b from core.banks where code = p.bank_code;
  select * into m from public.merchants where id = p.merchant_id;
  perform core.audit('staff', sid::text, 'payout.bank_order_viewed', 'merchant', p.merchant_id::text, jsonb_build_object('payout', p.id), p.environment);
  return jsonb_build_object('payout_id', p.id, 'environment', p.environment, 'reference', 'GP-' || upper(left(replace(p.id::text, '-', ''), 12)),
    'amount', p.amount, 'amount_text', to_char(p.amount / 100.0, 'FM999G999G999G990D00'), 'currency', p.currency,
    'beneficiary', p.account_holder, 'merchant', coalesce(m.trade_name, m.legal_name),
    'bank', b.legal_name, 'bank_swift', b.swift_bic, 'account_number', p.account_number,
    'debit_account', core.setting('goblaire_bank_account'));
end $$;

-- 1re personne : le virement est passé, référence de la banque enregistrée.
create or replace function public.staff_record_bank_execution(p_payout uuid, p_bank_reference text)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff_admin(); p core.payouts;
begin
  if coalesce(length(btrim(p_bank_reference)), 0) not between 3 and 100 or p_bank_reference ~ '[<>"''`\\]' then
    raise exception using errcode = '22023', message = 'invalid_field:bank_reference'; end if;
  select * into p from core.payouts where id = p_payout for update;
  if p.id is null or p.channel <> 'bank' then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if p.status <> 'approved' then raise exception using errcode = 'P0001', message = 'payout_' || p.status; end if;
  if exists (select 1 from public.merchant_members where merchant_id = p.merchant_id and user_id = sid) then
    raise exception using errcode = '42501', message = 'conflict_of_interest'; end if;
  update core.payouts set status = 'sending', bank_reference = btrim(p_bank_reference), executed_by = sid, executed_at = now(), sent_at = now() where id = p.id;
  perform core.audit('staff', sid::text, 'payout.bank_executed', 'merchant', p.merchant_id::text, jsonb_build_object('payout', p.id, 'reference', btrim(p_bank_reference)), p.environment);
end $$;

-- 2e personne (ni celle qui a passé le virement, ni un membre du marchand) : débit vu sur le relevé → terminé.
create or replace function public.staff_confirm_bank_payout(p_payout uuid, p_comment text)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff(); p core.payouts;
begin
  if coalesce(length(btrim(p_comment)), 0) not between 3 and 1000 then raise exception using errcode = '22023', message = 'invalid_field:comment'; end if;
  select * into p from core.payouts where id = p_payout for update;
  if p.id is null or p.channel <> 'bank' then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if p.status <> 'sending' then raise exception using errcode = 'P0001', message = 'payout_' || p.status; end if;
  if sid = p.executed_by then raise exception using errcode = '42501', message = 'author_cannot_approve'; end if;
  if exists (select 1 from public.merchant_members where merchant_id = p.merchant_id and user_id = sid) then
    raise exception using errcode = '42501', message = 'conflict_of_interest'; end if;
  insert into core.money_approvals (object_type, object_id, staff_id, decision, comment) values ('payout', p.id, sid, 'approve', 'Relevé bancaire : ' || btrim(p_comment));
  update core.payouts set status = 'completed', completed_at = now() where id = p.id;
  perform core.book_payout(p.id);
  perform core.audit('staff', sid::text, 'payout.bank_confirmed', 'merchant', p.merchant_id::text, jsonb_build_object('payout', p.id, 'comment', p_comment), p.environment);
end $$;

-- Échec (virement refusé ou retourné par la banque) : l'argent redevient versable ; rien n'est écrit au grand livre.
create or replace function public.staff_fail_bank_payout(p_payout uuid, p_reason text)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff_admin(); p core.payouts;
begin
  if coalesce(length(btrim(p_reason)), 0) not between 3 and 60 then raise exception using errcode = '22023', message = 'invalid_field:reason'; end if;
  select * into p from core.payouts where id = p_payout for update;
  if p.id is null or p.channel <> 'bank' then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if p.status not in ('approved', 'sending') then raise exception using errcode = 'P0001', message = 'payout_' || p.status; end if;
  update core.payouts set status = 'failed', failure_code = btrim(p_reason) where id = p.id;
  perform core.audit('staff', sid::text, 'payout.bank_failed', 'merchant', p.merchant_id::text, jsonb_build_object('payout', p.id, 'reason', p_reason), p.environment);
end $$;

-- Liste de travail de l'équipe : versements bancaires validés à passer, et passés à confirmer.
create or replace function public.staff_bank_payouts_pending()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform core.require_staff();
  return coalesce((select jsonb_agg(jsonb_build_object('payout_id', p.id, 'status', p.status, 'environment', p.environment,
      'merchant', coalesce(m.trade_name, m.legal_name), 'amount', p.amount, 'currency', p.currency, 'bank', b.short_name,
      'account_hint', '•••• ' || right(p.account_number, 4), 'bank_reference', p.bank_reference, 'executed_at', p.executed_at,
      'approved_at', p.updated_at) order by p.created_at)
    from core.payouts p join public.merchants m on m.id = p.merchant_id join core.banks b on b.code = p.bank_code
    where p.channel = 'bank' and p.status in ('approved', 'sending')), '[]'::jsonb);
end $$;

-- ───────────────────────── Rapprochement : les virements bancaires ne sont pas relus chez pawaPay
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
      where channel = 'mobile_money' and status in ('completed', 'failed') and updated_at >= since) x;
  return jsonb_build_object('run_id', rid, 'operations', ops);
end $$;

-- Contrôles du grand livre : le compte « argent chez pawaPay » ne compte que les versements Mobile Money ;
-- le compte bancaire de Goblaire Pay doit refléter exactement les virements confirmés.
create or replace function public.reconcile_finish(p_token text, p_run uuid, p_fetch_failures int)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare r record; st text;
begin
  if not core.check_payouts_token(p_token) then raise exception using errcode = '42501', message = 'forbidden'; end if;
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
  for r in
    select l.id lid, l.environment env, l.reference_type rt, l.reference_id rid from core.ledger_transactions l
    where (l.reference_type = 'deposit' and not exists (select 1 from core.provider_payments p where p.id::text = l.reference_id))
       or (l.reference_type = 'refund' and not exists (select 1 from core.provider_refunds x where x.id::text = l.reference_id))
       or (l.reference_type = 'payout' and not exists (select 1 from core.payouts x where x.id::text = l.reference_id))
  loop
    continue when exists (select 1 from core.reconciliation_issues i where i.kind = 'ledger_orphan' and i.object_id = r.lid::text and i.status = 'resolved');
    perform core.open_issue(p_run, r.env, null, null, 'ledger_orphan', 'ledger_transaction', r.lid::text,
      jsonb_build_object('reference', null), jsonb_build_object('reference_type', r.rt, 'reference_id', r.rid));
  end loop;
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
  for r in
    with ops as (
      select p.environment env, p.currency cur, p.amount v, 'provider:pawapay' acc from core.provider_payments p where p.status = 'completed'
      union all select environment, currency, -amount, 'provider:pawapay' from core.provider_refunds where status = 'completed'
      union all select environment, currency, -amount, case when channel = 'bank' then 'platform:bank' else 'provider:pawapay' end
        from core.payouts where status = 'completed'),
    expected as (select acc, env, cur, sum(v) e from ops group by 1, 2, 3),
    booked as (select split_part(a.code, ':', 1) || ':' || split_part(a.code, ':', 2) acc, a.environment env, a.currency cur,
                      sum(case when e.direction = 'D' then e.amount else -e.amount end) b
               from core.ledger_accounts a join core.ledger_entries e on e.account_id = a.id
               where a.code like 'provider:pawapay:%' or a.code like 'platform:bank:%' group by 1, 2, 3)
    select coalesce(x.acc, y.acc) acc, coalesce(x.env, y.env) env, coalesce(x.cur, y.cur) cur, coalesce(x.e, 0) e, coalesce(y.b, 0) b
    from expected x full join booked y on y.acc = x.acc and y.env = x.env and y.cur = x.cur
  loop
    if r.e <> r.b then
      perform core.open_issue(p_run, r.env, r.cur, null, case when r.acc = 'platform:bank' then 'bank_balance_mismatch' else 'provider_balance_mismatch' end,
        case when r.acc = 'platform:bank' then 'bank' else 'provider' end, case when r.acc = 'platform:bank' then 'goblaire_bank' else 'pawapay' end,
        jsonb_build_object('balance', r.e), jsonb_build_object('balance', r.b));
    end if;
  end loop;
  st := case when coalesce(p_fetch_failures, 0) = 0 then 'complete' else 'incomplete' end;
  update core.reconciliation_runs set status = st, finished_at = now(), fetch_failures = coalesce(p_fetch_failures, 0) where id = p_run;
  return (select to_jsonb(x) from core.reconciliation_runs x where id = p_run);
end $$;

-- Portail : la liste des versements montre aussi le canal et la banque (numéro masqué).
create or replace function public.merchant_payouts(p_merchant uuid, p_env public.environment, p_limit int default 50)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform core.require_role(p_merchant, array['owner', 'admin', 'accountant']::public.member_role[]);
  return coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('payout_id', p.id, 'status', p.status, 'channel', p.channel,
      'currency', p.currency, 'gross', p.gross, 'fees', p.fees, 'amount', p.amount,
      'destination_hint', case when p.channel = 'bank' then (select short_name from core.banks where code = p.bank_code) || ' •••• ' || right(p.account_number, 4)
                               else '•••• ' || right(p.phone, 3) end,
      'bank_reference', p.bank_reference, 'created', p.created_at, 'completed', p.completed_at, 'failure_code', p.failure_code,
      'items', (select jsonb_agg(jsonb_build_object('kind', i.kind, 'transaction_id', i.transaction_id, 'order_id', t.order_id,
                  'gross', i.gross, 'fee', i.fee, 'net', i.net)) from core.payout_items i left join public.transactions t on t.id = i.transaction_id where i.payout_id = p.id)))
    order by p.created_at desc)
    from (select * from core.payouts where merchant_id = p_merchant and environment = p_env order by created_at desc
          limit least(greatest(coalesce(p_limit, 50), 1), 100)) p), '[]'::jsonb);
end $$;

-- ───────────────────────── Droits
revoke all on function core.book_payout(uuid) from public, anon, authenticated;
revoke all on function public.list_banks(), public.add_payout_account(uuid, public.payout_method, public.currency, text, public.mobile_operator, text, text, text),
  public.staff_bank_transfer_order(uuid), public.staff_record_bank_execution(uuid, text), public.staff_confirm_bank_payout(uuid, text),
  public.staff_fail_bank_payout(uuid, text), public.staff_bank_payouts_pending() from public, anon;
grant execute on function public.list_banks(), public.add_payout_account(uuid, public.payout_method, public.currency, text, public.mobile_operator, text, text, text),
  public.staff_bank_transfer_order(uuid), public.staff_record_bank_execution(uuid, text), public.staff_confirm_bank_payout(uuid, text),
  public.staff_fail_bank_payout(uuid, text), public.staff_bank_payouts_pending() to authenticated;
grant select on core.banks to service_role;

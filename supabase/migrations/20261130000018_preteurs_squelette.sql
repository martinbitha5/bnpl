-- Étape 7 (docs/plan-systeme.md) : prêteurs partenaires, SQUELETTE NEUTRE (décision du porteur du projet, 30/11/2026).
-- BLOQUANT : identité des partenaires, contrats, grilles d'octroi, mode d'échange technique (cahier-modele-partenaires §6).
-- Ce fichier ne contient AUCUN partenaire, AUCUNE valeur de grille, AUCUNE règle de choix du prêteur, AUCUN rapport :
-- seulement les structures qui recevront ces données, et la double validation par l'équipe (cahier-securite §4).
-- - fiche prêteur : nom, type (banque / institution de microfinance), numéro d'agrément, identifiants RCCM / Id. Nat. / NIF ;
-- - grille d'octroi VERSIONNÉE : contenu libre (format à définir avec chaque prêteur), jamais modifiée une fois proposée ;
-- - enveloppe : montant maximal par environnement et par devise, versionnée ;
-- - chaque transaction indique le prêteur qui la finance (obligatoire pour un crédit, interdit pour un prépaiement).
-- Toute activation, grille ou enveloppe exige 2 validations (réglage approvals_required) de 2 membres de l'équipe
-- différents, autres que celui qui a fait la proposition. Une suspension est immédiate ; la réactivation repasse
-- par la double validation.

insert into core.settings (key, value, note) values
  ('lender_grid_max_bytes', '50000', 'Valeur proposée : taille maximale du contenu d''une grille d''octroi');

create type public.lender_kind as enum ('bank', 'microfinance');

-- Rôle « admin » de l'équipe exigé pour proposer et suspendre.
create or replace function core.require_staff_admin() returns uuid
language plpgsql stable security definer set search_path = '' as $$
declare uid uuid := core.require_aal2();
begin
  if not exists (select 1 from core.staff where user_id = uid and active and role = 'admin') then
    raise exception using errcode = '42501', message = 'forbidden';
  end if;
  return uid;
end $$;

-- ───────────────────────── Fiche prêteur
create table core.lenders (
  id uuid primary key default gen_random_uuid(),
  legal_name text not null check (length(legal_name) between 2 and 200),
  trade_name text check (length(trade_name) <= 200),
  kind public.lender_kind not null,
  license_ref text check (length(license_ref) between 1 and 100),       -- numéro d'agrément (Banque Centrale du Congo)
  rccm text check (length(rccm) <= 60),
  id_nat text check (length(id_nat) <= 60),
  nif text check (length(nif) <= 60),
  country char(2) not null default 'CD' check (country ~ '^[A-Z]{2}$'),
  status text not null default 'pending' check (status in ('pending', 'active', 'suspended', 'closed')),
  approval_round int not null default 1,         -- une nouvelle série de validations après chaque suspension
  proposed_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  activated_at timestamptz
);
create index lenders_proposed_by_idx on core.lenders (proposed_by);
create trigger lenders_touch before update on core.lenders for each row execute function core.touch_updated_at();
alter table core.lenders enable row level security;

-- ───────────────────────── Grilles d'octroi versionnées (contenu figé)
create table core.lender_grids (
  id uuid primary key default gen_random_uuid(),
  lender_id uuid not null references core.lenders (id) on delete restrict,
  version int not null check (version >= 1),
  rules jsonb not null check (jsonb_typeof(rules) = 'object'),   -- format à définir avec le prêteur ; interprété à l'étape 8
  source_document text check (length(source_document) <= 300),   -- référence du document signé par le prêteur
  status text not null default 'proposed' check (status in ('proposed', 'approved', 'rejected', 'retired')),
  proposed_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  approved_at timestamptz,
  retired_at timestamptz,
  unique (lender_id, version)
);
create unique index lender_grids_one_approved on core.lender_grids (lender_id) where status = 'approved';
create index lender_grids_proposed_by_idx on core.lender_grids (proposed_by);
alter table core.lender_grids enable row level security;

-- ───────────────────────── Enveloppes (montant maximal financé par environnement et devise), versionnées
create table core.lender_envelopes (
  id uuid primary key default gen_random_uuid(),
  lender_id uuid not null references core.lenders (id) on delete restrict,
  environment public.environment not null,
  currency public.currency not null,
  amount bigint not null check (amount > 0 and amount <= 100000000000000),   -- unités mineures
  status text not null default 'proposed' check (status in ('proposed', 'approved', 'rejected', 'retired')),
  proposed_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  approved_at timestamptz,
  retired_at timestamptz
);
create unique index lender_envelopes_one_approved on core.lender_envelopes (lender_id, environment, currency) where status = 'approved';
create index lender_envelopes_lender_idx on core.lender_envelopes (lender_id);
create index lender_envelopes_proposed_by_idx on core.lender_envelopes (proposed_by);
alter table core.lender_envelopes enable row level security;

-- Contenu figé : seuls le statut et ses dates peuvent changer ; aucune suppression.
create or replace function core.freeze_versioned() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'DELETE' then raise exception 'Suppression interdite sur %', tg_table_name; end if;
  if (to_jsonb(new) - array['status', 'approved_at', 'retired_at']) is distinct from (to_jsonb(old) - array['status', 'approved_at', 'retired_at']) then
    raise exception 'Contenu figé sur % : proposez une nouvelle version', tg_table_name;
  end if;
  return new;
end $$;
create trigger lender_grids_frozen before update or delete on core.lender_grids for each row execute function core.freeze_versioned();
create trigger lender_envelopes_frozen before update or delete on core.lender_envelopes for each row execute function core.freeze_versioned();

-- ───────────────────────── Validations (ajout seul)
create table core.lender_approvals (
  id uuid primary key default gen_random_uuid(),
  object_type text not null check (object_type in ('lender', 'grid', 'envelope')),
  object_id uuid not null,
  round int not null default 1,
  staff_id uuid not null references core.staff (user_id),
  decision text not null check (decision in ('approve', 'reject')),
  comment text check (length(comment) <= 1000),
  created_at timestamptz not null default now(),
  unique (object_type, object_id, round, staff_id)
);
create index lender_approvals_staff_idx on core.lender_approvals (staff_id);
create trigger lender_approvals_append_only before update or delete on core.lender_approvals for each row execute function core.forbid_change();
alter table core.lender_approvals enable row level security;

-- ───────────────────────── Le prêteur de chaque transaction
alter table public.transactions add column lender_id uuid references core.lenders (id) on delete restrict;
alter table public.transactions add constraint lender_matches_plan check ((plan_type = 'credit') = (lender_id is not null));
create index transactions_lender_idx on public.transactions (lender_id) where lender_id is not null;
-- Les lecteurs du portail et de l'espace client ne voient pas cette colonne tant que l'affichage n'est pas décidé.
revoke select on public.transactions from authenticated;
grant select (id, merchant_id, environment, checkout_id, order_id, customer_id, currency, amount, amount_paid, amount_refunded,
  plan_type, status, created_at, updated_at) on public.transactions to authenticated;

-- ───────────────────────── Propositions (admin de l'équipe)
create or replace function public.staff_create_lender(p_legal_name text, p_kind public.lender_kind, p_license_ref text default null,
  p_trade_name text default null, p_rccm text default null, p_id_nat text default null, p_nif text default null)
returns uuid language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff_admin(); lid uuid;
begin
  insert into core.lenders (legal_name, trade_name, kind, license_ref, rccm, id_nat, nif, proposed_by)
  values (btrim(p_legal_name), nullif(btrim(p_trade_name), ''), p_kind, nullif(btrim(p_license_ref), ''),
          nullif(btrim(p_rccm), ''), nullif(btrim(p_id_nat), ''), nullif(btrim(p_nif), ''), sid)
  returning id into lid;
  perform core.audit('staff', sid::text, 'lender.created', 'lender', lid::text, jsonb_build_object('legal_name', p_legal_name, 'kind', p_kind));
  return lid;
end $$;

-- Modification de la fiche : seulement avant activation (après, suspendre puis faire revalider).
create or replace function public.staff_update_lender(p_lender uuid, p_legal_name text, p_license_ref text,
  p_trade_name text default null, p_rccm text default null, p_id_nat text default null, p_nif text default null)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff_admin(); l core.lenders;
begin
  select * into l from core.lenders where id = p_lender for update;
  if l.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if l.status not in ('pending', 'suspended') then raise exception using errcode = 'P0001', message = 'lender_' || l.status; end if;
  if exists (select 1 from core.lender_approvals where object_type = 'lender' and object_id = l.id and round = l.approval_round) then
    raise exception using errcode = 'P0001', message = 'review_in_progress'; end if;
  update core.lenders set legal_name = btrim(p_legal_name), license_ref = nullif(btrim(p_license_ref), ''), trade_name = nullif(btrim(p_trade_name), ''),
    rccm = nullif(btrim(p_rccm), ''), id_nat = nullif(btrim(p_id_nat), ''), nif = nullif(btrim(p_nif), '') where id = l.id;
  perform core.audit('staff', sid::text, 'lender.updated', 'lender', l.id::text, jsonb_build_object('before', to_jsonb(l) - 'proposed_by'));
end $$;

create or replace function public.staff_propose_grid(p_lender uuid, p_rules jsonb, p_source_document text)
returns uuid language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff_admin(); l core.lenders; v int; gid uuid;
begin
  select * into l from core.lenders where id = p_lender for update;
  if l.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if l.status = 'closed' then raise exception using errcode = 'P0001', message = 'lender_closed'; end if;
  if p_rules is null or jsonb_typeof(p_rules) <> 'object' or p_rules = '{}'::jsonb
     or length(p_rules::text) > (core.setting('lender_grid_max_bytes'))::int then
    raise exception using errcode = '22023', message = 'invalid_field:rules'; end if;
  if coalesce(length(btrim(p_source_document)), 0) not between 1 and 300 then
    raise exception using errcode = '22023', message = 'invalid_field:source_document'; end if;   -- une grille vient toujours d'un document du prêteur
  if exists (select 1 from core.lender_grids where lender_id = l.id and status = 'proposed') then
    raise exception using errcode = 'P0001', message = 'proposal_pending'; end if;
  select coalesce(max(version), 0) + 1 into v from core.lender_grids where lender_id = l.id;
  insert into core.lender_grids (lender_id, version, rules, source_document, proposed_by) values (l.id, v, p_rules, btrim(p_source_document), sid)
  returning id into gid;
  perform core.audit('staff', sid::text, 'lender_grid.proposed', 'lender', l.id::text, jsonb_build_object('grid', gid, 'version', v));
  return gid;
end $$;

create or replace function public.staff_propose_envelope(p_lender uuid, p_env public.environment, p_currency public.currency, p_amount bigint)
returns uuid language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff_admin(); l core.lenders; eid uuid;
begin
  select * into l from core.lenders where id = p_lender for update;
  if l.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if l.status = 'closed' then raise exception using errcode = 'P0001', message = 'lender_closed'; end if;
  if p_amount is null or p_amount <= 0 or p_amount > 100000000000000 then raise exception using errcode = '22023', message = 'invalid_field:amount'; end if;
  if exists (select 1 from core.lender_envelopes where lender_id = l.id and environment = p_env and currency = p_currency and status = 'proposed') then
    raise exception using errcode = 'P0001', message = 'proposal_pending'; end if;
  insert into core.lender_envelopes (lender_id, environment, currency, amount, proposed_by) values (l.id, p_env, p_currency, p_amount, sid)
  returning id into eid;
  perform core.audit('staff', sid::text, 'lender_envelope.proposed', 'lender', l.id::text,
    jsonb_build_object('envelope', eid, 'environment', p_env, 'currency', p_currency, 'amount', p_amount), p_env);
  return eid;
end $$;

-- Suspension : immédiate, par un seul admin (arrêter est toujours sûr). La réactivation exige une nouvelle double validation.
create or replace function public.staff_suspend_lender(p_lender uuid, p_reason text, p_close boolean default false)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff_admin(); l core.lenders;
begin
  if coalesce(length(btrim(p_reason)), 0) not between 3 and 1000 then raise exception using errcode = '22023', message = 'invalid_field:reason'; end if;
  select * into l from core.lenders where id = p_lender for update;
  if l.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if l.status = 'closed' then raise exception using errcode = 'P0001', message = 'lender_closed'; end if;
  update core.lenders set status = case when p_close then 'closed' else 'suspended' end, approval_round = approval_round + 1 where id = l.id;
  perform core.audit('staff', sid::text, case when p_close then 'lender.closed' else 'lender.suspended' end, 'lender', l.id::text,
    jsonb_build_object('reason', p_reason, 'previous_status', l.status));
end $$;

-- ───────────────────────── Décision (n'importe quel membre actif de l'équipe, sauf l'auteur de la proposition)
create or replace function public.staff_decide_lender(p_object_type text, p_object_id uuid, p_decision text, p_comment text default null)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff(); needed int := (core.setting('approvals_required'))::int;
        l core.lenders; g core.lender_grids; e core.lender_envelopes; author uuid; cur text; rnd int := 1; n int;
begin
  if p_decision not in ('approve', 'reject') then raise exception using errcode = 'P0001', message = 'invalid_decision'; end if;
  if p_object_type = 'lender' then
    select * into l from core.lenders where id = p_object_id for update;
    if l.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
    if l.status not in ('pending', 'suspended') then raise exception using errcode = 'P0001', message = 'already_decided'; end if;
    author := l.proposed_by; rnd := l.approval_round;
  elsif p_object_type = 'grid' then
    select * into g from core.lender_grids where id = p_object_id for update;
    if g.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
    if g.status <> 'proposed' then raise exception using errcode = 'P0001', message = 'already_decided'; end if;
    author := g.proposed_by;
  elsif p_object_type = 'envelope' then
    select * into e from core.lender_envelopes where id = p_object_id for update;
    if e.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
    if e.status <> 'proposed' then raise exception using errcode = 'P0001', message = 'already_decided'; end if;
    author := e.proposed_by;
  else raise exception using errcode = 'P0001', message = 'invalid_object'; end if;
  if sid = author then raise exception using errcode = '42501', message = 'author_cannot_approve'; end if;

  insert into core.lender_approvals (object_type, object_id, round, staff_id, decision, comment)
  values (p_object_type, p_object_id, rnd, sid, p_decision, p_comment);
  perform core.audit('staff', sid::text, 'lender_' || p_object_type || '.' || p_decision, p_object_type, p_object_id::text, jsonb_build_object('comment', p_comment));

  if p_decision = 'reject' then
    if p_object_type = 'grid' then update core.lender_grids set status = 'rejected' where id = g.id;
    elsif p_object_type = 'envelope' then update core.lender_envelopes set status = 'rejected' where id = e.id;
    else update core.lenders set approval_round = approval_round + 1 where id = l.id;   -- fiche à corriger puis nouvelle série
    end if;
    return 'rejected';
  end if;

  select count(*) into n from core.lender_approvals
  where object_type = p_object_type and object_id = p_object_id and round = rnd and decision = 'approve';
  if n < needed then return 'awaiting_second_approval'; end if;

  if p_object_type = 'lender' then
    if l.license_ref is null then raise exception using errcode = 'P0001', message = 'missing_license_ref'; end if;
    update core.lenders set status = 'active', activated_at = coalesce(activated_at, now()) where id = l.id;
  elsif p_object_type = 'grid' then
    update core.lender_grids set status = 'retired', retired_at = now() where lender_id = g.lender_id and status = 'approved';
    update core.lender_grids set status = 'approved', approved_at = now() where id = g.id;
  else
    update core.lender_envelopes set status = 'retired', retired_at = now()
    where lender_id = e.lender_id and environment = e.environment and currency = e.currency and status = 'approved';
    update core.lender_envelopes set status = 'approved', approved_at = now() where id = e.id;
  end if;
  perform core.audit('system', null, 'lender_' || p_object_type || '.activated', p_object_type, p_object_id::text);
  return 'activated';
end $$;

-- ───────────────────────── Lecture par l'équipe
create or replace function public.staff_list_lenders()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform core.require_staff();
  return coalesce((select jsonb_agg(jsonb_build_object(
    'id', l.id, 'legal_name', l.legal_name, 'trade_name', l.trade_name, 'kind', l.kind, 'license_ref', l.license_ref,
    'rccm', l.rccm, 'id_nat', l.id_nat, 'nif', l.nif, 'status', l.status, 'created_at', l.created_at, 'activated_at', l.activated_at,
    'approvals', (select count(*) from core.lender_approvals a where a.object_type = 'lender' and a.object_id = l.id and a.round = l.approval_round and a.decision = 'approve'),
    'grids', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'version', g.version, 'status', g.status, 'rules', g.rules,
                'source_document', g.source_document, 'created_at', g.created_at, 'approved_at', g.approved_at, 'retired_at', g.retired_at) order by g.version desc), '[]'::jsonb)
              from core.lender_grids g where g.lender_id = l.id),
    'envelopes', (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'environment', e.environment, 'currency', e.currency, 'amount', e.amount,
                'status', e.status, 'created_at', e.created_at, 'approved_at', e.approved_at) order by e.created_at desc), '[]'::jsonb)
              from core.lender_envelopes e where e.lender_id = l.id)) order by l.created_at)
    from core.lenders l), '[]'::jsonb);
end $$;

-- Pour l'étape 8 (moteur de décision, côté serveur) : grille et enveloppe en vigueur d'un prêteur actif. Rien sinon.
create or replace function core.lender_terms(p_lender uuid, p_env public.environment, p_currency public.currency)
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('lender_id', l.id, 'grid_id', g.id, 'grid_version', g.version, 'rules', g.rules,
                            'envelope_id', e.id, 'envelope_amount', e.amount)
  from core.lenders l
  join core.lender_grids g on g.lender_id = l.id and g.status = 'approved'
  join core.lender_envelopes e on e.lender_id = l.id and e.status = 'approved' and e.environment = p_env and e.currency = p_currency
  where l.id = p_lender and l.status = 'active'
$$;

-- ───────────────────────── Droits
revoke all on function core.require_staff_admin(), core.freeze_versioned(),
  core.lender_terms(uuid, public.environment, public.currency) from public, anon, authenticated;
revoke all on function public.staff_create_lender(text, public.lender_kind, text, text, text, text, text),
  public.staff_update_lender(uuid, text, text, text, text, text, text), public.staff_propose_grid(uuid, jsonb, text),
  public.staff_propose_envelope(uuid, public.environment, public.currency, bigint), public.staff_suspend_lender(uuid, text, boolean),
  public.staff_decide_lender(text, uuid, text, text), public.staff_list_lenders() from public, anon;
grant execute on function public.staff_create_lender(text, public.lender_kind, text, text, text, text, text),
  public.staff_update_lender(uuid, text, text, text, text, text, text), public.staff_propose_grid(uuid, jsonb, text),
  public.staff_propose_envelope(uuid, public.environment, public.currency, bigint), public.staff_suspend_lender(uuid, text, boolean),
  public.staff_decide_lender(text, uuid, text, text), public.staff_list_lenders() to authenticated;
grant select on core.lenders, core.lender_grids, core.lender_envelopes, core.lender_approvals to service_role;
grant execute on function core.lender_terms(uuid, public.environment, public.currency) to service_role;

-- Étape 1 du plan (docs/plan-systeme.md) : fondations.
-- Règles : RLS partout, schéma privé `core` jamais exposé, ajout seul pour l'audit et le grand livre,
-- montants en entiers (unités mineures), aucune écriture d'argent depuis un client.

-- ───────────────────────── Schéma privé
create schema if not exists core;
revoke all on schema core from public, anon, authenticated;
grant usage on schema core to service_role;

-- ───────────────────────── Types communs
create type public.currency as enum ('USD', 'CDF');
create type public.environment as enum ('sandbox', 'live');
create type public.merchant_status as enum ('pending', 'active', 'suspended', 'closed');
create type public.member_role as enum ('owner', 'admin', 'accountant', 'seller', 'developer');

-- Horodatage de mise à jour.
create or replace function core.touch_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin new.updated_at := now(); return new; end $$;

-- Interdit toute modification ou suppression (tables en ajout seul).
create or replace function core.forbid_change() returns trigger
language plpgsql set search_path = '' as $$
begin raise exception 'Table en ajout seul : % interdit sur %', tg_op, tg_table_name; end $$;

-- ───────────────────────── Journal d'audit (ajout seul)
create table core.audit_log (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  environment public.environment,
  actor_type text not null check (actor_type in ('user', 'api_key', 'staff', 'system', 'provider', 'lender')),
  actor_id text,
  action text not null check (length(action) between 1 and 100),
  object_type text,
  object_id text,
  ip inet,
  details jsonb not null default '{}'::jsonb
);
alter table core.audit_log enable row level security;
create trigger audit_log_append_only before update or delete on core.audit_log
  for each row execute function core.forbid_change();
create index audit_log_object_idx on core.audit_log (object_type, object_id);
create index audit_log_at_idx on core.audit_log (at);

-- ───────────────────────── Marchands
create table public.merchants (
  id uuid primary key default gen_random_uuid(),
  legal_name text not null check (length(legal_name) between 2 and 200),
  trade_name text check (length(trade_name) <= 200),
  rccm text check (length(rccm) <= 60),
  id_nat text check (length(id_nat) <= 60),
  nif text check (length(nif) <= 60),
  country char(2) not null default 'CD' check (country ~ '^[A-Z]{2}$'),
  city text check (length(city) <= 100),
  status public.merchant_status not null default 'pending',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger merchants_touch before update on public.merchants
  for each row execute function core.touch_updated_at();

create table public.merchant_members (
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role public.member_role not null,
  created_at timestamptz not null default now(),
  primary key (merchant_id, user_id)
);
create index merchant_members_user_idx on public.merchant_members (user_id);

-- Appartenance : utilisée par les règles RLS (security definer pour éviter la récursion RLS).
create or replace function core.is_member(p_merchant uuid, p_roles public.member_role[] default null)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.merchant_members m
    where m.merchant_id = p_merchant
      and m.user_id = (select auth.uid())
      and (p_roles is null or m.role = any (p_roles))
  )
$$;
revoke all on function core.is_member(uuid, public.member_role[]) from public;
grant usage on schema core to authenticated;
grant execute on function core.is_member(uuid, public.member_role[]) to authenticated;

alter table public.merchants enable row level security;
alter table public.merchant_members enable row level security;

-- Lecture seule pour les membres ; aucune écriture depuis un client (tout passe par des fonctions serveur).
create policy "membres lisent leur marchand" on public.merchants
  for select to authenticated using ((select core.is_member(id)));
create policy "membres lisent les membres de leur marchand" on public.merchant_members
  for select to authenticated using ((select core.is_member(merchant_id)));

revoke insert, update, delete on public.merchants, public.merchant_members from anon, authenticated;
revoke all on public.merchants, public.merchant_members from anon;

-- ───────────────────────── Clés API (hachées)
create table core.api_keys (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  environment public.environment not null,
  public_key text not null unique check (public_key ~ '^pk_(sandbox|live)_[A-Za-z0-9]{24,}$'),
  secret_hash bytea not null,          -- SHA-256 de la clé privée ; la clé privée n'est jamais stockée
  secret_last4 char(4) not null,
  created_by uuid references auth.users (id),
  created_at timestamptz not null default now(),
  last_used_at timestamptz,
  revoked_at timestamptz,
  constraint api_keys_env_prefix check (public_key like 'pk_' || environment::text || '_%')
);
alter table core.api_keys enable row level security;
create index api_keys_merchant_idx on core.api_keys (merchant_id);

-- ───────────────────────── Idempotence
create table core.idempotency_keys (
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  environment public.environment not null,
  key text not null check (length(key) between 8 and 255),
  request_hash bytea not null,          -- empreinte de la requête : même clé + autre requête = refus
  locked_until timestamptz,             -- requête en cours (409 si rejouée pendant ce temps)
  response_status int,
  response_body jsonb,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '24 hours',
  primary key (merchant_id, environment, key)
);
alter table core.idempotency_keys enable row level security;
create index idempotency_expires_idx on core.idempotency_keys (expires_at);

-- ───────────────────────── Grand livre en double écriture (ajout seul)
create table core.ledger_accounts (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (length(code) between 3 and 120),   -- ex. merchant:<id>:payable:USD
  kind text not null check (kind in ('asset', 'liability', 'revenue', 'expense')),
  owner_type text not null check (owner_type in ('platform', 'merchant', 'customer', 'lender', 'provider')),
  owner_id uuid,
  currency public.currency not null,
  environment public.environment not null,
  created_at timestamptz not null default now()
);
alter table core.ledger_accounts enable row level security;

create table core.ledger_transactions (
  id uuid primary key default gen_random_uuid(),
  environment public.environment not null,
  kind text not null check (length(kind) between 2 and 60),        -- ex. capture, refund, payout
  reference_type text,
  reference_id text,
  description text check (length(description) <= 300),
  created_at timestamptz not null default now()
);
alter table core.ledger_transactions enable row level security;
create index ledger_tx_ref_idx on core.ledger_transactions (reference_type, reference_id);

create table core.ledger_entries (
  id bigint generated always as identity primary key,
  transaction_id uuid not null references core.ledger_transactions (id),
  account_id uuid not null references core.ledger_accounts (id),
  direction char(1) not null check (direction in ('D', 'C')),
  amount bigint not null check (amount > 0),                   -- unités mineures (centimes)
  currency public.currency not null,
  created_at timestamptz not null default now()
);
alter table core.ledger_entries enable row level security;
create index ledger_entries_tx_idx on core.ledger_entries (transaction_id);
create index ledger_entries_account_idx on core.ledger_entries (account_id);

create trigger ledger_entries_append_only before update or delete on core.ledger_entries
  for each row execute function core.forbid_change();
create trigger ledger_transactions_append_only before update or delete on core.ledger_transactions
  for each row execute function core.forbid_change();

-- Chaque écriture doit avoir la devise de son compte.
create or replace function core.check_entry_currency() returns trigger
language plpgsql set search_path = '' as $$
declare acc_currency public.currency;
begin
  select currency into acc_currency from core.ledger_accounts where id = new.account_id;
  if acc_currency is distinct from new.currency then
    raise exception 'Devise de l''écriture (%) différente de celle du compte (%)', new.currency, acc_currency;
  end if;
  return new;
end $$;
create trigger ledger_entries_currency before insert on core.ledger_entries
  for each row execute function core.check_entry_currency();

-- Une opération doit être équilibrée (débits = crédits, par devise) à la fin de la transaction SQL.
create or replace function core.check_ledger_balanced() returns trigger
language plpgsql set search_path = '' as $$
begin
  if exists (
    select 1 from core.ledger_entries
    where transaction_id = new.transaction_id
    group by currency
    having sum(case when direction = 'D' then amount else -amount end) <> 0
  ) then
    raise exception 'Opération % déséquilibrée : les débits doivent égaler les crédits', new.transaction_id;
  end if;
  return null;
end $$;
create constraint trigger ledger_entries_balanced after insert on core.ledger_entries
  deferrable initially deferred for each row execute function core.check_ledger_balanced();

-- Seul le serveur (service_role) écrit dans le schéma privé.
grant select, insert on all tables in schema core to service_role;
grant update on core.api_keys, core.idempotency_keys to service_role;
grant delete on core.idempotency_keys to service_role;

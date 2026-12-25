-- Étape 3 (docs/plan-systeme.md) : clients, pièces d'identité, consentements, appareils.
-- Pièces acceptées décidées le 30/11/2026 : passeport et permis de conduire.
-- Toujours bloquant : fournisseur SMS (connexion par téléphone). Textes de consentement : à rédiger par le juriste.

insert into core.settings (key, value, note) values
  ('accepted_identity_documents', '["passport", "driving_license"]', 'Décidé par le porteur du projet le 30/11/2026'),
  ('min_customer_age', 'null', 'À définir (cadre légal et prêteurs) ; tant que null, aucun âge minimal n''est appliqué'),
  ('identity_uploads_per_customer_per_day', '10', 'Valeur proposée'),
  ('max_identity_files_per_customer', '12', 'Valeur proposée');

create type public.identity_kind as enum ('passport', 'driving_license');
create type public.customer_status as enum ('pending', 'verified', 'blocked');

-- Poivre secret pour hacher les numéros de pièce (détection des doublons sans stocker le numéro en clair).
select vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'identity_number_pepper', 'Poivre des numéros de pièces d''identité');

create or replace function core.identity_number_hash(p_kind public.identity_kind, p_country text, p_number text)
returns bytea language sql stable security definer set search_path = '' as $$
  select extensions.hmac(
    p_kind::text || ':' || upper(p_country) || ':' || upper(regexp_replace(p_number, '[^A-Za-z0-9]', '', 'g')),
    (select decrypted_secret from vault.decrypted_secrets where name = 'identity_number_pepper'),
    'sha256')
$$;
revoke all on function core.identity_number_hash(public.identity_kind, text, text) from public, anon, authenticated;

-- ───────────────────────── Client (son identifiant = son compte Auth, connexion par téléphone)
create table public.customers (
  id uuid primary key references auth.users (id) on delete cascade,
  phone text not null unique check (phone ~ '^\+243[0-9]{9}$'),
  first_name text check (length(first_name) between 1 and 100),
  last_name text check (length(last_name) between 1 and 100),
  birth_date date check (birth_date > date '1900-01-01' and birth_date < current_date),
  status public.customer_status not null default 'pending',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger customers_touch before update on public.customers for each row execute function core.touch_updated_at();
alter table public.customers enable row level security;
create policy "un client lit sa fiche" on public.customers for select to authenticated using (id = (select auth.uid()));
grant select on public.customers to authenticated;

-- Le client crée ou complète sa fiche ; son téléphone doit être confirmé par Auth (code SMS).
create or replace function public.upsert_customer_profile(p_first_name text, p_last_name text, p_birth_date date)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); u auth.users; min_age jsonb := core.setting('min_customer_age');
begin
  if uid is null then raise exception using errcode = '42501', message = 'not_authenticated'; end if;
  select * into u from auth.users where id = uid;
  if u.phone is null or u.phone_confirmed_at is null then raise exception using errcode = '42501', message = 'phone_not_verified'; end if;
  if jsonb_typeof(min_age) = 'number' and p_birth_date > (current_date - make_interval(years => min_age::int)) then
    raise exception using errcode = 'P0001', message = 'age_not_allowed';
  end if;
  if exists (select 1 from public.customers where id = uid and status <> 'pending') then
    raise exception using errcode = 'P0001', message = 'profile_locked';   -- après vérification, seule l'équipe corrige
  end if;
  insert into public.customers (id, phone, first_name, last_name, birth_date)
  values (uid, '+' || ltrim(u.phone, '+'), btrim(p_first_name), btrim(p_last_name), p_birth_date)
  on conflict (id) do update set first_name = excluded.first_name, last_name = excluded.last_name, birth_date = excluded.birth_date;
  perform core.audit('user', uid::text, 'customer.profile_saved', 'customer', uid::text);
end $$;

-- ───────────────────────── Pièces d'identité (fichiers dans un stockage privé, dossier = identifiant du client)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('identity-documents', 'identity-documents', false, 10485760, array['application/pdf', 'image/jpeg', 'image/png']);

create or replace function core.can_upload_identity(p_name text) returns boolean
language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := (select auth.uid());
begin
  if uid is null or split_part(p_name, '/', 1) <> uid::text then return false; end if;
  if p_name !~ '^[0-9a-f-]{36}/[A-Za-z0-9._-]{1,100}$' or p_name like '%..%' then return false; end if;
  if not core.hit_rate_limit('identity_upload:' || uid, (core.setting('identity_uploads_per_customer_per_day'))::int, interval '1 day') then return false; end if;
  return (select count(*) from storage.objects where bucket_id = 'identity-documents' and name like uid::text || '/%')
         < (core.setting('max_identity_files_per_customer'))::int;
end $$;
grant execute on function core.can_upload_identity(text) to authenticated;

create policy "identité : le client dépose dans son dossier" on storage.objects for insert to authenticated
  with check (bucket_id = 'identity-documents' and (select core.can_upload_identity(name)));
create policy "identité : le client relit ses fichiers" on storage.objects for select to authenticated
  using (bucket_id = 'identity-documents' and split_part(name, '/', 1) = (select auth.uid())::text);

create table public.identity_documents (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.customers (id) on delete cascade,
  kind public.identity_kind not null,
  issuing_country char(2) not null check (issuing_country ~ '^[A-Z]{2}$'),
  number_hash bytea not null,                 -- numéro haché avec poivre (jamais en clair)
  number_last4 text not null check (length(number_last4) between 1 and 4),
  expires_on date not null,
  front_path text not null,
  back_path text,
  status public.review_status not null default 'pending',
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);
-- Une même pièce ne peut pas servir à deux clients (signal de fraude).
create unique index identity_documents_unique_number on public.identity_documents (number_hash) where status <> 'rejected';
create index identity_documents_customer_idx on public.identity_documents (customer_id);
alter table public.identity_documents enable row level security;
create policy "un client lit ses pièces" on public.identity_documents for select to authenticated using (customer_id = (select auth.uid()));
grant select (id, customer_id, kind, issuing_country, number_last4, expires_on, status, created_at, reviewed_at)
  on public.identity_documents to authenticated;

create or replace function public.submit_identity_document(p_kind public.identity_kind, p_country text, p_number text,
  p_expires_on date, p_front_path text, p_back_path text default null)
returns uuid language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); did uuid; h bytea; clean text := upper(regexp_replace(coalesce(p_number, ''), '[^A-Za-z0-9]', '', 'g'));
begin
  if uid is null or not exists (select 1 from public.customers where id = uid) then
    raise exception using errcode = '42501', message = 'profile_required';
  end if;
  if not (core.setting('accepted_identity_documents') ? p_kind::text) then
    raise exception using errcode = 'P0001', message = 'document_kind_not_accepted';
  end if;
  if length(clean) not between 5 and 30 then raise exception using errcode = 'P0001', message = 'invalid_document_number'; end if;
  if p_expires_on <= current_date then raise exception using errcode = 'P0001', message = 'document_expired'; end if;
  if split_part(p_front_path, '/', 1) <> uid::text
     or not exists (select 1 from storage.objects where bucket_id = 'identity-documents' and name = p_front_path)
     or (p_back_path is not null and (split_part(p_back_path, '/', 1) <> uid::text
         or not exists (select 1 from storage.objects where bucket_id = 'identity-documents' and name = p_back_path))) then
    raise exception using errcode = 'P0001', message = 'file_not_found';
  end if;
  h := core.identity_number_hash(p_kind, p_country, clean);
  if exists (select 1 from public.identity_documents where number_hash = h and status <> 'rejected' and customer_id <> uid) then
    perform core.audit('user', uid::text, 'identity.duplicate_number', 'customer', uid::text, jsonb_build_object('kind', p_kind));
    raise exception using errcode = 'P0001', message = 'document_already_used';
  end if;
  insert into public.identity_documents (customer_id, kind, issuing_country, number_hash, number_last4, expires_on, front_path, back_path)
  values (uid, p_kind, upper(p_country), h, right(clean, 4), p_expires_on, p_front_path, p_back_path)
  returning id into did;
  perform core.audit('user', uid::text, 'identity.submitted', 'customer', uid::text, jsonb_build_object('document', did, 'kind', p_kind));
  return did;
end $$;

-- ───────────────────────── Consentements (ajout seul ; textes versionnés, rédigés par le juriste)
create table core.consent_texts (
  kind text not null check (kind in ('terms', 'privacy', 'credit_bureau')),
  version text not null,
  body text not null,
  published_at timestamptz not null default now(),
  primary key (kind, version)
);
alter table core.consent_texts enable row level security;

create table core.consents (
  id bigint generated always as identity primary key,
  customer_id uuid not null references public.customers (id) on delete restrict,
  kind text not null,
  version text not null,
  accepted_at timestamptz not null default now(),
  ip inet,
  user_agent text check (length(user_agent) <= 400),
  foreign key (kind, version) references core.consent_texts (kind, version)
);
alter table core.consents enable row level security;
create index consents_customer_idx on core.consents (customer_id, kind);
create index consents_text_idx on core.consents (kind, version);
create trigger consents_append_only before update or delete on core.consents for each row execute function core.forbid_change();

create or replace function public.give_consent(p_kind text, p_version text, p_user_agent text default null)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); ip text;
begin
  if uid is null or not exists (select 1 from public.customers where id = uid) then
    raise exception using errcode = '42501', message = 'profile_required';
  end if;
  if not exists (select 1 from core.consent_texts where kind = p_kind and version = p_version) then
    raise exception using errcode = 'P0001', message = 'unknown_consent_text';
  end if;
  ip := split_part(coalesce((current_setting('request.headers', true))::json ->> 'x-forwarded-for', ''), ',', 1);
  insert into core.consents (customer_id, kind, version, ip, user_agent)
  values (uid, p_kind, p_version, case when ip ~ '^[0-9a-fA-F:.]+$' then ip::inet end, left(p_user_agent, 400));
end $$;

-- ───────────────────────── Appareils connus (détection d'un nouvel appareil)
create table core.customer_devices (
  customer_id uuid not null references public.customers (id) on delete cascade,
  device_hash bytea not null,
  first_seen timestamptz not null default now(),
  last_seen timestamptz not null default now(),
  trusted boolean not null default false,
  primary key (customer_id, device_hash)
);
alter table core.customer_devices enable row level security;

-- Renvoie 'known' ou 'new_device'. Le premier appareil d'un client est approuvé d'office ;
-- pour un nouvel appareil, la vérification supplémentaire à exiger est À DÉFINIR (cahier-securite §3).
create or replace function public.register_device(p_device_id text)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); h bytea; is_first boolean;
begin
  if uid is null or not exists (select 1 from public.customers where id = uid) then
    raise exception using errcode = '42501', message = 'profile_required';
  end if;
  if length(coalesce(p_device_id, '')) not between 16 and 200 then raise exception using errcode = 'P0001', message = 'invalid_device'; end if;
  h := extensions.digest(uid::text || ':' || p_device_id, 'sha256');
  if exists (select 1 from core.customer_devices where customer_id = uid and device_hash = h) then
    update core.customer_devices set last_seen = now() where customer_id = uid and device_hash = h;
    return 'known';
  end if;
  is_first := not exists (select 1 from core.customer_devices where customer_id = uid);
  insert into core.customer_devices (customer_id, device_hash, trusted) values (uid, h, is_first);
  perform core.audit('user', uid::text, case when is_first then 'device.first' else 'device.new' end, 'customer', uid::text);
  return case when is_first then 'known' else 'new_device' end;
end $$;

-- ───────────────────────── Validation des pièces par l'équipe (double validation, même mécanisme que l'étape 2)
alter table core.approvals drop constraint approvals_object_type_check;
alter table core.approvals add constraint approvals_object_type_check
  check (object_type in ('merchant', 'payout_account', 'document', 'identity_document'));

create or replace function public.staff_decide_identity(p_document uuid, p_decision text, p_comment text default null)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff(); cid uuid; cur public.review_status; n int;
begin
  if p_decision not in ('approve', 'reject') then raise exception using errcode = 'P0001', message = 'invalid_decision'; end if;
  select customer_id, status into cid, cur from public.identity_documents where id = p_document for update;
  if cid is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if cur <> 'pending' then raise exception using errcode = 'P0001', message = 'already_decided'; end if;
  if cid = sid then raise exception using errcode = '42501', message = 'conflict_of_interest'; end if;
  insert into core.approvals (object_type, object_id, staff_id, decision, comment) values ('identity_document', p_document, sid, p_decision, p_comment);
  perform core.audit('staff', sid::text, 'identity_document.' || p_decision, 'identity_document', p_document::text);
  if p_decision = 'reject' then
    update public.identity_documents set status = 'rejected', reviewed_at = now() where id = p_document;
    return 'rejected';
  end if;
  select count(*) into n from core.approvals where object_type = 'identity_document' and object_id = p_document and decision = 'approve';
  if n < (core.setting('approvals_required'))::int then return 'awaiting_second_approval'; end if;
  update public.identity_documents set status = 'accepted', reviewed_at = now() where id = p_document;
  update public.customers set status = 'verified' where id = cid and status = 'pending';
  return 'activated';
end $$;

revoke all on function public.upsert_customer_profile(text, text, date),
  public.submit_identity_document(public.identity_kind, text, text, date, text, text),
  public.give_consent(text, text, text), public.register_device(text),
  public.staff_decide_identity(uuid, text, text) from public, anon;
grant execute on function public.upsert_customer_profile(text, text, date),
  public.submit_identity_document(public.identity_kind, text, text, date, text, text),
  public.give_consent(text, text, text), public.register_device(text),
  public.staff_decide_identity(uuid, text, text) to authenticated;
grant select, insert on core.consent_texts, core.consents, core.customer_devices to service_role;
grant update on core.customer_devices to service_role;

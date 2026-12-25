-- Étape 2, partie 2 : dossier marchand (pièces), compte de versement, double validation par l'équipe.

create type public.document_kind as enum ('rccm', 'id_nat', 'nif', 'representative_id', 'other');
create type public.review_status as enum ('pending', 'accepted', 'rejected');
create type public.payout_method as enum ('mobile_money', 'bank');
create type public.mobile_operator as enum ('mpesa', 'orange_money', 'airtel_money', 'afrimoney');
create type public.payout_status as enum ('pending', 'active', 'rejected', 'replaced');

-- ───────────────────────── Stockage privé des pièces
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('merchant-documents', 'merchant-documents', false, 10485760, array['application/pdf', 'image/jpeg', 'image/png']);

-- Appartenance à partir d'un chemin « <id marchand>/fichier » ; renvoie false si le dossier n'est pas un identifiant.
create or replace function core.member_of_path(p_name text, p_roles public.member_role[])
returns boolean language plpgsql stable security definer set search_path = '' as $$
declare mid uuid;
begin
  begin mid := split_part(p_name, '/', 1)::uuid; exception when others then return false; end;
  return core.is_member(mid, p_roles);
end $$;
grant execute on function core.member_of_path(text, public.member_role[]) to authenticated;

-- Dossier = identifiant du marchand ; seuls propriétaire et administrateurs déposent et lisent. Ni modification ni suppression.
create policy "pièces : dépôt par propriétaire/admin" on storage.objects for insert to authenticated
  with check (bucket_id = 'merchant-documents'
    and (select core.member_of_path(name, array['owner', 'admin']::public.member_role[])));
create policy "pièces : lecture par propriétaire/admin" on storage.objects for select to authenticated
  using (bucket_id = 'merchant-documents'
    and (select core.member_of_path(name, array['owner', 'admin']::public.member_role[])));

create table public.merchant_documents (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  kind public.document_kind not null,
  storage_path text not null unique,
  status public.review_status not null default 'pending',
  uploaded_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);
create index merchant_documents_merchant_idx on public.merchant_documents (merchant_id);
create index merchant_documents_uploaded_by_idx on public.merchant_documents (uploaded_by);
alter table public.merchant_documents enable row level security;
create policy "propriétaires et administrateurs lisent les pièces" on public.merchant_documents
  for select to authenticated using ((select core.is_member(merchant_id, array['owner', 'admin']::public.member_role[])));
grant select on public.merchant_documents to authenticated;

-- Enregistre une pièce déjà déposée dans le stockage (le fichier doit exister dans le dossier du marchand).
create or replace function public.register_document(p_merchant uuid, p_kind public.document_kind, p_path text)
returns uuid language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := core.require_role(p_merchant, array['owner', 'admin']::public.member_role[]); did uuid;
begin
  if split_part(p_path, '/', 1) <> p_merchant::text
     or not exists (select 1 from storage.objects where bucket_id = 'merchant-documents' and name = p_path) then
    raise exception using errcode = 'P0001', message = 'document_not_found';
  end if;
  insert into public.merchant_documents (merchant_id, kind, storage_path, uploaded_by)
  values (p_merchant, p_kind, p_path, uid) returning id into did;
  perform core.audit('user', uid::text, 'document.registered', 'merchant', p_merchant::text, jsonb_build_object('kind', p_kind, 'document', did));
  return did;
end $$;

-- ───────────────────────── Compte de versement
create table public.payout_accounts (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  method public.payout_method not null,
  currency public.currency not null,
  operator public.mobile_operator,
  phone_number text check (phone_number ~ '^\+243[0-9]{9}$'),
  bank_name text check (length(bank_name) <= 120),
  account_number text check (length(account_number) <= 60),
  account_holder text not null check (length(account_holder) between 2 and 200),
  status public.payout_status not null default 'pending',
  created_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  activated_at timestamptz,
  constraint payout_details check (
    (method = 'mobile_money' and operator is not null and phone_number is not null and bank_name is null and account_number is null)
    or (method = 'bank' and operator is null and phone_number is null and bank_name is not null and account_number is not null))
);
create unique index payout_accounts_one_active on public.payout_accounts (merchant_id, currency) where status = 'active';
create index payout_accounts_created_by_idx on public.payout_accounts (created_by);
alter table public.payout_accounts enable row level security;
create policy "propriétaire, admin et comptable lisent les comptes de versement" on public.payout_accounts
  for select to authenticated using ((select core.is_member(merchant_id, array['owner', 'admin', 'accountant']::public.member_role[])));
grant select on public.payout_accounts to authenticated;

-- Seul le propriétaire propose un compte ; il ne devient actif qu'après double validation par l'équipe.
create or replace function public.add_payout_account(p_merchant uuid, p_method public.payout_method, p_currency public.currency,
  p_account_holder text, p_operator public.mobile_operator default null, p_phone text default null,
  p_bank_name text default null, p_account_number text default null)
returns uuid language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := core.require_role(p_merchant, array['owner']::public.member_role[]); pid uuid;
begin
  if not core.hit_rate_limit('payout_account:' || p_merchant, 5, interval '1 day') then
    raise exception using errcode = 'P0001', message = 'rate_limited';
  end if;
  insert into public.payout_accounts (merchant_id, method, currency, operator, phone_number, bank_name, account_number, account_holder, created_by)
  values (p_merchant, p_method, p_currency, p_operator, nullif(btrim(p_phone), ''), nullif(btrim(p_bank_name), ''),
          nullif(btrim(p_account_number), ''), btrim(p_account_holder), uid)
  returning id into pid;
  perform core.audit('user', uid::text, 'payout_account.proposed', 'merchant', p_merchant::text, jsonb_build_object('payout_account', pid, 'method', p_method));
  return pid;
end $$;

-- ───────────────────────── Double validation par l'équipe
create table core.approvals (
  id uuid primary key default gen_random_uuid(),
  object_type text not null check (object_type in ('merchant', 'payout_account', 'document')),
  object_id uuid not null,
  staff_id uuid not null references core.staff (user_id),
  decision text not null check (decision in ('approve', 'reject')),
  comment text check (length(comment) <= 1000),
  created_at timestamptz not null default now(),
  unique (object_type, object_id, staff_id)
);
alter table core.approvals enable row level security;
create index approvals_staff_idx on core.approvals (staff_id);
create trigger approvals_append_only before update or delete on core.approvals
  for each row execute function core.forbid_change();

-- Un membre de l'équipe décide ; l'objet change d'état quand le nombre de validations requis est atteint.
-- Un rejet suffit à refuser. Un membre de l'équipe qui est aussi membre du marchand ne peut pas décider.
create or replace function public.staff_decide(p_object_type text, p_object_id uuid, p_decision text, p_comment text default null)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff(); mid uuid; approvals int; needed int := (core.setting('approvals_required'))::int;
        cur text; missing text;
begin
  if p_decision not in ('approve', 'reject') then raise exception using errcode = 'P0001', message = 'invalid_decision'; end if;
  if p_object_type = 'merchant' then
    select id, status::text into mid, cur from public.merchants where id = p_object_id for update;
  elsif p_object_type = 'payout_account' then
    select merchant_id, status::text into mid, cur from public.payout_accounts where id = p_object_id for update;
  elsif p_object_type = 'document' then
    select merchant_id, status::text into mid, cur from public.merchant_documents where id = p_object_id for update;
  else raise exception using errcode = 'P0001', message = 'invalid_object'; end if;
  if mid is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if cur <> 'pending' then raise exception using errcode = 'P0001', message = 'already_decided'; end if;
  if exists (select 1 from public.merchant_members where merchant_id = mid and user_id = sid) then
    raise exception using errcode = '42501', message = 'conflict_of_interest';
  end if;

  insert into core.approvals (object_type, object_id, staff_id, decision, comment) values (p_object_type, p_object_id, sid, p_decision, p_comment);
  perform core.audit('staff', sid::text, p_object_type || '.' || p_decision, p_object_type, p_object_id::text, jsonb_build_object('comment', p_comment));

  if p_decision = 'reject' then
    if p_object_type = 'payout_account' then update public.payout_accounts set status = 'rejected' where id = p_object_id;
    elsif p_object_type = 'document' then update public.merchant_documents set status = 'rejected', reviewed_at = now() where id = p_object_id;
    end if;   -- un marchand refusé reste « pending » : il corrige son dossier
    return 'rejected';
  end if;

  select count(*) into approvals from core.approvals
  where object_type = p_object_type and object_id = p_object_id and decision = 'approve';
  if approvals < needed then return 'awaiting_second_approval'; end if;

  if p_object_type = 'document' then
    update public.merchant_documents set status = 'accepted', reviewed_at = now() where id = p_object_id;
  elsif p_object_type = 'payout_account' then
    update public.payout_accounts set status = 'replaced'
    where merchant_id = mid and status = 'active'
      and currency = (select currency from public.payout_accounts where id = p_object_id);
    update public.payout_accounts set status = 'active', activated_at = now() where id = p_object_id;
  else
    -- Activation du marchand : pièces requises acceptées et un compte de versement actif.
    select string_agg(k, ', ') into missing
    from jsonb_array_elements_text(core.setting('merchant_required_documents')) k
    where not exists (select 1 from public.merchant_documents d
                      where d.merchant_id = mid and d.kind::text = k and d.status = 'accepted');
    if missing is not null then raise exception using errcode = 'P0001', message = 'missing_documents: ' || missing; end if;
    if not exists (select 1 from public.payout_accounts where merchant_id = mid and status = 'active') then
      raise exception using errcode = 'P0001', message = 'missing_payout_account';
    end if;
    update public.merchants set status = 'active' where id = mid;
  end if;
  perform core.audit('system', null, p_object_type || '.activated', p_object_type, p_object_id::text);
  return 'activated';
end $$;

revoke all on function public.register_document(uuid, public.document_kind, text),
  public.add_payout_account(uuid, public.payout_method, public.currency, text, public.mobile_operator, text, text, text),
  public.staff_decide(text, uuid, text, text) from public, anon;
grant execute on function public.register_document(uuid, public.document_kind, text),
  public.add_payout_account(uuid, public.payout_method, public.currency, text, public.mobile_operator, text, text, text),
  public.staff_decide(text, uuid, text, text) to authenticated;
grant select, insert on core.approvals to service_role;

-- Étape 2 (docs/plan-systeme.md), partie 1 : réglages, double authentification, marchands, membres, invitations.

-- ───────────────────────── Réglages (jamais en dur dans le code)
create table core.settings (
  key text primary key,
  value jsonb not null,
  note text not null,            -- origine de la valeur : décidée, proposée, à valider
  updated_at timestamptz not null default now()
);
alter table core.settings enable row level security;
insert into core.settings (key, value, note) values
  ('approvals_required', '2', 'Décidé (cahier-securite §4) : double validation des gestes sensibles'),
  ('api_rate_limit_per_minute', '300', 'Valeur proposée, à ajuster après tests de charge'),
  ('api_auth_failures_per_ip_15min', '20', 'Valeur proposée'),
  ('max_active_keys_per_env', '5', 'Valeur proposée'),
  ('merchant_creations_per_user_per_day', '3', 'Valeur proposée'),
  ('invitations_per_merchant_per_day', '20', 'Valeur proposée'),
  ('invitation_ttl_hours', '72', 'Valeur proposée'),
  ('merchant_required_documents', '["rccm", "id_nat", "nif"]', 'À valider avec le juriste et les partenaires'),
  ('document_max_bytes', '10485760', 'Valeur proposée (10 Mo)');

create or replace function core.setting(p_key text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select value from core.settings where key = p_key
$$;

-- ───────────────────────── Limites de débit
create table core.rate_limits (
  bucket text not null,
  window_start timestamptz not null,
  count int not null default 0,
  primary key (bucket, window_start)
);
alter table core.rate_limits enable row level security;

-- Renvoie true si l'action est permise (compteur par fenêtre de temps).
create or replace function core.hit_rate_limit(p_bucket text, p_limit int, p_window interval)
returns boolean language plpgsql volatile security definer set search_path = '' as $$
declare w timestamptz := date_bin(p_window, now(), timestamptz '2000-01-01 00:00:00+00'); c int;
begin
  insert into core.rate_limits (bucket, window_start, count) values (p_bucket, w, 1)
  on conflict (bucket, window_start) do update set count = core.rate_limits.count + 1
  returning count into c;
  return c <= p_limit;
end $$;

-- ───────────────────────── Audit
create or replace function core.audit(p_actor_type text, p_actor_id text, p_action text,
  p_object_type text, p_object_id text, p_details jsonb default '{}'::jsonb, p_env public.environment default null)
returns void language sql volatile security definer set search_path = '' as $$
  insert into core.audit_log (actor_type, actor_id, action, object_type, object_id, details, environment)
  values (p_actor_type, p_actor_id, p_action, p_object_type, p_object_id, coalesce(p_details, '{}'::jsonb), p_env)
$$;

-- ───────────────────────── Double authentification obligatoire
create or replace function core.require_aal2() returns uuid
language plpgsql stable set search_path = '' as $$
declare uid uuid := (select auth.uid());
begin
  if uid is null then raise exception using errcode = '42501', message = 'not_authenticated'; end if;
  if coalesce((select auth.jwt() ->> 'aal'), '') <> 'aal2' then
    raise exception using errcode = '42501', message = 'mfa_required';
  end if;
  return uid;
end $$;

-- Lecture du portail : membre ET session avec double authentification.
create or replace function core.is_member(p_merchant uuid, p_roles public.member_role[] default null)
returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce((select auth.jwt() ->> 'aal'), '') = 'aal2'
     and exists (
       select 1 from public.merchant_members m
       where m.merchant_id = p_merchant
         and m.user_id = (select auth.uid())
         and (p_roles is null or m.role = any (p_roles))
     )
$$;

-- Exige un rôle sur le marchand ; renvoie l'utilisateur.
create or replace function core.require_role(p_merchant uuid, p_roles public.member_role[])
returns uuid language plpgsql stable security definer set search_path = '' as $$
declare uid uuid := core.require_aal2();
begin
  if not exists (select 1 from public.merchant_members
                 where merchant_id = p_merchant and user_id = uid and role = any (p_roles)) then
    raise exception using errcode = '42501', message = 'forbidden';
  end if;
  return uid;
end $$;

-- ───────────────────────── Équipe Goblaire Pay (ajoutée uniquement par un administrateur en base)
create table core.staff (
  user_id uuid primary key references auth.users (id) on delete cascade,
  role text not null check (role in ('reviewer', 'admin')),
  active boolean not null default true,
  created_at timestamptz not null default now()
);
alter table core.staff enable row level security;

create or replace function core.require_staff() returns uuid
language plpgsql stable security definer set search_path = '' as $$
declare uid uuid := core.require_aal2();
begin
  if not exists (select 1 from core.staff where user_id = uid and active) then
    raise exception using errcode = '42501', message = 'forbidden';
  end if;
  return uid;
end $$;

-- ───────────────────────── Créer un marchand (le créateur devient propriétaire)
create or replace function public.create_merchant(p_legal_name text, p_trade_name text default null, p_city text default null)
returns uuid language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := core.require_aal2(); mid uuid;
begin
  if not core.hit_rate_limit('create_merchant:' || uid, (core.setting('merchant_creations_per_user_per_day'))::int, interval '1 day') then
    raise exception using errcode = 'P0001', message = 'rate_limited';
  end if;
  insert into public.merchants (legal_name, trade_name, city)
  values (btrim(p_legal_name), nullif(btrim(p_trade_name), ''), nullif(btrim(p_city), ''))
  returning id into mid;
  insert into public.merchant_members (merchant_id, user_id, role) values (mid, uid, 'owner');
  perform core.audit('user', uid::text, 'merchant.created', 'merchant', mid::text);
  return mid;
end $$;

-- Mettre à jour l'identification de l'entreprise (tant que le dossier n'est pas validé).
create or replace function public.update_merchant_identity(p_merchant uuid, p_legal_name text, p_trade_name text,
  p_rccm text, p_id_nat text, p_nif text, p_city text)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := core.require_role(p_merchant, array['owner']::public.member_role[]);
begin
  if (select status from public.merchants where id = p_merchant) <> 'pending' then
    raise exception using errcode = 'P0001', message = 'merchant_not_editable';
  end if;
  update public.merchants set legal_name = btrim(p_legal_name), trade_name = nullif(btrim(p_trade_name), ''),
    rccm = nullif(btrim(p_rccm), ''), id_nat = nullif(btrim(p_id_nat), ''), nif = nullif(btrim(p_nif), ''),
    city = nullif(btrim(p_city), '')
  where id = p_merchant;
  perform core.audit('user', uid::text, 'merchant.identity_updated', 'merchant', p_merchant::text);
end $$;

-- ───────────────────────── Invitations
create table public.merchant_invitations (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  email text not null check (email = lower(email) and email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  role public.member_role not null check (role <> 'owner'),
  token_hash bytea not null unique,
  invited_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  accepted_at timestamptz,
  revoked_at timestamptz
);
create index merchant_invitations_merchant_idx on public.merchant_invitations (merchant_id);
create index merchant_invitations_invited_by_idx on public.merchant_invitations (invited_by);
alter table public.merchant_invitations enable row level security;
create policy "propriétaires et administrateurs lisent les invitations" on public.merchant_invitations
  for select to authenticated using ((select core.is_member(merchant_id, array['owner', 'admin']::public.member_role[])));
-- token_hash n'est jamais lisible depuis le portail.
grant select (id, merchant_id, email, role, invited_by, created_at, expires_at, accepted_at, revoked_at)
  on public.merchant_invitations to authenticated;

-- Renvoie le jeton d'invitation (affiché une seule fois ; seul son haché est stocké).
create or replace function public.invite_member(p_merchant uuid, p_email text, p_role public.member_role)
returns text language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := core.require_role(p_merchant, array['owner', 'admin']::public.member_role[]);
        my_role public.member_role; token text;
begin
  select role into my_role from public.merchant_members where merchant_id = p_merchant and user_id = uid;
  if p_role = 'owner' or (my_role = 'admin' and p_role = 'admin') then
    raise exception using errcode = '42501', message = 'role_not_allowed';
  end if;
  if not core.hit_rate_limit('invite:' || p_merchant, (core.setting('invitations_per_merchant_per_day'))::int, interval '1 day') then
    raise exception using errcode = 'P0001', message = 'rate_limited';
  end if;
  token := 'inv_' || encode(extensions.gen_random_bytes(24), 'hex');
  insert into public.merchant_invitations (merchant_id, email, role, token_hash, invited_by, expires_at)
  values (p_merchant, lower(btrim(p_email)), p_role, extensions.digest(token, 'sha256'), uid,
          now() + make_interval(hours => (core.setting('invitation_ttl_hours'))::int));
  perform core.audit('user', uid::text, 'member.invited', 'merchant', p_merchant::text,
                     jsonb_build_object('role', p_role, 'email', lower(btrim(p_email))));
  return token;
end $$;

-- L'invité accepte : son adresse doit être confirmée et identique à celle de l'invitation.
create or replace function public.accept_invitation(p_token text)
returns uuid language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := core.require_aal2(); inv public.merchant_invitations; u auth.users;
begin
  if not core.hit_rate_limit('accept_invitation:' || uid, 10, interval '1 hour') then
    raise exception using errcode = 'P0001', message = 'rate_limited';
  end if;
  select * into inv from public.merchant_invitations
  where token_hash = extensions.digest(p_token, 'sha256') for update;
  select * into u from auth.users where id = uid;
  if inv.id is null or inv.accepted_at is not null or inv.revoked_at is not null or inv.expires_at < now()
     or u.email_confirmed_at is null or lower(u.email) <> inv.email then
    raise exception using errcode = 'P0001', message = 'invitation_invalid';
  end if;
  insert into public.merchant_members (merchant_id, user_id, role) values (inv.merchant_id, uid, inv.role)
  on conflict (merchant_id, user_id) do nothing;
  update public.merchant_invitations set accepted_at = now() where id = inv.id;
  perform core.audit('user', uid::text, 'member.joined', 'merchant', inv.merchant_id::text, jsonb_build_object('role', inv.role));
  return inv.merchant_id;
end $$;

create or replace function public.revoke_invitation(p_invitation uuid)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid; mid uuid;
begin
  select merchant_id into mid from public.merchant_invitations where id = p_invitation;
  uid := core.require_role(mid, array['owner', 'admin']::public.member_role[]);
  update public.merchant_invitations set revoked_at = now() where id = p_invitation and accepted_at is null;
  perform core.audit('user', uid::text, 'member.invitation_revoked', 'merchant', mid::text);
end $$;

-- Retirer un membre (jamais le propriétaire ; un administrateur ne retire pas un autre administrateur).
create or replace function public.remove_member(p_merchant uuid, p_user uuid)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := core.require_role(p_merchant, array['owner', 'admin']::public.member_role[]);
        my_role public.member_role; target public.member_role;
begin
  select role into my_role from public.merchant_members where merchant_id = p_merchant and user_id = uid;
  select role into target from public.merchant_members where merchant_id = p_merchant and user_id = p_user;
  if target is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if target = 'owner' or (my_role = 'admin' and target = 'admin') then
    raise exception using errcode = '42501', message = 'role_not_allowed';
  end if;
  delete from public.merchant_members where merchant_id = p_merchant and user_id = p_user;
  perform core.audit('user', uid::text, 'member.removed', 'merchant', p_merchant::text, jsonb_build_object('user', p_user, 'role', target));
end $$;

-- ───────────────────────── Droits : seules les fonctions prévues sont appelables
revoke all on function public.create_merchant(text, text, text), public.update_merchant_identity(uuid, text, text, text, text, text, text),
  public.invite_member(uuid, text, public.member_role), public.accept_invitation(text), public.revoke_invitation(uuid),
  public.remove_member(uuid, uuid) from public, anon;
grant execute on function public.create_merchant(text, text, text), public.update_merchant_identity(uuid, text, text, text, text, text, text),
  public.invite_member(uuid, text, public.member_role), public.accept_invitation(text), public.revoke_invitation(uuid),
  public.remove_member(uuid, uuid) to authenticated;
revoke all on function core.setting(text), core.hit_rate_limit(text, int, interval), core.audit(text, text, text, text, text, jsonb, public.environment),
  core.require_aal2(), core.require_role(uuid, public.member_role[]), core.require_staff() from public, anon, authenticated;
grant select, insert, update on core.settings, core.rate_limits, core.staff to service_role;
grant delete on core.rate_limits to service_role;

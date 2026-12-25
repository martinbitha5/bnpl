-- Étape 4 (docs/plan-systeme.md) : paiements (checkouts), échéancier de prépaiement, liens de paiement, idempotence.
-- Seul le PRÉPAIEMENT est proposé : le crédit attend les prêteurs partenaires (étapes 7-8).
-- Règle d'échéancier reprise TELLE QUELLE du projet agence (web/src/pages/checkout/Summary.tsx, fonction schedule) :
--   1re échéance aujourd'hui ; dernière = date du service − N jours (7 chez Goblaire Airlines) ;
--   écart = max(n, jours entre aujourd'hui et la dernière date) ; échéance i à aujourd'hui + floor(écart × i / (n − 1)) ;
--   montants égaux arrondis, le reste sur la dernière.
-- Envoi SMS et e-mail : BLOQUANT (fournisseurs non choisis). WhatsApp : lien « wa.me » que le marchand envoie lui-même.

insert into core.settings (key, value, note) values
  ('checkout_default_ttl_hours', '48', 'Valeur proposée'),
  ('checkout_max_ttl_hours', '168', 'Valeur proposée (7 jours)'),
  ('prepayment_requires_verified_identity', 'false', 'À définir avec Goblaire Airlines (prépaiement sans crédit)'),
  ('pay_page_base_url', '"https://goblaire-pay.com/p/"', 'À définir : domaine réel non choisi (valeur provisoire du site)'),
  ('public_pay_requests_per_ip_per_minute', '60', 'Valeur proposée');

create type public.checkout_status as enum ('created', 'opened', 'confirmed', 'expired', 'canceled');
create type public.plan_type as enum ('prepayment', 'credit');

-- ───────────────────────── Offres de plan par marchand (fixées par l'équipe)
create table core.merchant_plans (
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  plan_type public.plan_type not null,
  installments int[] not null check (array_length(installments, 1) between 1 and 12 and 1 < all (installments) and 24 >= all (installments)),
  last_due_days_before_service int check (last_due_days_before_service between 0 and 365),
  min_total bigint check (min_total > 0),
  max_total bigint check (max_total > 0),
  timezone text not null default 'Africa/Kinshasa',
  enabled boolean not null default true,
  updated_at timestamptz not null default now(),
  primary key (merchant_id, plan_type)
);
alter table core.merchant_plans enable row level security;

create or replace function public.staff_set_merchant_plan(p_merchant uuid, p_plan public.plan_type, p_installments int[],
  p_days_before int, p_min_total bigint default null, p_max_total bigint default null, p_enabled boolean default true)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff();
begin
  if p_plan = 'credit' then raise exception using errcode = 'P0001', message = 'credit_not_available'; end if;  -- étapes 7-8
  insert into core.merchant_plans (merchant_id, plan_type, installments, last_due_days_before_service, min_total, max_total, enabled)
  values (p_merchant, p_plan, p_installments, p_days_before, p_min_total, p_max_total, p_enabled)
  on conflict (merchant_id, plan_type) do update set installments = excluded.installments,
    last_due_days_before_service = excluded.last_due_days_before_service, min_total = excluded.min_total,
    max_total = excluded.max_total, enabled = excluded.enabled, updated_at = now();
  perform core.audit('staff', sid::text, 'merchant_plan.set', 'merchant', p_merchant::text,
    jsonb_build_object('plan', p_plan, 'installments', p_installments, 'days_before', p_days_before, 'min', p_min_total, 'max', p_max_total, 'enabled', p_enabled));
end $$;

-- ───────────────────────── Échéancier de prépaiement (règle agence)
create or replace function core.prepayment_schedule(p_total bigint, p_n int, p_service date, p_today date, p_days_before int)
returns table (seq int, due_date date, amount bigint) language sql immutable set search_path = '' as $$
  with p as (select greatest(p_n, (p_service - p_days_before) - p_today) as span,
                    round(p_total::numeric / p_n)::bigint as share)
  select i + 1,
         p_today + case when p_n > 1 and i > 0 then floor(p.span * i::numeric / (p_n - 1))::int else 0 end,
         case when i = p_n - 1 then p_total - p.share * (p_n - 1) else p.share end
  from p, generate_series(0, p_n - 1) i
  order by i
$$;

-- Plans proposés pour un paiement donné (JSON prêt à renvoyer).
create or replace function core.checkout_plans(p_merchant uuid, p_total bigint, p_service date)
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'type', 'prepayment', 'installments', n,
           'schedule', (select jsonb_agg(jsonb_build_object('seq', s.seq, 'due_date', s.due_date, 'amount', s.amount) order by s.seq)
                        from core.prepayment_schedule(p_total, n, p_service,
                             (now() at time zone mp.timezone)::date, coalesce(mp.last_due_days_before_service, 0)) s))
         order by n), '[]'::jsonb)
  from core.merchant_plans mp, unnest(mp.installments) n
  where mp.merchant_id = p_merchant and mp.plan_type = 'prepayment' and mp.enabled
    and p_service is not null and p_service >= (now() at time zone mp.timezone)::date
    and (mp.min_total is null or p_total >= mp.min_total)
    and (mp.max_total is null or p_total <= mp.max_total)
$$;

-- ───────────────────────── Paiements
create table public.checkouts (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  environment public.environment not null,
  order_id text not null check (length(order_id) between 1 and 100),
  currency public.currency not null,
  total bigint not null check (total > 0 and total <= 100000000000),
  items jsonb not null default '[]'::jsonb,
  customer jsonb not null,
  service_date date,
  itinerary jsonb,
  metadata jsonb not null default '{}'::jsonb,
  confirmation_url text,
  cancel_url text,
  channel text not null default 'none' check (channel in ('none', 'whatsapp', 'qr')),
  link_token_hash bytea not null unique,
  status public.checkout_status not null default 'created',
  selected_plan jsonb,
  customer_id uuid references public.customers (id),
  checkout_token_hash bytea unique,
  created_at timestamptz not null default now(),
  opened_at timestamptz,
  confirmed_at timestamptz,
  expires_at timestamptz not null
);
create index checkouts_merchant_idx on public.checkouts (merchant_id, environment, created_at desc);
create index checkouts_customer_idx on public.checkouts (customer_id);
create index checkouts_expiry_idx on public.checkouts (expires_at) where status in ('created', 'opened');
alter table public.checkouts enable row level security;
create policy "membres lisent les paiements de leur marchand" on public.checkouts
  for select to authenticated using ((select core.is_member(merchant_id)));
create policy "un client lit les paiements qu'il a confirmés" on public.checkouts
  for select to authenticated using (customer_id = (select auth.uid()));
grant select (id, merchant_id, environment, order_id, currency, total, items, customer, service_date, itinerary, metadata,
  channel, status, selected_plan, customer_id, created_at, opened_at, confirmed_at, expires_at) on public.checkouts to authenticated;

create table core.checkout_events (
  id bigint generated always as identity primary key,
  checkout_id uuid not null references public.checkouts (id) on delete cascade,
  type text not null check (type in ('created', 'opened', 'confirmed', 'expired', 'canceled', 'updated')),
  at timestamptz not null default now(),
  details jsonb not null default '{}'::jsonb
);
alter table core.checkout_events enable row level security;
create index checkout_events_checkout_idx on core.checkout_events (checkout_id);
create trigger checkout_events_append_only before update or delete on core.checkout_events for each row execute function core.forbid_change();

-- Validation stricte d'une adresse de retour.
create or replace function core.valid_return_url(p_url text, p_env public.environment) returns boolean
language sql immutable set search_path = '' as $$
  select p_url is null or (length(p_url) <= 500 and p_url !~ '[\s<>"]' and p_url !~ '^[a-z]+://[^/]*@'
    and (p_url ~ '^https://[A-Za-z0-9.-]+(:[0-9]+)?(/|$)'
         or (p_env = 'sandbox' and p_url ~ '^http://(localhost|127\.0\.0\.1)(:[0-9]+)?(/|$)')))
$$;

-- Crée un paiement à partir de la requête de l'API (service_role uniquement). Renvoie la réponse JSON de l'API.
create or replace function public.api_create_checkout(p_key uuid, p_body jsonb)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare k core.api_keys; b jsonb := p_body; it jsonb; items_sum bigint := 0; total bigint; cur text; chan text;
        phone text; ttl int; svc date; tok text; cid uuid; plans jsonb; m public.merchants; url text; wa text;
begin
  select * into k from core.api_keys where id = p_key and revoked_at is null;
  if k.id is null then raise exception using errcode = '42501', message = 'unauthorized'; end if;
  select * into m from public.merchants where id = k.merchant_id;

  -- Champs obligatoires et formats
  if coalesce(jsonb_typeof(b -> 'total'), '') <> 'number' or coalesce(b ->> 'total', '') !~ '^[0-9]{1,12}$' then
    raise exception using errcode = '22023', message = 'invalid_field:total'; end if;
  total := (b ->> 'total')::bigint;
  if total <= 0 or total > 100000000000 then raise exception using errcode = '22023', message = 'invalid_field:total'; end if;
  cur := coalesce(b ->> 'currency', 'USD');
  if cur not in ('USD', 'CDF') then raise exception using errcode = '22023', message = 'invalid_field:currency'; end if;
  if coalesce(length(b ->> 'order_id'), 0) not between 1 and 100 then raise exception using errcode = '22023', message = 'invalid_field:order_id'; end if;
  phone := b #>> '{customer,phone_number}';
  if phone is null or phone !~ '^\+243[0-9]{9}$' then raise exception using errcode = '22023', message = 'invalid_field:customer.phone_number'; end if;
  if coalesce(length(b #>> '{customer,name,full}'), length(b #>> '{customer,name,first}'), 0) not between 1 and 200 then
    raise exception using errcode = '22023', message = 'invalid_field:customer.name'; end if;
  if b #>> '{customer,email}' is not null and (b #>> '{customer,email}') !~ '^[^@\s]{1,64}@[^@\s]{1,255}\.[^@\s]{2,}$' then
    raise exception using errcode = '22023', message = 'invalid_field:customer.email'; end if;

  -- Articles : au plus 100, total des articles + frais − remises = total
  if b ? 'items' then
    if jsonb_typeof(b -> 'items') <> 'array' or jsonb_array_length(b -> 'items') not between 1 and 100 then
      raise exception using errcode = '22023', message = 'invalid_field:items'; end if;
    for it in select * from jsonb_array_elements(b -> 'items') loop
      if coalesce(length(it ->> 'display_name'), 0) not between 1 and 200 or length(it ->> 'sku') > 100
         or coalesce(it ->> 'unit_price', '') !~ '^[0-9]{1,12}$' or coalesce(it ->> 'qty', '') !~ '^[0-9]{1,4}$' or (it ->> 'qty')::int not between 1 and 1000 then
        raise exception using errcode = '22023', message = 'invalid_field:items'; end if;
      items_sum := items_sum + (it ->> 'unit_price')::bigint * (it ->> 'qty')::int;
    end loop;
    if coalesce(b ->> 'shipping_amount', '0') !~ '^[0-9]{1,12}$' or coalesce(b ->> 'tax_amount', '0') !~ '^[0-9]{1,12}$'
       or coalesce(b ->> 'discount_amount', '0') !~ '^[0-9]{1,12}$' then
      raise exception using errcode = '22023', message = 'invalid_field:amounts'; end if;
    if items_sum + coalesce((b ->> 'shipping_amount')::bigint, 0) + coalesce((b ->> 'tax_amount')::bigint, 0)
       - coalesce((b ->> 'discount_amount')::bigint, 0) <> total then
      raise exception using errcode = '22023', message = 'invalid_field:total_mismatch'; end if;
  end if;

  if b ? 'itinerary' and (jsonb_typeof(b -> 'itinerary') <> 'array' or jsonb_array_length(b -> 'itinerary') > 20) then
    raise exception using errcode = '22023', message = 'invalid_field:itinerary'; end if;
  if b ? 'service_date' then
    begin svc := (b ->> 'service_date')::date; exception when others then raise exception using errcode = '22023', message = 'invalid_field:service_date'; end;
  end if;
  if not core.valid_return_url(b ->> 'confirmation_url', k.environment) then raise exception using errcode = '22023', message = 'invalid_field:confirmation_url'; end if;
  if not core.valid_return_url(b ->> 'cancel_url', k.environment) then raise exception using errcode = '22023', message = 'invalid_field:cancel_url'; end if;
  if b ? 'metadata' and (jsonb_typeof(b -> 'metadata') <> 'object' or length((b -> 'metadata')::text) > 4000) then
    raise exception using errcode = '22023', message = 'invalid_field:metadata'; end if;

  chan := coalesce(b ->> 'channel', 'none');
  if chan in ('sms', 'email') then raise exception using errcode = '22023', message = 'channel_unavailable'; end if;
  if chan not in ('none', 'whatsapp', 'qr') then raise exception using errcode = '22023', message = 'invalid_field:channel'; end if;
  if coalesce(b ->> 'expires_in_hours', '1') !~ '^[0-9]{1,4}$' then raise exception using errcode = '22023', message = 'invalid_field:expires_in_hours'; end if;
  ttl := coalesce((b ->> 'expires_in_hours')::int, (core.setting('checkout_default_ttl_hours'))::int);
  if ttl not between 1 and (core.setting('checkout_max_ttl_hours'))::int then raise exception using errcode = '22023', message = 'invalid_field:expires_in_hours'; end if;

  tok := encode(extensions.gen_random_bytes(18), 'hex');   -- 144 bits, jamais stocké en clair
  insert into public.checkouts (merchant_id, environment, order_id, currency, total, items, customer, service_date, itinerary, metadata,
    confirmation_url, cancel_url, channel, link_token_hash, expires_at)
  values (k.merchant_id, k.environment, b ->> 'order_id', cur::public.currency, total, coalesce(b -> 'items', '[]'::jsonb),
    jsonb_strip_nulls(jsonb_build_object('name', b #> '{customer,name}', 'phone_number', phone, 'email', b #>> '{customer,email}')),
    svc, b -> 'itinerary', coalesce(b -> 'metadata', '{}'::jsonb), b ->> 'confirmation_url', b ->> 'cancel_url', chan,
    extensions.digest(tok, 'sha256'), now() + make_interval(hours => ttl))
  returning id into cid;
  insert into core.checkout_events (checkout_id, type) values (cid, 'created');

  plans := core.checkout_plans(k.merchant_id, total, svc);
  url := (core.setting('pay_page_base_url') #>> '{}') || tok;
  -- Le lien WhatsApp est encodé par l'API (encodeURIComponent) à partir de ces deux champs internes.
  if chan = 'whatsapp' then
    wa := 'Bonjour, voici votre lien de paiement ' || coalesce(m.trade_name, m.legal_name) || ' : ' || url;
  end if;
  return jsonb_strip_nulls(jsonb_build_object('object', 'checkout', 'id', cid, 'status', 'created', 'environment', k.environment,
    'order_id', b ->> 'order_id', 'currency', cur, 'total', total, 'url', url,
    '_whatsapp_to', case when chan = 'whatsapp' then ltrim(phone, '+') end, '_whatsapp_text', wa,
    'expires_at', now() + make_interval(hours => ttl), 'plans', plans));
end $$;

-- Lecture par le marchand (service_role).
create or replace function public.api_get_checkout(p_key uuid, p_checkout uuid)
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_strip_nulls(jsonb_build_object('object', 'checkout', 'id', c.id, 'status', c.status, 'environment', c.environment,
    'order_id', c.order_id, 'currency', c.currency, 'total', c.total, 'items', c.items, 'customer', c.customer,
    'service_date', c.service_date, 'metadata', c.metadata, 'channel', c.channel, 'selected_plan', c.selected_plan,
    'created_at', c.created_at, 'opened_at', c.opened_at, 'confirmed_at', c.confirmed_at, 'expires_at', c.expires_at))
  from public.checkouts c join core.api_keys k on k.id = p_key
  where c.id = p_checkout and c.merchant_id = k.merchant_id and c.environment = k.environment
$$;

-- Page publique du client (service_role, appelée par la fonction pay-v1 avec l'adresse IP).
create or replace function public.pay_get_checkout(p_token text, p_ip text)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare c public.checkouts; m public.merchants;
begin
  if not core.hit_rate_limit('pay:' || coalesce(p_ip, 'unknown'), (core.setting('public_pay_requests_per_ip_per_minute'))::int, interval '1 minute') then
    raise exception using errcode = 'P0001', message = 'rate_limited'; end if;
  if p_token !~ '^[0-9a-f]{36}$' then return null; end if;
  select * into c from public.checkouts where link_token_hash = extensions.digest(p_token, 'sha256');
  if c.id is null then return null; end if;
  if c.status in ('created', 'opened') and c.expires_at < now() then
    update public.checkouts set status = 'expired' where id = c.id;
    insert into core.checkout_events (checkout_id, type) values (c.id, 'expired');
    c.status := 'expired';
  elsif c.status = 'created' then
    update public.checkouts set status = 'opened', opened_at = now() where id = c.id;
    insert into core.checkout_events (checkout_id, type) values (c.id, 'opened');
    c.status := 'opened';
  end if;
  select * into m from public.merchants where id = c.merchant_id;
  -- Uniquement ce que le client doit voir : ni téléphone complet, ni e-mail, ni métadonnées du marchand.
  return jsonb_build_object('status', c.status, 'environment', c.environment, 'merchant', coalesce(m.trade_name, m.legal_name),
    'currency', c.currency, 'total', c.total, 'items', c.items, 'service_date', c.service_date,
    'phone_hint', '•••• ' || right(c.customer ->> 'phone_number', 2), 'expires_at', c.expires_at,
    'plans', case when c.status = 'opened' then core.checkout_plans(c.merchant_id, c.total, c.service_date) else '[]'::jsonb end);
end $$;

-- Le client connecté confirme un plan. Son téléphone doit être celui donné par le marchand.
-- Renvoie le jeton de paiement (une seule fois) et l'adresse de retour du marchand.
create or replace function public.confirm_checkout(p_token text, p_installments int)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); cu public.customers; c public.checkouts; plan jsonb; ct text;
begin
  if uid is null then raise exception using errcode = '42501', message = 'not_authenticated'; end if;
  select * into cu from public.customers where id = uid;
  if cu.id is null then raise exception using errcode = '42501', message = 'profile_required'; end if;
  if cu.status = 'blocked' then raise exception using errcode = '42501', message = 'customer_blocked'; end if;
  if (core.setting('prepayment_requires_verified_identity'))::boolean and cu.status <> 'verified' then
    raise exception using errcode = '42501', message = 'identity_verification_required'; end if;
  if not core.hit_rate_limit('confirm:' || uid, 20, interval '1 hour') then raise exception using errcode = 'P0001', message = 'rate_limited'; end if;

  select * into c from public.checkouts where link_token_hash = extensions.digest(coalesce(p_token, ''), 'sha256') for update;
  if c.id is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if c.status not in ('created', 'opened') then raise exception using errcode = 'P0001', message = 'checkout_' || c.status; end if;
  if c.expires_at < now() then raise exception using errcode = 'P0001', message = 'checkout_expired'; end if;
  if c.customer ->> 'phone_number' <> cu.phone then raise exception using errcode = '42501', message = 'phone_mismatch'; end if;

  select p into plan from jsonb_array_elements(core.checkout_plans(c.merchant_id, c.total, c.service_date)) p
  where (p ->> 'installments')::int = p_installments;
  if plan is null then raise exception using errcode = 'P0001', message = 'plan_not_available'; end if;

  ct := 'ct_' || encode(extensions.gen_random_bytes(24), 'hex');
  update public.checkouts set status = 'confirmed', confirmed_at = now(), selected_plan = plan, customer_id = uid,
    checkout_token_hash = extensions.digest(ct, 'sha256') where id = c.id;
  insert into core.checkout_events (checkout_id, type, details) values (c.id, 'confirmed', jsonb_build_object('installments', p_installments));
  perform core.audit('user', uid::text, 'checkout.confirmed', 'checkout', c.id::text, jsonb_build_object('installments', p_installments));
  return jsonb_strip_nulls(jsonb_build_object('checkout_token', ct, 'confirmation_url', c.confirmation_url, 'plan', plan));
end $$;

-- ───────────────────────── Idempotence de l'API (service_role)
-- 'new' : traiter ; 'replay' : renvoyer la réponse gardée ; 'in_progress' : 409 ; 'mismatch' : même clé, autre requête.
create or replace function public.api_idem_begin(p_key uuid, p_idem text, p_request_hash text)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare k core.api_keys; r core.idempotency_keys; h bytea := decode(p_request_hash, 'hex');
begin
  select * into k from core.api_keys where id = p_key;
  if length(coalesce(p_idem, '')) not between 8 and 255 then return jsonb_build_object('state', 'invalid'); end if;
  insert into core.idempotency_keys (merchant_id, environment, key, request_hash, locked_until)
  values (k.merchant_id, k.environment, p_idem, h, now() + interval '30 seconds')
  on conflict (merchant_id, environment, key) do nothing;
  if found then return jsonb_build_object('state', 'new'); end if;
  select * into r from core.idempotency_keys where merchant_id = k.merchant_id and environment = k.environment and key = p_idem for update;
  if r.request_hash <> h then return jsonb_build_object('state', 'mismatch'); end if;
  if r.response_status is not null then return jsonb_build_object('state', 'replay', 'status', r.response_status, 'body', r.response_body); end if;
  if r.locked_until > now() then return jsonb_build_object('state', 'in_progress'); end if;
  update core.idempotency_keys set locked_until = now() + interval '30 seconds' where merchant_id = k.merchant_id and environment = k.environment and key = p_idem;
  return jsonb_build_object('state', 'new');
end $$;

create or replace function public.api_idem_finish(p_key uuid, p_idem text, p_status int, p_body jsonb)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare k core.api_keys;
begin
  select * into k from core.api_keys where id = p_key;
  if p_status >= 500 then   -- erreur serveur : on libère la clé pour permettre une nouvelle tentative
    delete from core.idempotency_keys where merchant_id = k.merchant_id and environment = k.environment and key = p_idem;
  else
    update core.idempotency_keys set response_status = p_status, response_body = p_body, locked_until = null
    where merchant_id = k.merchant_id and environment = k.environment and key = p_idem;
  end if;
end $$;

-- ───────────────────────── Expiration automatique
select cron.schedule('expiration-paiements', '*/10 * * * *', $$
  with e as (update public.checkouts set status = 'expired' where status in ('created', 'opened') and expires_at < now() returning id)
  insert into core.checkout_events (checkout_id, type) select id, 'expired' from e
$$);

-- ───────────────────────── Droits
revoke all on function public.api_create_checkout(uuid, jsonb), public.api_get_checkout(uuid, uuid), public.pay_get_checkout(text, text),
  public.api_idem_begin(uuid, text, text), public.api_idem_finish(uuid, text, int, jsonb) from public, anon, authenticated;
grant execute on function public.api_create_checkout(uuid, jsonb), public.api_get_checkout(uuid, uuid), public.pay_get_checkout(text, text),
  public.api_idem_begin(uuid, text, text), public.api_idem_finish(uuid, text, int, jsonb) to service_role;
revoke all on function public.confirm_checkout(text, int), public.staff_set_merchant_plan(uuid, public.plan_type, int[], int, bigint, bigint, boolean) from public, anon;
grant execute on function public.confirm_checkout(text, int), public.staff_set_merchant_plan(uuid, public.plan_type, int[], int, bigint, bigint, boolean) to authenticated;
revoke all on function core.prepayment_schedule(bigint, int, date, date, int), core.checkout_plans(uuid, bigint, date),
  core.valid_return_url(text, public.environment) from public, anon, authenticated;
grant select, insert, update on core.merchant_plans, core.checkout_events to service_role;

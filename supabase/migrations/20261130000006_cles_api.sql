-- Étape 2, partie 3 : clés API (créées, listées, révoquées) et authentification de l'API côté serveur.

-- Crée une paire de clés. La clé privée est renvoyée UNE fois ; seul son haché SHA-256 est gardé.
-- Production : marchand actif, rôle propriétaire ou administrateur. Sandbox : aussi le rôle développeur.
create or replace function public.create_api_key(p_merchant uuid, p_env public.environment)
returns table (key_id uuid, public_key text, secret_key text)
language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid; pk text; sk text; kid uuid;
begin
  if p_env = 'live' then
    uid := core.require_role(p_merchant, array['owner', 'admin']::public.member_role[]);
    if (select status from public.merchants where id = p_merchant) <> 'active' then
      raise exception using errcode = 'P0001', message = 'merchant_not_active';
    end if;
  else
    uid := core.require_role(p_merchant, array['owner', 'admin', 'developer']::public.member_role[]);
    if (select status from public.merchants where id = p_merchant) in ('suspended', 'closed') then
      raise exception using errcode = 'P0001', message = 'merchant_not_allowed';
    end if;
  end if;
  if (select count(*) from core.api_keys k where k.merchant_id = p_merchant and k.environment = p_env and k.revoked_at is null)
     >= (core.setting('max_active_keys_per_env'))::int then
    raise exception using errcode = 'P0001', message = 'too_many_keys';
  end if;
  pk := 'pk_' || p_env || '_' || encode(extensions.gen_random_bytes(16), 'hex');
  sk := 'sk_' || p_env || '_' || encode(extensions.gen_random_bytes(32), 'hex');
  insert into core.api_keys (merchant_id, environment, public_key, secret_hash, secret_last4, created_by)
  values (p_merchant, p_env, pk, extensions.digest(sk, 'sha256'), right(sk, 4), uid)
  returning id into kid;
  perform core.audit('user', uid::text, 'api_key.created', 'merchant', p_merchant::text, jsonb_build_object('key', kid, 'public_key', pk), p_env);
  return query select kid, pk, sk;
end $$;

create or replace function public.list_api_keys(p_merchant uuid)
returns table (key_id uuid, environment public.environment, public_key text, secret_last4 text,
               created_at timestamptz, last_used_at timestamptz, revoked_at timestamptz)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform core.require_role(p_merchant, array['owner', 'admin', 'developer']::public.member_role[]);
  return query select k.id, k.environment, k.public_key, k.secret_last4::text, k.created_at, k.last_used_at, k.revoked_at
  from core.api_keys k
  where k.merchant_id = p_merchant
    and (k.environment = 'sandbox' or core.is_member(p_merchant, array['owner', 'admin']::public.member_role[]))
  order by k.created_at desc;
end $$;

create or replace function public.revoke_api_key(p_key uuid)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare uid uuid; mid uuid; env public.environment;
begin
  select merchant_id, environment into mid, env from core.api_keys where id = p_key;
  if mid is null then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  uid := core.require_role(mid, case when env = 'live' then array['owner', 'admin']::public.member_role[]
                                     else array['owner', 'admin', 'developer']::public.member_role[] end);
  update core.api_keys set revoked_at = now() where id = p_key and revoked_at is null;
  perform core.audit('user', uid::text, 'api_key.revoked', 'merchant', mid::text, jsonb_build_object('key', p_key), env);
end $$;

-- Appelée par l'Edge Function de l'API (service_role uniquement).
-- Renvoie le marchand si la paire est valide ; aucune ligne sinon. Lève « rate_limited » si trop d'appels ou d'échecs.
create or replace function public.api_authenticate(p_public_key text, p_secret text, p_ip text)
returns table (merchant_id uuid, environment public.environment, key_id uuid)
language plpgsql volatile security definer set search_path = '' as $$
declare k core.api_keys; m_status public.merchant_status;
begin
  if not core.hit_rate_limit('authfail:' || coalesce(p_ip, 'unknown'), (core.setting('api_auth_failures_per_ip_15min'))::int, interval '15 minutes') then
    -- le compteur ci-dessus ne compte que les tentatives ; on le corrige plus bas si l'authentification réussit
    raise exception using errcode = 'P0001', message = 'rate_limited';
  end if;
  select * into k from core.api_keys where public_key = p_public_key and revoked_at is null;
  if k.id is null or k.secret_hash <> extensions.digest(coalesce(p_secret, ''), 'sha256') then
    perform core.audit('api_key', p_public_key, 'api.auth_failed', 'ip', p_ip);
    return;  -- échec : le compteur de l'IP reste incrémenté
  end if;
  -- succès : on retire la tentative du compteur d'échecs
  update core.rate_limits set count = greatest(count - 1, 0)
  where bucket = 'authfail:' || coalesce(p_ip, 'unknown')
    and window_start = date_bin(interval '15 minutes', now(), timestamptz '2000-01-01 00:00:00+00');
  select status into m_status from public.merchants where id = k.merchant_id;
  if m_status in ('suspended', 'closed') or (k.environment = 'live' and m_status <> 'active') then
    raise exception using errcode = '42501', message = 'merchant_not_allowed';
  end if;
  if not core.hit_rate_limit('api:' || k.id, (core.setting('api_rate_limit_per_minute'))::int, interval '1 minute') then
    raise exception using errcode = 'P0001', message = 'rate_limited';
  end if;
  if k.last_used_at is null or k.last_used_at < now() - interval '1 minute' then
    update core.api_keys set last_used_at = now() where id = k.id;
  end if;
  return query select k.merchant_id, k.environment, k.id;
end $$;

-- Audit des appels API (service_role uniquement).
create or replace function public.api_audit(p_key uuid, p_action text, p_details jsonb, p_ip text)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare k core.api_keys;
begin
  select * into k from core.api_keys where id = p_key;
  insert into core.audit_log (actor_type, actor_id, action, object_type, object_id, details, environment, ip)
  values ('api_key', p_key::text, p_action, 'merchant', k.merchant_id::text, coalesce(p_details, '{}'::jsonb), k.environment,
          case when p_ip ~ '^[0-9a-fA-F:.]+$' then p_ip::inet end);
end $$;

revoke all on function public.create_api_key(uuid, public.environment), public.list_api_keys(uuid), public.revoke_api_key(uuid) from public, anon;
grant execute on function public.create_api_key(uuid, public.environment), public.list_api_keys(uuid), public.revoke_api_key(uuid) to authenticated;
revoke all on function public.api_authenticate(text, text, text), public.api_audit(uuid, text, jsonb, text) from public, anon, authenticated;
grant execute on function public.api_authenticate(text, text, text), public.api_audit(uuid, text, jsonb, text) to service_role;

-- ───────────────────────── Nettoyage automatique (compteurs et idempotence expirés)
create extension if not exists pg_cron;
select cron.schedule('nettoyage-limites', '17 * * * *', $$delete from core.rate_limits where window_start < now() - interval '2 days'$$);
select cron.schedule('nettoyage-idempotence', '23 * * * *', $$delete from core.idempotency_keys where expires_at < now()$$);

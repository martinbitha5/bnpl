-- Correction trouvée en test sandbox : un double clic du marchand envoyait la demande de l'échéance SUIVANTE
-- pendant que la précédente était encore en cours (le client recevait deux demandes et payait en avance).
-- Désormais : une seule demande en cours par TRANSACTION, et les échéances se paient dans l'ordre.
create or replace function core.transaction_has_pending_payment(p_transaction uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from core.provider_payments p join public.installments i on i.id = p.installment_id
                 where i.transaction_id = p_transaction and p.status in ('initiated', 'accepted'))
$$;
revoke all on function core.transaction_has_pending_payment(uuid) from public, anon, authenticated;

create or replace function public.collect_prepare(p_key uuid, p_transaction uuid, p_mmo text)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare k core.api_keys; t public.transactions; i public.installments; ph text; dep uuid := gen_random_uuid();
begin
  select * into k from core.api_keys where id = p_key and revoked_at is null;
  select * into t from public.transactions where id = p_transaction and merchant_id = k.merchant_id and environment = k.environment for update;
  if t.id is null then raise exception using errcode = 'P0002', message = 'transaction_not_found'; end if;
  if t.status <> 'authorized' then raise exception using errcode = 'P0001', message = 'transaction_' || t.status; end if;
  if not (core.setting('pawapay_providers_cod') ? coalesce(p_mmo, '')) then raise exception using errcode = '22023', message = 'invalid_field:provider'; end if;
  -- Le verrou « for update » sur la transaction sérialise les doubles clics simultanés.
  if core.transaction_has_pending_payment(t.id) then raise exception using errcode = 'P0001', message = 'payment_in_progress'; end if;
  if not core.hit_rate_limit('collect:' || t.id, (core.setting('collect_requests_per_transaction_per_hour'))::int, interval '1 hour') then
    raise exception using errcode = 'P0001', message = 'rate_limited'; end if;
  -- Toujours la plus ancienne échéance non payée (dans l'ordre).
  select * into i from public.installments where transaction_id = t.id and status <> 'paid' order by seq limit 1 for update;
  if i.id is null then raise exception using errcode = 'P0001', message = 'nothing_to_collect'; end if;
  if p_mmo = 'VODACOM_MPESA_COD' and t.currency = 'CDF' and i.amount % 100 <> 0 then
    raise exception using errcode = 'P0001', message = 'amount_needs_whole_francs'; end if;
  select ltrim(phone, '+') into ph from public.customers where id = t.customer_id;
  insert into core.provider_payments (id, installment_id, environment, provider, mmo, phone, amount, currency)
  values (dep, i.id, t.environment, 'pawapay', p_mmo, ph, i.amount, t.currency);
  update public.installments set status = 'pending' where id = i.id;
  perform core.audit('api_key', p_key::text, 'installment.collect_requested', 'transaction', t.id::text, jsonb_build_object('seq', i.seq, 'deposit', dep), t.environment);
  return jsonb_build_object('deposit_id', dep, 'environment', t.environment, 'seq', i.seq,
    'request', jsonb_build_object('depositId', dep,
      'amount', case when t.currency = 'CDF' and p_mmo = 'VODACOM_MPESA_COD' then (i.amount / 100)::text else to_char(i.amount / 100.0, 'FM999999999990.00') end,
      'currency', t.currency, 'payer', jsonb_build_object('type', 'MMO', 'accountDetails', jsonb_build_object('phoneNumber', ph, 'provider', p_mmo)),
      'clientReferenceId', left(t.order_id || ':' || i.seq, 64)));
end $$;

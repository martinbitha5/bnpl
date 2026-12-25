-- Contrôle ajouté après le test de falsification (étape 9) : une écriture qui ne correspond à aucune opération réelle
-- ouvre son propre incident « ledger_orphan » (en plus de l'écart de solde déjà détecté).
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
  -- 1 bis. Aucune écriture d'encaissement, de remboursement ou de versement sans opération réelle correspondante.
  for r in
    select l.id lid, l.environment env, l.reference_type rt, l.reference_id rid from core.ledger_transactions l
    where (l.reference_type = 'deposit' and not exists (select 1 from core.provider_payments p where p.id::text = l.reference_id))
       or (l.reference_type = 'refund' and not exists (select 1 from core.provider_refunds x where x.id::text = l.reference_id))
       or (l.reference_type = 'payout' and not exists (select 1 from core.payouts x where x.id::text = l.reference_id))
  loop
    -- Une écriture orpheline déjà examinée et résolue à deux (puis corrigée par une écriture inverse) n'est pas rouverte.
    continue when exists (select 1 from core.reconciliation_issues i where i.kind = 'ledger_orphan' and i.object_id = r.lid::text and i.status = 'resolved');
    perform core.open_issue(p_run, r.env, null, null, 'ledger_orphan', 'ledger_transaction', r.lid::text,
      jsonb_build_object('reference', null), jsonb_build_object('reference_type', r.rt, 'reference_id', r.rid));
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


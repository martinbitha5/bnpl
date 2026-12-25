-- Correction trouvée en test (étape 9) : un versement préparé pouvait voir ses montants, son téléphone ou son opérateur
-- modifiés en base (seule la cohérence amount = gross − fees était contrôlée). Désormais, seuls le statut et ses
-- traces (code d'échec, réponse de pawaPay, validateur, dates) peuvent changer ; aucune suppression.
create or replace function core.freeze_payout() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'DELETE' then raise exception 'Suppression interdite sur %', tg_table_name; end if;
  if (to_jsonb(new) - array['status', 'failure_code', 'last_payload', 'approved_by', 'updated_at', 'sent_at', 'completed_at'])
     is distinct from (to_jsonb(old) - array['status', 'failure_code', 'last_payload', 'approved_by', 'updated_at', 'sent_at', 'completed_at']) then
    raise exception 'Versement figé : montants, compte et destinataire ne changent jamais après la préparation';
  end if;
  if old.status in ('completed', 'failed', 'canceled') and new.status is distinct from old.status then
    raise exception 'Versement terminé : statut définitif';
  end if;
  return new;
end $$;
create trigger payouts_frozen before update or delete on core.payouts for each row execute function core.freeze_payout();
revoke all on function core.freeze_payout() from public, anon, authenticated;

-- Conséquence : la revérification à la validation ne retire plus le versement en changeant son statut ;
-- le calcul l'ignore par un réglage local à la transaction SQL.
create or replace function core.payout_candidates(p_merchant uuid, p_env public.environment, p_currency public.currency)
returns table (transaction_id uuid, kind text, gross bigint)
language sql stable security definer set search_path = '' as $$
  with settled as (
    select i.transaction_id, sum(i.gross) s
    from core.payout_items i join core.payouts p on p.id = i.payout_id
    where p.status not in ('failed', 'canceled') and i.transaction_id is not null
      and p.id::text is distinct from nullif(current_setting('gp.exclude_payout', true), '')
    group by i.transaction_id
  )
  select t.id,
         case when st.s is null then 'transaction' else 'adjustment' end,
         (case when t.status in ('paid', 'refunded') then t.amount_paid - t.amount_refunded else 0 end) - coalesce(st.s, 0)
  from public.transactions t
  left join settled st on st.transaction_id = t.id
  where t.merchant_id = p_merchant and t.environment = p_env and t.currency = p_currency
    and (t.status in ('paid', 'refunded') or st.s is not null)
    and not core.transaction_has_pending_payment(t.id)
    and not exists (select 1 from core.provider_refunds r where r.transaction_id = t.id and r.status in ('initiated', 'accepted'))
    and (case when t.status in ('paid', 'refunded') then t.amount_paid - t.amount_refunded else 0 end) - coalesce(st.s, 0) <> 0
$$;

create or replace function core.payout_preview_excluding(p_payout uuid)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare p core.payouts; pv jsonb;
begin
  select * into p from core.payouts where id = p_payout;
  perform set_config('gp.exclude_payout', p.id::text, true);
  pv := core.payout_preview(p.merchant_id, p.environment, p.currency);
  perform set_config('gp.exclude_payout', '', true);
  return pv;
end $$;

-- Correction trouvée en test : la confirmation du relevé bancaire était enregistrée comme une 2e validation du même
-- versement ; la personne qui avait validé le versement ne pouvait donc pas confirmer le relevé (erreur brute).
-- La confirmation a maintenant son propre type ; la règle reste : jamais la personne qui a passé le virement.
alter table core.money_approvals drop constraint money_approvals_object_type_check;
alter table core.money_approvals add constraint money_approvals_object_type_check
  check (object_type in ('fee_rule', 'payout', 'issue', 'bank_confirmation'));

create or replace function public.staff_confirm_bank_payout(p_payout uuid, p_comment text)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare sid uuid := core.require_staff(); p core.payouts;
begin
  if coalesce(length(btrim(p_comment)), 0) not between 3 and 1000 then raise exception using errcode = '22023', message = 'invalid_field:comment'; end if;
  select * into p from core.payouts where id = p_payout for update;
  if p.id is null or p.channel <> 'bank' then raise exception using errcode = 'P0001', message = 'not_found'; end if;
  if p.status <> 'sending' then raise exception using errcode = 'P0001', message = 'payout_' || p.status; end if;
  if sid = p.executed_by then raise exception using errcode = '42501', message = 'author_cannot_approve'; end if;
  if exists (select 1 from public.merchant_members where merchant_id = p.merchant_id and user_id = sid) then
    raise exception using errcode = '42501', message = 'conflict_of_interest'; end if;
  insert into core.money_approvals (object_type, object_id, staff_id, decision, comment)
  values ('bank_confirmation', p.id, sid, 'approve', 'Relevé bancaire : ' || btrim(p_comment));
  update core.payouts set status = 'completed', completed_at = now() where id = p.id;
  perform core.book_payout(p.id);
  perform core.audit('staff', sid::text, 'payout.bank_confirmed', 'merchant', p.merchant_id::text, jsonb_build_object('payout', p.id, 'comment', p_comment), p.environment);
end $$;

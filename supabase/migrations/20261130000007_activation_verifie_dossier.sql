-- Correction trouvée en test : le dossier d'un marchand est vérifié AVANT d'enregistrer une validation,
-- pas seulement à la dernière (sinon une 1re validation pouvait porter sur un dossier incomplet).
create or replace function core.merchant_missing(p_merchant uuid) returns text
language sql stable security definer set search_path = '' as $$
  select nullif(concat_ws(', ',
    (select string_agg(k, ', ') from jsonb_array_elements_text(core.setting('merchant_required_documents')) k
      where not exists (select 1 from public.merchant_documents d
                        where d.merchant_id = p_merchant and d.kind::text = k and d.status = 'accepted')),
    case when not exists (select 1 from public.payout_accounts where merchant_id = p_merchant and status = 'active')
         then 'payout_account' end), '')
$$;
revoke all on function core.merchant_missing(uuid) from public, anon, authenticated;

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
  if p_object_type = 'merchant' and p_decision = 'approve' then
    missing := core.merchant_missing(mid);
    if missing is not null then raise exception using errcode = 'P0001', message = 'incomplete: ' || missing; end if;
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
    update public.merchants set status = 'active' where id = mid;
  end if;
  perform core.audit('system', null, p_object_type || '.activated', p_object_type, p_object_id::text);
  return 'activated';
end $$;

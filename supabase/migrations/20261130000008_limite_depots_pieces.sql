-- Empêche de remplir le stockage : nombre maximal de fichiers par dossier marchand.
insert into core.settings (key, value, note) values ('max_documents_per_merchant', '30', 'Valeur proposée');

create or replace function core.can_upload_document(p_name text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare mid uuid;
begin
  begin mid := split_part(p_name, '/', 1)::uuid; exception when others then return false; end;
  if not core.is_member(mid, array['owner', 'admin']::public.member_role[]) then return false; end if;
  -- un seul niveau de dossier, nom raisonnable, pas de « .. »
  if p_name !~ '^[0-9a-f-]{36}/[A-Za-z0-9._-]{1,100}$' or p_name like '%..%' then return false; end if;
  return (select count(*) from storage.objects where bucket_id = 'merchant-documents' and name like mid::text || '/%')
         < (core.setting('max_documents_per_merchant'))::int;
end $$;
grant execute on function core.can_upload_document(text) to authenticated;

drop policy "pièces : dépôt par propriétaire/admin" on storage.objects;
create policy "pièces : dépôt par propriétaire/admin" on storage.objects for insert to authenticated
  with check (bucket_id = 'merchant-documents' and (select core.can_upload_document(name)));

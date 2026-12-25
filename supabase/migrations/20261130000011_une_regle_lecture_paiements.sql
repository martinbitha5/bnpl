-- Une seule règle de lecture (alerte de performance Supabase « multiple permissive policies »).
drop policy "membres lisent les paiements de leur marchand" on public.checkouts;
drop policy "un client lit les paiements qu'il a confirmés" on public.checkouts;
create policy "membres du marchand ou client concerné lisent le paiement" on public.checkouts
  for select to authenticated using (customer_id = (select auth.uid()) or (select core.is_member(merchant_id)));

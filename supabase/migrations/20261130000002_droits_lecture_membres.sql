-- Les membres connectés lisent (et seulement lisent) leur marchand ; les règles RLS filtrent les lignes.
-- (Sur ce projet, Supabase n'accorde aucun droit par défaut aux rôles anon/authenticated.)
grant usage on schema public to authenticated;
grant select on public.merchants, public.merchant_members to authenticated;

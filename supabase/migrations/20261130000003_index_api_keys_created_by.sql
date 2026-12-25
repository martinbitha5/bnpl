create index api_keys_created_by_idx on core.api_keys (created_by);
comment on schema core is 'Privé : jamais exposé à l''API. RLS sans règle = accès refusé à tous sauf au serveur (service_role).';

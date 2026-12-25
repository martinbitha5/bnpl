// Page publique d'un lien de paiement : le client voit le récapitulatif et les plans (sans compte, avec le jeton du lien).
// La confirmation se fait connecté (RPC confirm_checkout) : téléphone vérifié par code SMS, identique à celui du marchand.
// Sécurité : jeton de 144 bits jamais stocké en clair, limite de requêtes par adresse IP, aucune donnée sensible renvoyée.
import { createClient } from 'npm:@supabase/supabase-js@2'

const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
  auth: { persistSession: false, autoRefreshToken: false },
})

// Le site appelle cette fonction depuis le navigateur : seule l'origine du site est autorisée (à compléter avec le vrai domaine).
const ALLOWED_ORIGINS = new Set(['http://localhost:5180'])

Deno.serve(async (req) => {
  const rid = crypto.randomUUID()
  const origin = req.headers.get('origin') ?? ''
  const cors: Record<string, string> = ALLOWED_ORIGINS.has(origin) ? { 'Access-Control-Allow-Origin': origin, Vary: 'Origin' } : {}
  const headers = {
    'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff',
    'Referrer-Policy': 'no-referrer', 'X-Request-Id': rid, ...cors,
  }
  const out = (status: number, body: unknown, extra: Record<string, string> = {}) =>
    new Response(JSON.stringify(body), { status, headers: { ...headers, ...extra } })

  if (req.method === 'OPTIONS') return new Response(null, { status: cors['Access-Control-Allow-Origin'] ? 204 : 403, headers: { ...cors, 'Access-Control-Allow-Methods': 'GET', 'Access-Control-Max-Age': '600' } })
  if (req.method !== 'GET') return out(405, { code: 'method_not_allowed' }, { Allow: 'GET' })
  if (req.url.length > 300) return out(414, { code: 'uri_too_long' })

  const token = new URL(req.url).pathname.split('/').pop() ?? ''
  const ip = (req.headers.get('x-forwarded-for') ?? '').split(',')[0].trim() || null
  try {
    const { data, error } = await db.rpc('pay_get_checkout', { p_token: token, p_ip: ip }).abortSignal(AbortSignal.timeout(8000))
    if (error) {
      if (error.message === 'rate_limited') return out(429, { code: 'rate_limited' }, { 'Retry-After': '60' })
      console.error(JSON.stringify({ rid, code: error.code }))
      return out(503, { code: 'service_unavailable' }, { 'Retry-After': '5' })
    }
    if (!data) return out(404, { code: 'not_found' })
    return out(200, data)
  } catch {
    return out(500, { code: 'server_error' })
  }
})

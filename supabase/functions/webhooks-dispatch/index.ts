// Envoi des webhooks Goblaire Pay aux marchands (étape 6 de docs/plan-systeme.md).
// Réveillée toutes les 10 s par pg_cron quand la file pgmq « webhooks » contient un envoi à faire.
// Sécurité (cahier-securite §3, §6) :
// - appel autorisé seulement avec le jeton interne (coffre Supabase), vérifié EN BASE par webhook_claim / webhook_result ;
// - signature : GP-Signature: t=<secondes>,v1=<HMAC-SHA256 hex de "{t}.{corps brut}"> (un v1 par secret valable :
//   pendant un renouvellement, le nouveau secret puis l'ancien) ;
// - SSRF : HTTPS seulement, nom résolu avant l'envoi, toute adresse privée, locale ou réservée refusée,
//   redirections jamais suivies, délai maximal par envoi, réponse du marchand ni lue ni gardée (seul le code HTTP compte) ;
// - aucun secret ni contenu d'événement dans les journaux.
import { createClient } from 'npm:@supabase/supabase-js@2'

const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
  auth: { persistSession: false, autoRefreshToken: false },
})
const BATCH = 25
const enc = new TextEncoder()

type Job = {
  delivery_id: string; msg_id: number; attempt: number; url: string; event_id: string; event_type: string
  payload: unknown; secrets: string[] | null; timeout_ms: number
}

async function hmacHex(secret: string, data: string): Promise<string> {
  const key = await crypto.subtle.importKey('raw', enc.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign'])
  const sig = new Uint8Array(await crypto.subtle.sign('HMAC', key, enc.encode(data)))
  return Array.from(sig, (b) => b.toString(16).padStart(2, '0')).join('')
}

// ───── Adresses interdites (IPv4 et IPv6 privées, locales, réservées, multicast…)
function ipv4Blocked(ip: string): boolean {
  const p = ip.split('.').map(Number)
  if (p.length !== 4 || p.some((n) => !Number.isInteger(n) || n < 0 || n > 255)) return true
  const [a, b] = p
  return a === 0 || a === 10 || a === 127 || a >= 224 ||
    (a === 100 && b >= 64 && b <= 127) || (a === 169 && b === 254) || (a === 172 && b >= 16 && b <= 31) ||
    (a === 192 && b === 168) || (a === 192 && b === 0) || (a === 198 && (b === 18 || b === 19)) ||
    (a === 192 && b === 88 && p[2] === 99) || (a === 198 && b === 51 && p[2] === 100) || (a === 203 && b === 0 && p[2] === 113)
}
function ipv6Blocked(ip: string): boolean {
  const s = ip.toLowerCase()
  if (s === '::' || s === '::1') return true
  const mapped = s.match(/^::ffff:(\d+\.\d+\.\d+\.\d+)$/)
  if (mapped) return ipv4Blocked(mapped[1])
  if (s.startsWith('::ffff:') || s.startsWith('64:ff9b:') || s.startsWith('2001:db8') || s.startsWith('2002:')) return true
  const first = parseInt(s.split(':')[0] || '0', 16)
  return (first & 0xfe00) === 0xfc00 /* fc00::/7 */ || (first & 0xffc0) === 0xfe80 /* fe80::/10 */ || (first & 0xff00) === 0xff00 /* multicast */
}

async function resolveAllowed(host: string): Promise<string | null> {
  const ips: string[] = []
  for (const type of ['A', 'AAAA'] as const) {
    try { ips.push(...(await Deno.resolveDns(host, type))) } catch { /* pas d'enregistrement de ce type */ }
  }
  if (ips.length === 0) return 'dns_unresolved'
  if (ips.some((ip) => (ip.includes(':') ? ipv6Blocked(ip) : ipv4Blocked(ip)))) return 'blocked_address'
  return null
}

async function deliver(job: Job): Promise<{ http: number | null; error: string | null; ms: number }> {
  const started = Date.now()
  const done = (http: number | null, error: string | null) => ({ http, error, ms: Date.now() - started })
  let u: URL
  try { u = new URL(job.url) } catch { return done(null, 'invalid_url') }
  if (u.protocol !== 'https:' || (u.port && u.port !== '443') || u.username || u.password) return done(null, 'invalid_url')
  if (!job.secrets?.length) return done(null, 'no_secret')
  const blocked = await resolveAllowed(u.hostname)
  if (blocked) return done(null, blocked)

  const body = JSON.stringify(job.payload)            // corps EXACT qui est signé puis envoyé
  const t = Math.floor(Date.now() / 1000)
  const sigs = await Promise.all(job.secrets.map((s) => hmacHex(s, `${t}.${body}`)))
  try {
    const res = await fetch(u, {
      method: 'POST',
      redirect: 'manual',
      signal: AbortSignal.timeout(job.timeout_ms),
      headers: {
        'Content-Type': 'application/json; charset=utf-8',
        'User-Agent': 'GoblairePay-Webhooks/1.0',
        'GP-Signature': `t=${t},` + sigs.map((v) => `v1=${v}`).join(','),
        'GP-Event-Id': job.event_id,
        'GP-Event-Type': job.event_type,
        'GP-Delivery-Attempt': String(job.attempt),
      },
      body,
    })
    await res.body?.cancel().catch(() => {})       // la réponse du marchand n'est jamais lue
    if (res.status >= 300 && res.status < 400) return done(res.status, 'redirect_not_followed')
    return done(res.status, res.status >= 200 && res.status < 300 ? null : 'http_error')
  } catch (e) {
    const name = (e as Error)?.name
    return done(null, name === 'TimeoutError' || name === 'AbortError' ? 'timeout' : 'network_error')
  }
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return new Response(null, { status: 405 })
  const token = req.headers.get('x-dispatch-token') ?? ''
  if (token.length !== 64) return new Response(null, { status: 401 })

  const { data, error } = await db.rpc('webhook_claim', { p_token: token, p_limit: BATCH })
  if (error) return new Response(null, { status: error.message === 'forbidden' ? 401 : 503 })
  const jobs = (data ?? []) as Job[]

  const results = await Promise.all(jobs.map(async (job) => {
    const r = await deliver(job)
    const { data: outcome, error: e } = await db.rpc('webhook_result', {
      p_token: token, p_delivery: job.delivery_id, p_msg: job.msg_id, p_url: job.url, p_http: r.http, p_error: r.error, p_ms: r.ms,
    })
    if (e) console.error(JSON.stringify({ at: 'webhook_result', delivery: job.delivery_id, code: e.code }))
    return outcome ?? 'error'
  }))
  const summary = results.reduce<Record<string, number>>((acc, k) => ({ ...acc, [k]: (acc[k] ?? 0) + 1 }), {})
  return new Response(JSON.stringify({ processed: jobs.length, ...summary }), { status: 200, headers: { 'Content-Type': 'application/json' } })
})

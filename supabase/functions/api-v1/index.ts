// API marchande Goblaire Pay : point d'entrée unique.
// Sécurité réseau (cahier-securite §2, §3, §6) :
// - authentification Basic « clé publique : clé privée », vérifiée en base (haché SHA-256) ;
// - limites de débit en base (par clé, et échecs par adresse IP : l'adresse vient de la passerelle Supabase,
//   qui remplace l'en-tête X-Forwarded-For envoyé par le client — vérifié par test le 30/11/2026) ;
// - méthodes, type de contenu et taille RÉELLE du corps contrôlés (pas seulement l'en-tête Content-Length) ;
// - délai maximal sur chaque appel à la base ; aucune erreur interne divulguée ;
// - pas de CORS (appels serveur à serveur), en-têtes de sécurité, identifiant de requête.
import { createClient } from 'npm:@supabase/supabase-js@2'

const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
  auth: { persistSession: false, autoRefreshToken: false },
})

const MAX_BODY = 1_000_000          // 1 Mo
const MAX_FILE = 11_534_336         // 11 Mo (doc développeur, réglage dispute_file_max_bytes)
const FILE_LINK_SECONDS = 900       // 15 minutes (doc développeur, réglage dispute_file_link_seconds)
const DB_TIMEOUT_MS = 8_000
const MAX_URL = 2_048
const METHODS = new Set(['GET', 'POST'])

const baseHeaders = {
  'Content-Type': 'application/json; charset=utf-8',
  'Cache-Control': 'no-store',
  'X-Content-Type-Options': 'nosniff',
  'X-Frame-Options': 'DENY',
  'Referrer-Policy': 'no-referrer',
  'Content-Security-Policy': "default-src 'none'; frame-ancestors 'none'",
  'Strict-Transport-Security': 'max-age=63072000; includeSubDomains',
}

function respond(requestId: string, status: number, body: unknown, extra: Record<string, string> = {}) {
  return new Response(JSON.stringify(body), { status, headers: { ...baseHeaders, 'X-Request-Id': requestId, ...extra } })
}
const fail = (rid: string, status: number, type: string, code: string, message: string, extra: Record<string, string> = {}) =>
  respond(rid, status, { status_code: status, type, code, message, request_id: rid }, extra)

// Lit le corps en s'arrêtant dès que la limite est dépassée (protège contre un corps énorme ou un Content-Length menteur).
async function readBytes(req: Request, max: number): Promise<Uint8Array | null> {
  if (!req.body) return new Uint8Array(0)
  const reader = req.body.getReader()
  const chunks: Uint8Array[] = []
  let size = 0
  for (;;) {
    const { done, value } = await reader.read()
    if (done) break
    size += value.byteLength
    if (size > max) { await reader.cancel(); return null }
    chunks.push(value)
  }
  const all = new Uint8Array(size); let o = 0
  for (const c of chunks) { all.set(c, o); o += c.byteLength }
  return all
}
async function readBody(req: Request): Promise<string | null> {
  const b = await readBytes(req, MAX_BODY)
  return b === null ? null : new TextDecoder('utf-8', { fatal: true }).decode(b)
}

// Contrôle du contenu (pas de l'extension ni de l'en-tête) : vrai PDF, sans contenu actif.
// Analyse antivirus : à brancher (aucun service choisi) ; en attendant, les PDF avec JavaScript, actions de lancement,
// fichiers joints, médias ou formulaires XFA sont refusés.
const ACTIVE_PDF = /\/(JavaScript|JS|Launch|EmbeddedFile|RichMedia|XFA|AA)\b/
function checkPdf(bytes: Uint8Array): string | null {
  if (bytes.length < 64) return 'file_too_small'
  const head = new TextDecoder('latin1').decode(bytes.subarray(0, 1024))
  if (!head.startsWith('%PDF-')) return 'not_a_pdf'
  const tail = new TextDecoder('latin1').decode(bytes.subarray(Math.max(0, bytes.length - 2048)))
  if (!tail.includes('%%EOF')) return 'not_a_pdf'
  if (ACTIVE_PDF.test(new TextDecoder('latin1').decode(bytes))) return 'pdf_active_content'
  return null
}

async function uploadFile(rid: string, req: Request, ctx: Ctx): Promise<Response> {
  if ((req.headers.get('content-type') ?? '').toLowerCase().split(';')[0].trim() !== 'application/pdf') {
    return fail(rid, 415, 'invalid_request', 'unsupported_media_type', 'Envoyez le PDF brut avec Content-Type: application/pdf.')
  }
  const bytes = await readBytes(req, MAX_FILE)
  if (bytes === null) return fail(rid, 413, 'invalid_request', 'body_too_large', 'Fichier trop volumineux (11 Mo maximum).')
  const bad = checkPdf(bytes)
  if (bad) return fail(rid, 400, 'invalid_request', bad, 'Fichier refusé : un PDF sans contenu actif est attendu.')
  const sha = Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', bytes)), (b) => b.toString(16).padStart(2, '0')).join('')
  return idempotent(rid, req, ctx, { sha256: sha, size: bytes.length }, async () => {
    const name = Array.from(crypto.getRandomValues(new Uint8Array(16)), (b) => b.toString(16).padStart(2, '0')).join('')
    const path = `m/${ctx.merchant_id}/${name}.pdf`     // nom aléatoire, jamais celui envoyé par le marchand
    const up = await db.storage.from('dispute-files').upload(path, bytes, { contentType: 'application/pdf', upsert: false })
    if (up.error) {
      console.error(JSON.stringify({ rid, at: 'storage_upload' }))
      return fail(rid, 503, 'server_error', 'service_unavailable', 'Stockage momentanément indisponible. Réessayez.', { 'Retry-After': '5' })
    }
    const { data, error } = await db.rpc('api_register_file', { p_key: ctx.key_id, p_path: path, p_size: bytes.length, p_sha256: sha }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
    if (error) { await db.storage.from('dispute-files').remove([path]); return dbError(rid, error) }
    return { status: 201, body: { ...(data as object), request_id: rid } }
  })
}

type Ctx = { merchant_id: string; environment: 'sandbox' | 'live'; key_id: string }

async function authenticate(rid: string, req: Request, ip: string | null): Promise<Ctx | Response> {
  const auth = req.headers.get('authorization') ?? ''
  if (!auth.startsWith('Basic ')) return fail(rid, 401, 'unauthorized', 'api-key-missing', 'Authentification Basic requise : clé publique et clé privée.')
  let decoded = ''
  try { decoded = atob(auth.slice(6).trim()) } catch { /* traité comme une clé invalide */ }
  const sep = decoded.indexOf(':')
  const publicKey = sep > 0 ? decoded.slice(0, sep) : decoded
  const secret = sep > 0 ? decoded.slice(sep + 1) : ''

  // Même une clé mal formée passe par la base : chaque échec compte dans la limite par adresse IP.
  const { data, error } = await db
    .rpc('api_authenticate', { p_public_key: publicKey.slice(0, 120), p_secret: secret.slice(0, 200), p_ip: ip })
    .abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
  if (error) {
    if (error.message === 'rate_limited') return fail(rid, 429, 'rate_limited', 'rate_limited', 'Trop de requêtes. Réessayez plus tard.', { 'Retry-After': '60' })
    if (error.message === 'merchant_not_allowed') return fail(rid, 403, 'forbidden', 'merchant_not_allowed', 'Ce compte marchand ne peut pas utiliser cet environnement.')
    console.error(JSON.stringify({ rid, at: 'api_authenticate', code: error.code }))
    return fail(rid, 503, 'server_error', 'service_unavailable', 'Service momentanément indisponible. Réessayez.', { 'Retry-After': '5' })
  }
  if (!data?.length) return fail(rid, 401, 'unauthorized', 'api-key-invalid', 'Clé API invalide ou révoquée.')
  return data[0] as Ctx
}

async function handle(rid: string, req: Request): Promise<Response> {
  if (req.url.length > MAX_URL) return fail(rid, 414, 'invalid_request', 'uri_too_long', 'Adresse trop longue.')
  if (!METHODS.has(req.method)) return fail(rid, 405, 'invalid_request', 'method_not_allowed', 'Méthode non autorisée.', { Allow: 'GET, POST' })

  const url = new URL(req.url)
  const path = url.pathname.replace(/^\/(functions\/v1\/)?api-v1/, '') || '/'
  const ip = (req.headers.get('x-forwarded-for') ?? '').split(',')[0].trim() || null

  const isFileUpload = req.method === 'POST' && path === '/v1/files'
  if (Number(req.headers.get('content-length') ?? 0) > (isFileUpload ? MAX_FILE : MAX_BODY)) return fail(rid, 413, 'invalid_request', 'body_too_large', 'Corps de requête trop volumineux.')

  const ctx = await authenticate(rid, req, ip)
  if (ctx instanceof Response) return ctx

  // POST /v1/files : preuve de litige en PDF (11 Mo maximum), envoyée brute avec Content-Type: application/pdf.
  if (isFileUpload) return uploadFile(rid, req, ctx)

  // Corps : uniquement du JSON, taille réelle limitée, UTF-8 valide.
  let body: unknown = null
  if (req.method === 'POST') {
    if (!(req.headers.get('content-type') ?? '').toLowerCase().startsWith('application/json')) {
      return fail(rid, 415, 'invalid_request', 'unsupported_media_type', 'Le corps doit être du JSON (Content-Type: application/json).')
    }
    let raw: string | null
    try { raw = await readBody(req) } catch { return fail(rid, 400, 'invalid_request', 'invalid_body', 'Corps illisible (UTF-8 attendu).') }
    if (raw === null) return fail(rid, 413, 'invalid_request', 'body_too_large', 'Corps de requête trop volumineux.')
    try { body = raw ? JSON.parse(raw) : {} } catch { return fail(rid, 400, 'invalid_request', 'invalid_json', 'JSON invalide.') }
    if (typeof body !== 'object' || body === null || Array.isArray(body)) return fail(rid, 400, 'invalid_request', 'invalid_json', 'Un objet JSON est attendu.')
  }

  // ───── Routes
  if (req.method === 'GET' && path === '/v1/ping') {
    return respond(rid, 200, { object: 'ping', merchant_id: ctx.merchant_id, environment: ctx.environment, livemode: ctx.environment === 'live', request_id: rid })
  }

  // POST /v1/checkouts et POST /v1/checkout-links : créer un paiement (lien WhatsApp ou QR en option).
  if (req.method === 'POST' && (path === '/v1/checkouts' || path === '/v1/checkout-links')) {
    const input = body as Record<string, unknown>
    if (path === '/v1/checkout-links' && !input.channel) input.channel = 'none'
    return idempotent(rid, req, ctx, input, async () => {
      const { data, error } = await db.rpc('api_create_checkout', { p_key: ctx.key_id, p_body: input }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
      if (error) return dbError(rid, error)
      const out = data as Record<string, unknown>
      if (out._whatsapp_to) out.whatsapp_url = `https://wa.me/${out._whatsapp_to}?text=${encodeURIComponent(String(out._whatsapp_text))}`
      delete out._whatsapp_to; delete out._whatsapp_text
      return { status: 201, body: { ...out, request_id: rid } }
    })
  }

  // GET /v1/checkouts/{id}
  const m = path.match(/^\/v1\/checkouts\/([0-9a-f-]{36})$/)
  if (req.method === 'GET' && m) {
    const { data, error } = await db.rpc('api_get_checkout', { p_key: ctx.key_id, p_checkout: m[1] }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
    if (error) return dbError(rid, error)
    if (!data) return fail(rid, 404, 'not_found', 'checkout_not_found', 'Paiement introuvable.')
    return respond(rid, 200, { ...(data as object), request_id: rid })
  }
  // POST /v1/transactions : autoriser un paiement confirmé (checkout_token).
  if (req.method === 'POST' && path === '/v1/transactions') {
    return idempotent(rid, req, ctx, body, async () => {
      const { data, error } = await db.rpc('api_authorize', { p_key: ctx.key_id, p_body: body }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
      if (error) return dbError(rid, error)
      return { status: 201, body: { ...(data as object), request_id: rid } }
    })
  }

  // GET /v1/transactions/{id} : relit d'abord chez pawaPay les demandes de paiement en attente.
  const tx = path.match(/^\/v1\/transactions\/([0-9a-f-]{36})(\/collect|\/void|\/refund)?$/)
  if (req.method === 'GET' && tx && !tx[2]) {
    // D'abord vérifier que la transaction appartient à ce marchand, ensuite seulement relire chez pawaPay.
    const first = await db.rpc('api_get_transaction', { p_key: ctx.key_id, p_transaction: tx[1] }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
    if (first.error) return dbError(rid, first.error)
    if (!first.data) return fail(rid, 404, 'not_found', 'transaction_not_found', 'Transaction introuvable.')
    await refreshPending(tx[1])
    const { data, error } = await db.rpc('api_get_transaction', { p_key: ctx.key_id, p_transaction: tx[1] }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
    if (error) return dbError(rid, error)
    return respond(rid, 200, { ...(data as object), request_id: rid })
  }

  // POST /v1/transactions/{id}/void : annuler les échéances non payées (ce qui est encaissé n'est pas remboursé automatiquement).
  if (req.method === 'POST' && tx && tx[2] === '/void') {
    return idempotent(rid, req, ctx, body, async () => {
      const { data, error } = await db.rpc('api_void', { p_key: ctx.key_id, p_transaction: tx[1] }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
      if (error) return dbError(rid, error)
      return { status: 200, body: { ...(data as object), request_id: rid } }
    })
  }

  // POST /v1/transactions/{id}/refund {amount?} : rembourser tout ou partie de ce qui a été encaissé, via pawaPay.
  if (req.method === 'POST' && tx && tx[2] === '/refund') {
    return idempotent(rid, req, ctx, body, async () => {
      const a = (body as Record<string, unknown>).amount
      if (a !== undefined && !(Number.isInteger(a) && (a as number) > 0)) return fail(rid, 400, 'invalid_field', 'invalid_field', 'Champ invalide : amount (entier en centimes).')
      const { data, error } = await db.rpc('refund_prepare', { p_key: ctx.key_id, p_transaction: tx[1], p_amount: a ?? null }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
      if (error) return dbError(rid, error)
      const prep = data as { environment: 'sandbox' | 'live'; amount: number; requests: { refundId: string }[] }
      for (const r of prep.requests) {
        const res = await pawapay(prep.environment, 'POST', '/v2/refunds', r)
        if (res.data?.status) await db.rpc('refund_sent', { p_refund: r.refundId, p_status: res.data.status, p_payload: res.data })
      }
      return { status: 202, body: { object: 'refund', transaction_id: tx[1], amount: prep.amount, refunds: prep.requests.map((r) => r.refundId), status: 'pending', message: 'Remboursement envoyé à l’opérateur ; aucune action du client n’est nécessaire.', request_id: rid } }
    })
  }

  // POST /v1/transactions/{id}/collect : demande de paiement Mobile Money de la prochaine échéance, sur le téléphone du client.
  if (req.method === 'POST' && tx && tx[2] === '/collect') {
    return idempotent(rid, req, ctx, body, async () => {
      const provider = (body as Record<string, unknown>).provider
      const { data, error } = await db.rpc('collect_prepare', { p_key: ctx.key_id, p_transaction: tx[1], p_mmo: typeof provider === 'string' ? provider : '' }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
      if (error) return dbError(rid, error)
      const prep = data as { deposit_id: string; environment: 'sandbox' | 'live'; seq: number; request: unknown }
      const res = await pawapay(prep.environment, 'POST', '/v2/deposits', prep.request)
      // Réponse illisible ou injoignable : la demande reste « initiated » et sera relue ; jamais de double envoi.
      if (res.data?.status) await db.rpc('collect_sent', { p_deposit: prep.deposit_id, p_status: res.data.status, p_payload: res.data })
      if (res.data?.status === 'REJECTED') {
        return { status: 402, body: { status_code: 402, type: 'payment_failed', code: 'payment_rejected', provider_code: res.data?.failureReason?.failureCode ?? null, message: 'Demande de paiement refusée par l’opérateur.', request_id: rid } }
      }
      return { status: 202, body: { object: 'collection', transaction_id: tx[1], installment: prep.seq, deposit_id: prep.deposit_id, status: 'pending', message: 'Demande envoyée sur le téléphone du client : il valide avec son code Mobile Money.', request_id: rid } }
    })
  }
  // GET /v1/settlements/events et /v1/settlements/daily : mouvements d'argent et résumé par jour (lecture seule).
  if (req.method === 'GET' && (path === '/v1/settlements/events' || path === '/v1/settlements/daily')) {
    const q = url.searchParams
    const day = (k: string) => { const v = q.get(k); return v === null ? null : /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v)) ? v : undefined }
    const from = day('from'), to = day('to')
    if (from === undefined) return fail(rid, 400, 'invalid_field', 'invalid_field', 'Champ invalide : from (AAAA-MM-JJ).')
    if (to === undefined) return fail(rid, 400, 'invalid_field', 'invalid_field', 'Champ invalide : to (AAAA-MM-JJ).')
    if (path === '/v1/settlements/daily') {
      const { data, error } = await db.rpc('api_settlement_daily', { p_key: ctx.key_id, p_from: from, p_to: to }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
      if (error) return dbError(rid, error)
      return respond(rid, 200, { ...(data as object), request_id: rid })
    }
    const lim = q.get('limit') === null ? 50 : Number(q.get('limit'))
    if (!Number.isInteger(lim) || lim < 1 || lim > 100) return fail(rid, 400, 'invalid_field', 'invalid_field', 'Champ invalide : limit (1 à 100).')
    // Curseur opaque : base64url de {at, id} renvoyé par la page précédente.
    let after: { at: string; id: string } | null = null
    const np = q.get('next_page')
    if (np !== null) {
      try {
        after = JSON.parse(atob(np.replace(/-/g, '+').replace(/_/g, '/')))
        if (typeof after?.at !== 'string' || typeof after?.id !== 'string' || isNaN(Date.parse(after.at)) || after.id.length > 60) throw 0
      } catch { return fail(rid, 400, 'invalid_field', 'invalid_field', 'Champ invalide : next_page.') }
    }
    const { data, error } = await db.rpc('api_settlement_events', { p_key: ctx.key_id, p_from: from, p_to: to, p_limit: lim,
      p_after_at: after?.at ?? null, p_after_id: after?.id ?? null }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
    if (error) return dbError(rid, error)
    const out = data as { _next?: { at: string; id: string } } & Record<string, unknown>
    const next = out._next ? btoa(JSON.stringify(out._next)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '') : null
    delete out._next
    return respond(rid, 200, { ...out, next_page: next, request_id: rid })
  }
  // GET /v1/files/{id} : lien de téléchargement signé, valable 15 minutes (fichiers de ce marchand seulement).
  const fm = path.match(/^\/v1\/files\/([0-9a-f-]{36})$/)
  if (req.method === 'GET' && fm) {
    const { data: p, error } = await db.rpc('api_file_path', { p_key: ctx.key_id, p_file: fm[1] }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
    if (error) return dbError(rid, error)
    if (!p) return fail(rid, 404, 'not_found', 'file_not_found', 'Fichier introuvable.')
    const s = await db.storage.from('dispute-files').createSignedUrl(p as string, FILE_LINK_SECONDS)
    if (s.error || !s.data?.signedUrl) return fail(rid, 503, 'server_error', 'service_unavailable', 'Stockage momentanément indisponible.', { 'Retry-After': '5' })
    return respond(rid, 200, { object: 'file_link', id: fm[1], url: s.data.signedUrl, expires_in: FILE_LINK_SECONDS, request_id: rid })
  }

  // Litiges : GET /v1/disputes, GET /v1/disputes/{id}, POST /v1/disputes/{id}/evidence, POST /v1/disputes/{id}/accept.
  if (req.method === 'GET' && path === '/v1/disputes') {
    const st = url.searchParams.get('status'); const lim = url.searchParams.get('limit') === null ? 50 : Number(url.searchParams.get('limit'))
    if (!Number.isInteger(lim) || lim < 1 || lim > 100) return fail(rid, 400, 'invalid_field', 'invalid_field', 'Champ invalide : limit (1 à 100).')
    const { data, error } = await db.rpc('api_list_disputes', { p_key: ctx.key_id, p_status: st, p_limit: lim }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
    if (error) return dbError(rid, error)
    return respond(rid, 200, { ...(data as object), request_id: rid })
  }
  const dm = path.match(/^\/v1\/disputes\/([0-9a-f-]{36})(\/evidence|\/accept)?$/)
  if (req.method === 'GET' && dm && !dm[2]) {
    const { data, error } = await db.rpc('api_get_dispute', { p_key: ctx.key_id, p_dispute: dm[1] }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
    if (error) return dbError(rid, error)
    if (!data) return fail(rid, 404, 'not_found', 'dispute_not_found', 'Litige introuvable.')
    return respond(rid, 200, { ...(data as object), request_id: rid })
  }
  if (req.method === 'POST' && dm && dm[2]) {
    return idempotent(rid, req, ctx, body, async () => {
      const { data, error } = dm[2] === '/evidence'
        ? await db.rpc('api_dispute_evidence', { p_key: ctx.key_id, p_dispute: dm[1], p_body: body }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
        : await db.rpc('api_dispute_accept', { p_key: ctx.key_id, p_dispute: dm[1] }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
      if (error) return dbError(rid, error)
      return { status: 200, body: { ...(data as object), request_id: rid } }
    })
  }
  return fail(rid, 404, 'not_found', 'route_not_found', 'Point d’accès inconnu.')
}

// ───── pawaPay (jeton lu dans le coffre Supabase ; jamais renvoyé ni journalisé)
async function pawapay(env: 'sandbox' | 'live', method: 'GET' | 'POST', path: string, payload?: unknown): Promise<{ http: number; data: any }> {
  const { data: cfg } = await db.rpc('pawapay_config', { p_env: env })
  if (!cfg?.token) return { http: 0, data: null }
  try {
    const res = await fetch(cfg.base + path, {
      method, headers: { Authorization: `Bearer ${cfg.token}`, 'Content-Type': 'application/json' },
      body: payload ? JSON.stringify(payload) : undefined, signal: AbortSignal.timeout(15_000),
    })
    return { http: res.status, data: await res.json().catch(() => null) }
  } catch {
    return { http: 0, data: null }
  }
}

// Seule porte du crédit : relecture chez pawaPay, puis règlement atomique en base (montant et devise vérifiés).
async function refreshPending(transactionId: string) {
  const { data: refunds } = await db.rpc('pending_refunds', { p_transaction: transactionId })
  for (const r of (refunds ?? []) as { refund_id: string; environment: 'sandbox' | 'live' }[]) {
    const x = await pawapay(r.environment, 'GET', `/v2/refunds/${r.refund_id}`)
    const d = x.data?.status === 'FOUND' ? x.data?.data : null
    if (d && typeof d.status === 'string') await db.rpc('refund_settle', { p_refund: r.refund_id, p_status: d.status, p_data: d })
  }
  const { data } = await db.rpc('pending_deposits', { p_transaction: transactionId })
  for (const d of (data ?? []) as { deposit_id: string; environment: 'sandbox' | 'live' }[]) {
    const r = await pawapay(d.environment, 'GET', `/v2/deposits/${d.deposit_id}`)
    if (r.data?.status === 'FOUND' && typeof r.data?.data?.status === 'string') {
      await db.rpc('collect_settle', { p_deposit: d.deposit_id, p_status: r.data.data.status, p_data: r.data.data })
    }
  }
}

// Erreurs de la base → format de l'API. Les erreurs de validation (classe 22) deviennent des 400 avec le champ en cause.
function dbError(rid: string, error: { code?: string; message: string }): Response {
  if (error.code?.startsWith('22')) {
    const [code, field] = error.message.split(':')
    if (code === 'channel_unavailable') return fail(rid, 400, 'invalid_request', 'channel_unavailable', 'Envoi par SMS ou e-mail pas encore disponible : utilisez "whatsapp", "qr" ou "none".')
    const r = fail(rid, 400, 'invalid_field', code === 'invalid_field' ? 'invalid_field' : 'invalid_value', field ? `Champ invalide : ${field}.` : 'Valeur invalide.')
    return field ? new Response(JSON.stringify({ status_code: 400, type: 'invalid_field', code: 'invalid_field', field, message: `Champ invalide : ${field}.`, request_id: rid }), { status: 400, headers: r.headers }) : r
  }
  if (error.code === 'P0002') return fail(rid, 404, 'not_found', error.message, 'Introuvable.')
  // Action interdite dans l'état actuel (ex. transaction_disputed : litige ouvert, doc développeur « Erreurs »).
  if (error.code === '42501' && /^[a-z_]{3,40}$/.test(error.message)) return fail(rid, 403, 'forbidden', error.message, 'Action interdite.')
  if (error.code === 'P0001') {
    if (error.message === 'rate_limited') return fail(rid, 429, 'rate_limited', 'rate_limited', 'Trop de demandes. Réessayez plus tard.', { 'Retry-After': '60' })
    return fail(rid, 409, 'invalid_request', error.message, 'Action impossible dans l’état actuel.')
  }
  console.error(JSON.stringify({ rid, at: 'db', code: error.code }))
  return fail(rid, 503, 'server_error', 'service_unavailable', 'Service momentanément indisponible. Réessayez avec la même clé d’idempotence.', { 'Retry-After': '5' })
}

// Idempotence : même clé + même requête = même réponse ; même clé + autre requête = refus ; requête en cours = 409.
async function idempotent(rid: string, req: Request, ctx: Ctx, input: unknown,
  run: () => Promise<Response | { status: number; body: unknown }>): Promise<Response> {
  const key = req.headers.get('idempotency-key')
  if (!key) {
    const r = await run()
    return r instanceof Response ? r : respond(rid, r.status, r.body)
  }
  const hash = Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(new URL(req.url).pathname + JSON.stringify(input)))))
    .map((b) => b.toString(16).padStart(2, '0')).join('')
  const { data, error } = await db.rpc('api_idem_begin', { p_key: ctx.key_id, p_idem: key, p_request_hash: hash }).abortSignal(AbortSignal.timeout(DB_TIMEOUT_MS))
  if (error) return dbError(rid, error)
  const st = (data as { state: string; status?: number; body?: unknown })
  if (st.state === 'invalid') return fail(rid, 400, 'invalid_request', 'invalid_idempotency_key', 'Idempotency-Key : 8 à 255 caractères.')
  if (st.state === 'mismatch') return fail(rid, 403, 'forbidden', 'idempotency_key_reused', 'Cette clé d’idempotence a déjà servi pour une autre requête.')
  if (st.state === 'in_progress') return fail(rid, 409, 'conflict', 'request_in_progress', 'Une requête avec cette clé est en cours.')
  if (st.state === 'replay') return respond(rid, st.status!, st.body, { 'Idempotent-Replayed': 'true' })
  const r = await run()
  const status = r instanceof Response ? r.status : r.status
  const out = r instanceof Response ? await r.clone().json() : r.body
  await db.rpc('api_idem_finish', { p_key: ctx.key_id, p_idem: key, p_status: status, p_body: out })
  return r instanceof Response ? r : respond(rid, status, out)
}

Deno.serve(async (req) => {
  const rid = crypto.randomUUID()
  try {
    return await handle(rid, req)
  } catch (e) {
    // Jamais de détail interne vers l'extérieur ; trace côté serveur avec l'identifiant de requête.
    console.error(JSON.stringify({ rid, at: 'unhandled', error: String((e as Error)?.name ?? 'Error') }))
    return fail(rid, 500, 'server_error', 'server_error', 'Erreur interne. Réessayez avec la même clé d’idempotence.')
  }
})

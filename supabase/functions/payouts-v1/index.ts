// Versements aux marchands et rapprochement avec pawaPay (étape 9 de docs/plan-systeme.md).
// Appelée uniquement par pg_cron avec le jeton interne du coffre (vérifié EN BASE à chaque appel) :
// - { "action": "tick" }      : envoie les versements validés (POST /v2/payouts, payoutId = identifiant du versement,
//                               rejouable sans doublon), puis relit ceux en cours (GET /v2/payouts/{id}) ;
//                               le grand livre n'est écrit qu'après relecture COMPLETED avec montant et devise identiques ;
// - { "action": "reconcile" } : relit chez pawaPay chaque opération finale récente et compare au grand livre ;
//                               tout écart ouvre un incident qui bloque les versements concernés.
// Le jeton pawaPay est lu dans le coffre Supabase ; il n'est jamais renvoyé ni journalisé.
import { createClient } from 'npm:@supabase/supabase-js@2'

const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
  auth: { persistSession: false, autoRefreshToken: false },
})
type Env = 'sandbox' | 'live'
const cfgCache = new Map<Env, { base: string; token: string } | null>()

async function pawapay(env: Env, method: 'GET' | 'POST', path: string, payload?: unknown): Promise<{ http: number; data: any }> {
  if (!cfgCache.has(env)) {
    const { data } = await db.rpc('pawapay_config', { p_env: env })
    cfgCache.set(env, data?.token ? { base: data.base, token: data.token } : null)
  }
  const cfg = cfgCache.get(env)
  if (!cfg) return { http: 0, data: null }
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

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
const PATHS: Record<string, string> = { deposit: '/v2/deposits/', refund: '/v2/refunds/', payout: '/v2/payouts/' }

async function tick(token: string) {
  const { data, error } = await db.rpc('payouts_claim', { p_token: token })
  if (error) throw new Error(error.message)
  const out: Record<string, number> = {}
  const count = (k: string) => { out[k] = (out[k] ?? 0) + 1 }
  for (const s of (data.send ?? []) as { payout_id: string; environment: Env; request: unknown }[]) {
    const r = await pawapay(s.environment, 'POST', '/v2/payouts', s.request)
    // Réponse illisible ou injoignable : le versement reste « sending » et sera renvoyé avec le même payoutId.
    if (typeof r.data?.status === 'string') {
      const { data: st } = await db.rpc('payout_sent', { p_token: token, p_payout: s.payout_id, p_status: r.data.status, p_payload: r.data })
      count('sent_' + st)
    } else count('send_unreachable')
  }
  for (const c of (data.check ?? []) as { payout_id: string; environment: Env }[]) {
    if (!UUID.test(c.payout_id)) continue
    const r = await pawapay(c.environment, 'GET', `/v2/payouts/${c.payout_id}`)
    const found = r.data?.status
    if (found !== 'FOUND' && found !== 'NOT_FOUND') { count('check_unreachable'); continue }
    const { data: st } = await db.rpc('payout_settle', { p_token: token, p_payout: c.payout_id, p_found: found, p_data: r.data?.data ?? null })
    count('check_' + st)
  }
  // Remboursements décidés dans un litige : enregistrés en base, envoyés ici (refundId rejouable sans doublon).
  // Leur règlement passe ensuite par la relecture habituelle (pawapay-callback, chaque minute).
  const { data: refunds, error: e3 } = await db.rpc('refunds_claim', { p_token: token })
  if (e3) throw new Error(e3.message)
  for (const r of (refunds ?? []) as { refund_id: string; environment: Env; request: unknown }[]) {
    const res = await pawapay(r.environment, 'POST', '/v2/refunds', r.request)
    if (typeof res.data?.status === 'string') {
      await db.rpc('refund_sent_internal', { p_token: token, p_refund: r.refund_id, p_status: res.data.status, p_payload: res.data })
      count('refund_' + String(res.data.status).toLowerCase())
    } else count('refund_unreachable')
  }
  return out
}

async function reconcile(token: string) {
  const { data, error } = await db.rpc('reconcile_start', { p_token: token })
  if (error) throw new Error(error.message)
  const runId = data.run_id as string
  let failures = 0
  const out: Record<string, number> = {}
  for (const op of (data.operations ?? []) as { kind: string; id: string; environment: Env }[]) {
    if (!PATHS[op.kind] || !UUID.test(op.id)) continue
    const r = await pawapay(op.environment, 'GET', PATHS[op.kind] + op.id)
    const found = r.data?.status
    if (found !== 'FOUND' && found !== 'NOT_FOUND') { failures++; continue }   // pawaPay injoignable : passage incomplet
    const { data: st } = await db.rpc('reconcile_check_op', {
      p_token: token, p_run: runId, p_kind: op.kind, p_id: op.id, p_found: found, p_data: r.data?.data ?? null,
    })
    out[st] = (out[st] ?? 0) + 1
  }
  const { data: run, error: e2 } = await db.rpc('reconcile_finish', { p_token: token, p_run: runId, p_fetch_failures: failures })
  if (e2) throw new Error(e2.message)
  return { ...out, run }
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return new Response(null, { status: 405 })
  const token = req.headers.get('x-dispatch-token') ?? ''
  if (token.length !== 64) return new Response(null, { status: 401 })
  let action = ''
  try { action = (await req.json())?.action ?? '' } catch { return new Response(null, { status: 400 }) }
  try {
    const result = action === 'tick' ? await tick(token) : action === 'reconcile' ? await reconcile(token) : null
    if (!result) return new Response(null, { status: 400 })
    return new Response(JSON.stringify(result), { status: 200, headers: { 'Content-Type': 'application/json' } })
  } catch (e) {
    const msg = String((e as Error)?.message ?? '')
    if (msg === 'forbidden') return new Response(null, { status: 401 })
    console.error(JSON.stringify({ at: action, error: msg.slice(0, 80) }))
    return new Response(null, { status: 503 })
  }
})

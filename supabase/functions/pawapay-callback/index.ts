// Rappel (callback) des dépôts pawaPay — adresse à poser dans le tableau de bord pawaPay du compte Goblaire Pay :
//   https://pndadmwzujhbaqhfvdmf.supabase.co/functions/v1/pawapay-callback
// Ce message ne crédite RIEN par lui-même : on en extrait seulement le depositId, puis on RELIT le dépôt chez pawaPay
// (GET /v2/deposits/{id}) et on règle en base (statut COMPLETED, montant et devise identiques, sans double crédit).
// Un faux rappel ne peut donc rien accorder : au pire il déclenche une relecture de plus (même principe que le projet meet).
// La même fonction sert à la relecture automatique planifiée (pg_cron) des demandes restées en attente.
// pawaPay réessaie tant qu'il ne reçoit pas 200 : 200 si traité ou sans objet, 500 si une nouvelle tentative a du sens.
import { createClient } from 'npm:@supabase/supabase-js@2'

const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
  auth: { persistSession: false, autoRefreshToken: false },
})
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
const ok = () => new Response(null, { status: 200 })
const retry = () => new Response(null, { status: 500 })

Deno.serve(async (req) => {
  if (req.method !== 'POST') return new Response(null, { status: 405 })
  if (Number(req.headers.get('content-length') ?? 0) > 20_000) return new Response(null, { status: 413 })
  let depositId = '', refundId = ''
  try {
    const body = await req.json()
    depositId = typeof body?.depositId === 'string' ? body.depositId : ''
    refundId = typeof body?.refundId === 'string' ? body.refundId : ''
  } catch { return ok() }
  if (refundId && UUID.test(refundId)) return handleRefund(refundId, req)
  if (!UUID.test(depositId)) return ok()

  const ip = (req.headers.get('x-forwarded-for') ?? '').split(',')[0].trim() || null
  // Demande connue et encore en attente ? (sinon rien à faire). Limite par adresse IP contre les envois en masse.
  const { data: env, error } = await db.rpc('pawapay_pending_env', { p_deposit: depositId, p_ip: ip })
  if (error) return error.message === 'rate_limited' ? new Response(null, { status: 429 }) : retry()
  if (!env) return ok()

  const { data: cfg } = await db.rpc('pawapay_config', { p_env: env })
  if (!cfg?.token) return retry()
  try {
    const res = await fetch(`${cfg.base}/v2/deposits/${depositId}`, {
      headers: { Authorization: `Bearer ${cfg.token}` }, signal: AbortSignal.timeout(15_000),
    })
    const body = await res.json().catch(() => null)
    if (body?.status !== 'FOUND' || typeof body?.data?.status !== 'string') return retry()
    const { data: result, error: e2 } = await db.rpc('collect_settle', { p_deposit: depositId, p_status: body.data.status, p_data: body.data })
    if (e2) return retry()
    return result === 'pending' ? retry() : ok()
  } catch {
    return retry()
  }
})

// Remboursement : même principe, relecture de GET /v2/refunds/{id} avant toute écriture.
async function handleRefund(refundId: string, req: Request): Promise<Response> {
  const ip = (req.headers.get('x-forwarded-for') ?? '').split(',')[0].trim() || null
  const { data: env, error } = await db.rpc('pawapay_pending_refund_env', { p_refund: refundId, p_ip: ip })
  if (error) return error.message === 'rate_limited' ? new Response(null, { status: 429 }) : retry()
  if (!env) return ok()
  const { data: cfg } = await db.rpc('pawapay_config', { p_env: env })
  if (!cfg?.token) return retry()
  try {
    const res = await fetch(`${cfg.base}/v2/refunds/${refundId}`, { headers: { Authorization: `Bearer ${cfg.token}` }, signal: AbortSignal.timeout(15_000) })
    const body = await res.json().catch(() => null)
    if (body?.status !== 'FOUND' || typeof body?.data?.status !== 'string') return retry()
    const { data: result, error: e2 } = await db.rpc('refund_settle', { p_refund: refundId, p_status: body.data.status, p_data: body.data })
    if (e2) return retry()
    return result === 'pending' ? retry() : ok()
  } catch {
    return retry()
  }
}

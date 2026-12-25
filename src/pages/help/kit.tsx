import { useEffect, useMemo, useRef, useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { ChevronRight, CircleDollarSign, Info, Lock, ReceiptText, Search, ShieldCheck, Smartphone } from 'lucide-react'
import { articleBySlug, articles, searchArticles, type Topic } from '../../help/content'

export const topicIcon: Record<Topic['icon'], typeof Info> = {
  info: Info, wallet: Lock, refund: ReceiptText, shield: ShieldCheck, plan: CircleDollarSign, phone: Smartphone,
}

/* Dark hero block with rounded bottom corners, used by every help page. */
export function HelpHero({ children, tall = false }: { children: React.ReactNode; tall?: boolean }) {
  return (
    <section className={`relative z-10 rounded-b-[28px] bg-night px-5 text-center text-white ${tall ? 'pb-24 pt-[160px]' : 'pb-16 pt-[130px]'}`}>
      {/* Glows clipped in their own layer so the search suggestions can overflow the hero. */}
      <div aria-hidden className="pointer-events-none absolute inset-0 overflow-hidden rounded-b-[28px]">
        <span className="glow -bottom-40 -left-20 h-[420px] w-[620px] bg-sun/35" />
        <span className="glow -bottom-40 right-0 h-[380px] w-[520px] bg-[#7A3CFF]/30" />
      </div>
      <div className="relative">{children}</div>
    </section>
  )
}

/* Search box with live suggestions (top articles when empty). */
export function HelpSearch({ autoFocus = false }: { autoFocus?: boolean }) {
  const [q, setQ] = useState('')
  const [open, setOpen] = useState(false)
  const [active, setActive] = useState(0)
  const nav = useNavigate()
  const box = useRef<HTMLDivElement>(null)
  const results = useMemo(() => (q.trim() ? searchArticles(q).slice(0, 6) : articles.filter((a) => ['demande-refusee', 'identite-non-verifiee', 'demander-un-plan', 'verification-admissibilite', 'prelevement-automatique'].includes(a.slug))), [q])
  useEffect(() => setActive(0), [q])
  useEffect(() => {
    const close = (e: MouseEvent) => { if (!box.current?.contains(e.target as Node)) setOpen(false) }
    document.addEventListener('mousedown', close)
    return () => document.removeEventListener('mousedown', close)
  }, [])

  return (
    <div ref={box} id="recherche" className="relative mx-auto mt-8 max-w-[560px] scroll-mt-40 text-left">
      <form onSubmit={(e) => { e.preventDefault(); const r = results[active]; if (r) nav(`/aide/article/${r.slug}`) }}
        className="flex items-center gap-3 rounded-full bg-white px-5 py-3.5 text-ink shadow-[0_10px_40px_rgba(0,0,0,.25)]">
        <Search className="size-5 text-muted" />
        <input value={q} autoFocus={autoFocus} onChange={(e) => { setQ(e.target.value); setOpen(true) }} onFocus={() => setOpen(true)}
          onKeyDown={(e) => {
            if (e.key === 'ArrowDown') { e.preventDefault(); setActive((a) => Math.min(a + 1, results.length - 1)) }
            if (e.key === 'ArrowUp') { e.preventDefault(); setActive((a) => Math.max(a - 1, 0)) }
            if (e.key === 'Escape') setOpen(false)
          }}
          placeholder="Tapez votre problème ou votre question ici" aria-label="Rechercher dans le centre d’aide"
          className="w-full bg-transparent text-[16px] outline-none placeholder:text-muted" />
      </form>
      {open && (
        <div className="anim-fade absolute inset-x-0 top-[calc(100%+8px)] z-20 overflow-hidden rounded-2xl border border-line bg-white py-2 text-ink shadow-2xl">
          <div className="px-5 py-2 text-[14px] font-medium">{q.trim() ? (results.length ? 'Résultats' : 'Aucun résultat') : 'Articles populaires'}</div>
          {results.map((a, i) => (
            <Link key={a.slug} to={`/aide/article/${a.slug}`} onMouseEnter={() => setActive(i)}
              className={`block px-5 py-2.5 text-[15px] ${i === active ? 'bg-paper' : ''}`}>
              {a.title}<span className="ml-2 text-[13px] text-muted">{a.tag}</span>
            </Link>
          ))}
          {q.trim() && !results.length && (
            <p className="px-5 pb-3 text-[15px] text-muted">Essayez d’autres mots, ou <Link to="/aide/nous-joindre" className="text-sun underline">contactez-nous</Link>.</p>
          )}
        </div>
      )}
    </div>
  )
}

export function ArticleLink({ slug }: { slug: string }) {
  const a = articleBySlug(slug)
  if (!a) return null
  return (
    <Link to={`/aide/article/${slug}`} className="group flex items-center justify-between gap-4 rounded-2xl border border-line bg-white px-5 py-4 text-[15px] shadow-[0_2px_10px_rgba(16,18,40,.04)] transition hover:border-sun/40 hover:shadow-[0_6px_24px_rgba(16,18,40,.08)]">
      {a.title}<ChevronRight className="size-4 shrink-0 text-muted transition group-hover:translate-x-0.5 group-hover:text-sun" />
    </Link>
  )
}

export function Breadcrumb({ items }: { items: [string, string?][] }) {
  return (
    <nav aria-label="Fil d’Ariane" className="flex flex-wrap items-center gap-2 text-[14px] text-muted">
      {items.map(([label, to], i) => (
        <span key={label} className="flex items-center gap-2">
          {i > 0 && <ChevronRight className="size-3.5" />}
          {to ? <Link to={to} className="hover:text-ink">{label}</Link> : <span className="text-ink">{label}</span>}
        </span>
      ))}
    </nav>
  )
}

export function NeedHelp() {
  return (
    <section className="px-5 py-20">
      <div className="mx-auto max-w-[1100px] rounded-[28px] bg-gradient-to-b from-tint/60 to-paper px-6 py-16 text-center shadow-[0_10px_40px_rgba(242,107,29,.08)]">
        <h2 className="font-display text-[30px] font-medium tracking-[-0.02em]">Besoin d’aide ?</h2>
        <p className="mt-2 text-[16px] text-muted">Obtenez une aide rapide et personnalisée.</p>
        <Link to="/aide/nous-joindre" className="btn-dark mt-6 !py-3 !text-[15px]">Obtenez de l’aide</Link>
      </div>
    </section>
  )
}

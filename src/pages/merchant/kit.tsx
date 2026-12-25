import { useEffect, useMemo, useRef, useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { ArrowRight, BarChart3, BookOpen, ChevronRight, CircleHelp, Code2, Handshake, LifeBuoy, Megaphone, MessageCircle, Search, SendHorizontal, Settings, ShoppingCart, TrendingUp, X } from 'lucide-react'
import { mSearch, type MCategory } from '../../help/merchant'
import { brand } from '../../config/brand'

export const HUB = '/marchands/aide'
export const catIcon: Record<MCategory['icon'], typeof LifeBuoy> = {
  help: LifeBuoy, about: BookOpen, handshake: Handshake, code: Code2, portal: BarChart3, settings: Settings, cart: ShoppingCart, growth: TrendingUp, megaphone: Megaphone,
}

/* Search with live suggestions over merchant articles. */
export function HubSearch({ compact = false }: { compact?: boolean }) {
  const [q, setQ] = useState('')
  const [open, setOpen] = useState(false)
  const nav = useNavigate()
  const box = useRef<HTMLDivElement>(null)
  const res = useMemo(() => mSearch(q).slice(0, 6), [q])
  useEffect(() => {
    const close = (e: MouseEvent) => { if (!box.current?.contains(e.target as Node)) setOpen(false) }
    document.addEventListener('mousedown', close)
    return () => document.removeEventListener('mousedown', close)
  }, [])
  return (
    <div ref={box} className={`relative ${compact ? 'w-full sm:w-[300px]' : 'mx-auto mt-8 max-w-[560px]'}`}>
      <form onSubmit={(e) => { e.preventDefault(); if (res[0]) nav(`${HUB}/article/${res[0].slug}`) }}
        className={`flex items-center gap-3 rounded-full bg-white text-ink ${compact ? 'border border-line px-4 py-2' : 'px-5 py-3.5 shadow-[0_10px_40px_rgba(0,0,0,.25)]'}`}>
        <Search className={`${compact ? 'size-4' : 'size-5'} text-muted`} />
        <input value={q} onChange={(e) => { setQ(e.target.value); setOpen(true) }} onFocus={() => setOpen(true)} placeholder="Recherche" aria-label="Rechercher dans le soutien aux marchands"
          className={`w-full bg-transparent outline-none placeholder:text-muted ${compact ? 'text-[14px]' : 'text-[16px]'}`} />
      </form>
      {open && q.trim().length > 1 && (
        <div className="anim-fade absolute inset-x-0 top-[calc(100%+8px)] z-30 overflow-hidden rounded-2xl border border-line bg-white py-2 text-left text-ink shadow-2xl">
          {res.length ? res.map((r) => (
            <Link key={r.slug} to={`${HUB}/article/${r.slug}`} onClick={() => setOpen(false)} className="block px-5 py-2.5 text-[15px] hover:bg-paper">{r.title}</Link>
          )) : <p className="px-5 py-2 text-[15px] text-muted">Aucun résultat. <Link to={`${HUB}/demande`} className="text-sun underline">Envoyer une demande</Link></p>}
        </div>
      )}
    </div>
  )
}

export function Crumbs({ items }: { items: [string, string?][] }) {
  return (
    <nav aria-label="Fil d’Ariane" className="flex flex-wrap items-center gap-1.5 text-[14px] font-medium text-sun">
      {items.map(([l, to], i) => (
        <span key={l} className="flex items-center gap-1.5">
          {i > 0 && <ArrowRight className="size-3.5 text-sun/70" />}
          {to ? <Link to={to} className="hover:underline">{l}</Link> : <span className="text-ink/70">{l}</span>}
        </span>
      ))}
    </nav>
  )
}

/* Render answer lines: '- ' list, '1. ' steps, '| a | b |' table, else paragraph. */
export function Rich({ lines }: { lines: string[] }) {
  const out: React.ReactNode[] = []
  for (let i = 0; i < lines.length; i++) {
    const l = lines[i]
    if (l.startsWith('|')) {
      const rows: string[][] = []
      while (i < lines.length && lines[i].startsWith('|')) rows.push(lines[i++].split('|').slice(1, -1).map((c) => c.trim()))
      i--
      const [head, ...body] = rows
      out.push(
        <div key={i} className="overflow-x-auto rounded-xl border border-line">
          <table className="w-full text-left text-[15px]">
            <thead className="bg-paper"><tr>{head.map((h) => <th key={h} className="px-4 py-2.5 font-medium">{h}</th>)}</tr></thead>
            <tbody>{body.map((r, j) => <tr key={j} className="border-t border-line">{r.map((c, k) => <td key={k} className={`px-4 py-2.5 ${k === 0 ? 'font-medium' : 'text-ink/80'}`}>{c}</td>)}</tr>)}</tbody>
          </table>
        </div>,
      )
      continue
    }
    const kind = l.startsWith('- ') ? 'ul' : /^\d+\. /.test(l) ? 'ol' : null
    if (kind) {
      const items: string[] = []
      while (i < lines.length && (kind === 'ul' ? lines[i].startsWith('- ') : /^\d+\. /.test(lines[i]))) items.push(lines[i++].replace(/^(- |\d+\. )/, ''))
      i--
      const L = kind
      out.push(<L key={i} className={`space-y-1.5 pl-6 ${kind === 'ul' ? 'list-disc' : 'list-decimal'} marker:text-sun`}>{items.map((t) => <li key={t}>{t}</li>)}</L>)
      continue
    }
    out.push(<p key={i}>{l}</p>)
  }
  return <div className="space-y-3 text-[16px] leading-[1.7] text-ink/85">{out}</div>
}

/* Floating "Assistance" button with a small panel. */
export function AssistButton() {
  const [open, setOpen] = useState(false)
  return (
    <div className="fixed bottom-5 right-5 z-40">
      {open && (
        <div className="anim-fade mb-3 w-[300px] overflow-hidden rounded-2xl border border-line bg-white text-ink shadow-2xl">
          <div className="flex items-center justify-between bg-night px-4 py-3 text-white">
            <span className="font-display text-[16px]">Assistance marchands</span>
            <button onClick={() => setOpen(false)} aria-label="Fermer"><X className="size-4" /></button>
          </div>
          <div className="space-y-2 p-3">
            <a href={`https://wa.me/${brand.whatsapp}?text=${encodeURIComponent(`Bonjour ${brand.name}, je suis marchand et j’ai une question.`)}`} target="_blank" rel="noreferrer"
              className="flex items-center gap-3 rounded-xl px-3 py-2.5 text-[15px] hover:bg-paper"><MessageCircle className="size-5 text-[#25D366]" /> WhatsApp</a>
            <Link to={`${HUB}/demande`} onClick={() => setOpen(false)} className="flex items-center gap-3 rounded-xl px-3 py-2.5 text-[15px] hover:bg-paper"><SendHorizontal className="size-5 text-sun" /> Envoyer une demande</Link>
            <Link to={`${HUB}/categorie/depannage`} onClick={() => setOpen(false)} className="flex items-center gap-3 rounded-xl px-3 py-2.5 text-[15px] hover:bg-paper"><LifeBuoy className="size-5 text-sun" /> Dépannage <ChevronRight className="ml-auto size-4 text-muted" /></Link>
          </div>
        </div>
      )}
      <button onClick={() => setOpen((o) => !o)} className="ml-auto flex items-center gap-2 rounded-full bg-sun px-5 py-3 text-[15px] font-medium text-white shadow-[0_10px_30px_rgba(242,107,29,.4)] transition hover:bg-sun-2">
        <CircleHelp className="size-5" /> Assistance
      </button>
    </div>
  )
}

/* "Recently viewed" articles, kept in the browser. */
const KEY = 'gp-merchant-recent'
export const getRecent = (): string[] => { try { return JSON.parse(localStorage.getItem(KEY) ?? '[]') } catch { return [] } }
export const pushRecent = (slug: string) => localStorage.setItem(KEY, JSON.stringify([slug, ...getRecent().filter((s) => s !== slug)].slice(0, 5)))

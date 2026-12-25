import { Fragment, useEffect, useMemo, useState } from 'react'
import { Link, NavLink, useParams } from 'react-router-dom'
import { AlertTriangle, ArrowLeft, ArrowRight, Check, Copy, Info, OctagonAlert, Search } from 'lucide-react'
import { Logo } from '../components/Logo'
import { DEV, anchor, pageBySlug, pages, searchDev, tabs, type Block, type DevPage } from '../dev/content'
import NotFound from './help/NotFound'

/* Inline `code` and **bold**. */
function Txt({ s }: { s: string }) {
  return <>{s.split(/(`[^`]+`|\*\*[^*]+\*\*)/g).map((p, i) =>
    p.startsWith('`') ? <code key={i} className="rounded bg-ink/[0.06] px-1.5 py-0.5 font-mono text-[0.88em] text-ink">{p.slice(1, -1)}</code>
      : p.startsWith('**') ? <strong key={i} className="font-semibold text-ink">{p.slice(2, -2)}</strong>
        : <Fragment key={i}>{p}</Fragment>)}</>
}

function CopyBtn({ text, label = 'Copier' }: { text: string; label?: string }) {
  const [ok, setOk] = useState(false)
  return (
    <button type="button" onClick={() => { navigator.clipboard?.writeText(text); setOk(true); setTimeout(() => setOk(false), 1500) }}
      className="inline-flex items-center gap-1.5 rounded-md px-2 py-1 text-[12px] font-medium hover:bg-white/10">
      {ok ? <Check className="size-3.5" /> : <Copy className="size-3.5" />}{ok ? 'Copié' : label}
    </button>
  )
}

const methodColor: Record<string, string> = { GET: 'bg-leaf/15 text-[#178a57]', POST: 'bg-sun/15 text-[#c4520f]', DELETE: 'bg-red-100 text-red-700' }
const noteStyle = {
  info: { box: 'border-[#BFD7FF] bg-[#F1F6FF]', Icon: Info, ic: 'text-[#2F6BDE]' },
  warn: { box: 'border-sun-3 bg-tint', Icon: AlertTriangle, ic: 'text-sun' },
  danger: { box: 'border-red-200 bg-red-50', Icon: OctagonAlert, ic: 'text-red-600' },
}

function Render({ b }: { b: Block }) {
  switch (b[0]) {
    case 'h2': return <h2 id={anchor(b[1])} className="mt-12 scroll-mt-32 font-display text-[24px] font-normal tracking-[-0.02em] text-ink first:mt-0">{b[1]}</h2>
    case 'p': return <p className="mt-4 leading-[1.7]"><Txt s={b[1]} /></p>
    case 'list': return <ul className="mt-4 space-y-2 pl-5 [list-style:disc] marker:text-sun">{b[1].map((x, i) => <li key={i} className="leading-[1.65]"><Txt s={x} /></li>)}</ul>
    case 'steps': return (
      <ol className="mt-5 space-y-3">{b[1].map((x, i) => (
        <li key={i} className="flex gap-3 leading-[1.65]"><span className="mt-0.5 grid size-6 shrink-0 place-items-center rounded-full bg-night text-[12px] font-semibold text-white">{i + 1}</span><span><Txt s={x} /></span></li>
      ))}</ol>
    )
    case 'code': return (
      <div className="mt-5 overflow-hidden rounded-xl bg-night text-white/90 ring-1 ring-black/5">
        <div className="flex items-center justify-between border-b border-white/10 px-4 py-1.5 text-[12px] text-white/50"><span className="font-mono uppercase tracking-wider">{b[1]}</span><CopyBtn text={b[2]} /></div>
        <pre className="overflow-x-auto px-4 py-4 font-mono text-[13px] leading-[1.65]"><code>{b[2]}</code></pre>
      </div>
    )
    case 'table': return (
      <div className="mt-5 overflow-x-auto rounded-xl border border-line">
        <table className="w-full text-left text-[14px]">
          <thead className="bg-ink/[0.03] text-ink">{<tr>{b[1][0].map((h, i) => <th key={i} className="px-4 py-2.5 font-semibold">{h}</th>)}</tr>}</thead>
          <tbody>{b[1].slice(1).map((r, i) => <tr key={i} className="border-t border-line align-top">{r.map((c, j) => <td key={j} className={`px-4 py-2.5 ${j === 0 ? 'whitespace-nowrap text-ink' : ''}`}><Txt s={c} /></td>)}</tr>)}</tbody>
        </table>
      </div>
    )
    case 'note': { const n = noteStyle[b[1]]; return (
      <div className={`mt-5 flex gap-3 rounded-xl border px-4 py-3.5 leading-[1.6] ${n.box}`}><n.Icon className={`mt-0.5 size-[18px] shrink-0 ${n.ic}`} /><p><Txt s={b[2]} /></p></div>
    ) }
    case 'endpoint': return (
      <div className="mt-2 flex items-center gap-3 rounded-lg border border-line bg-white px-3 py-2 text-[14px]">
        <span className={`w-14 shrink-0 rounded px-1.5 py-0.5 text-center font-mono text-[11px] font-bold ${methodColor[b[1]] ?? ''}`}>{b[1]}</span>
        <code className="font-mono text-[13px] text-ink">{b[2]}</code>
        <span className="ml-auto hidden text-muted sm:inline">{b[3]}</span>
      </div>
    )
  }
}

/* Plain-text copy of a page, for “Copier la page”. */
const asText = (p: DevPage) => [`# ${p.title}`, p.lead, ...p.blocks.map((b) =>
  b[0] === 'h2' ? `\n## ${b[1]}` : b[0] === 'code' ? '```' + b[1] + '\n' + b[2] + '\n```' : b[0] === 'table' ? b[1].map((r) => '| ' + r.join(' | ') + ' |').join('\n')
    : b[0] === 'list' || b[0] === 'steps' ? b[1].map((x, i) => (b[0] === 'steps' ? `${i + 1}. ` : '- ') + x).join('\n') : b[0] === 'endpoint' ? `${b[1]} ${b[2]} : ${b[3]}` : b[0] === 'note' ? `> ${b[2]}` : b[1])].join('\n\n')

function DevSearch() {
  const [q, setQ] = useState('')
  const res = useMemo(() => searchDev(q), [q])
  return (
    <div className="relative w-full max-w-[340px]">
      <Search className="pointer-events-none absolute left-3 top-1/2 size-4 -translate-y-1/2 text-muted" />
      <input value={q} onChange={(e) => setQ(e.target.value)} onKeyDown={(e) => e.key === 'Escape' && setQ('')} onBlur={() => setTimeout(() => setQ(''), 150)} placeholder="Rechercher dans la doc" aria-label="Rechercher dans la documentation"
        className="h-9 w-full rounded-lg border border-line bg-paper pl-9 pr-3 text-[14px] outline-none focus:border-ink/40" />
      {res.length > 0 && (
        <div className="absolute inset-x-0 top-11 z-30 overflow-hidden rounded-xl border border-line bg-white shadow-xl">
          {res.map((p) => <Link key={p.slug} to={`${DEV}/${p.slug}`} onClick={() => setQ('')} className="block px-4 py-2.5 hover:bg-paper"><span className="block text-[14px] text-ink">{p.title}</span><span className="text-[12px] text-muted">{p.tab} › {p.group}</span></Link>)}
        </div>
      )}
    </div>
  )
}

export default function Developers() {
  const { slug } = useParams()
  const page = pageBySlug(slug)
  const [active, setActive] = useState('')
  const toc = page ? page.blocks.filter((b): b is ['h2', string] => b[0] === 'h2').map((b) => b[1]) : []

  useEffect(() => { if (page) document.title = `${page.title} · Développeurs Goblaire Pay` }, [page])
  // Highlight the section being read in the right-hand summary.
  useEffect(() => {
    const els = toc.map((t) => document.getElementById(anchor(t))).filter(Boolean) as HTMLElement[]
    const io = new IntersectionObserver((es) => es.forEach((e) => e.isIntersecting && setActive(e.target.id)), { rootMargin: '-90px 0px -70% 0px' })
    els.forEach((el) => io.observe(el))
    return () => io.disconnect()
  }, [page?.slug]) // eslint-disable-line react-hooks/exhaustive-deps

  if (!page) return <NotFound />
  const tabPages = pages.filter((p) => p.tab === page.tab)
  const groups = [...new Set(tabPages.map((p) => p.group))]
  const i = pages.indexOf(page)
  const prev = pages[i - 1], next = pages[i + 1]

  return (
    <div className="min-h-screen bg-white text-[15px] text-ink/80">
      <header className="sticky top-0 z-40 border-b border-line bg-white/95 backdrop-blur">
        <div className="mx-auto flex h-16 max-w-[1440px] items-center gap-6 px-6">
          <div className="flex shrink-0 items-center gap-3"><Logo dark /><span className="border-l border-line pl-3 font-display text-[16px] text-ink">Développeurs</span></div>
          <div className="flex flex-1 justify-center"><DevSearch /></div>
          <a href="/marchands/connexion" target="_blank" rel="noopener" className="btn btn-dark h-9 shrink-0 px-4 text-[14px]">Portail marchand</a>
        </div>
        <nav className="mx-auto flex max-w-[1440px] gap-1 overflow-x-auto px-6" aria-label="Rubriques">
          {tabs.map((t) => { const first = pages.find((p) => p.tab === t)!; const on = t === page.tab; return (
            <Link key={t} to={`${DEV}/${first.slug}`} className={`whitespace-nowrap border-b-2 px-3 pb-2.5 pt-1 text-[14px] ${on ? 'border-sun font-medium text-ink' : 'border-transparent text-muted hover:text-ink'}`}>{t}</Link>
          ) })}
        </nav>
      </header>

      <div className="mx-auto grid max-w-[1440px] grid-cols-1 gap-10 px-6 lg:grid-cols-[240px_minmax(0,1fr)] xl:grid-cols-[240px_minmax(0,1fr)_220px]">
        <aside className="sticky top-[106px] hidden h-[calc(100vh-106px)] overflow-y-auto py-8 lg:block" aria-label="Pages de la rubrique">
          {groups.map((g) => (
            <div key={g} className="mb-6">
              <p className="mb-2 px-3 text-[12px] font-semibold uppercase tracking-wider text-muted">{g}</p>
              {tabPages.filter((p) => p.group === g).map((p) => (
                <NavLink key={p.slug} to={`${DEV}/${p.slug}`} className={({ isActive }) => `block rounded-lg px-3 py-1.5 text-[14px] ${isActive || (p.slug === 'introduction' && !slug) ? 'bg-tint font-medium text-ink' : 'hover:bg-paper hover:text-ink'}`}>{p.title}</NavLink>
              ))}
            </div>
          ))}
        </aside>

        <main className="min-w-0 py-10">
          <select aria-label="Aller à une page" value={page.slug} onChange={(e) => { window.location.href = `${DEV}/${e.target.value}` }} className="mb-6 h-10 w-full rounded-lg border border-line bg-white px-3 lg:hidden">
            {pages.map((p) => <option key={p.slug} value={p.slug}>{p.tab} › {p.title}</option>)}
          </select>
          <div className="max-w-[760px]">
            <p className="text-[13px] text-muted">{page.tab} › {page.group}</p>
            <div className="mt-2 flex items-start justify-between gap-4">
              <h1 className="font-display text-[38px] font-light leading-[1.1] tracking-[-0.03em] text-ink">{page.title}</h1>
              <div className="mt-2 shrink-0 rounded-lg border border-line text-ink [&_button:hover]:bg-paper"><CopyBtn text={asText(page)} label="Copier la page" /></div>
            </div>
            <p className="mt-4 text-[18px] leading-[1.6] text-ink/70"><Txt s={page.lead} /></p>
            <div className="mt-10">{page.blocks.map((b, k) => <Render key={k} b={b} />)}</div>

            <div className="mt-16 grid gap-4 border-t border-line pt-8 sm:grid-cols-2">
              {prev ? <Link to={`${DEV}/${prev.slug}`} className="group rounded-xl border border-line p-4 hover:border-ink/30"><span className="flex items-center gap-1 text-[12px] text-muted"><ArrowLeft className="size-3.5" />Précédent</span><span className="mt-1 block text-ink">{prev.title}</span></Link> : <span />}
              {next && <Link to={`${DEV}/${next.slug}`} className="rounded-xl border border-line p-4 text-right hover:border-ink/30"><span className="flex items-center justify-end gap-1 text-[12px] text-muted">Suivant<ArrowRight className="size-3.5" /></span><span className="mt-1 block text-ink">{next.title}</span></Link>}
            </div>
            <p className="mt-10 text-[13px] text-muted">Une question sur l’intégration ? <a href="/marchands/aide/demande" target="_blank" rel="noopener" className="text-ink underline underline-offset-2">Envoyer une demande</a> · <Link to="/entreprises" className="text-ink underline underline-offset-2">Goblaire Pay pour les entreprises</Link></p>
          </div>
        </main>

        <aside className="sticky top-[106px] hidden h-[calc(100vh-106px)] py-10 xl:block" aria-label="Sur cette page">
          {toc.length > 0 && <>
            <p className="mb-3 text-[12px] font-semibold uppercase tracking-wider text-muted">Sur cette page</p>
            {toc.map((t) => <a key={t} href={`#${anchor(t)}`} className={`block border-l-2 py-1 pl-3 text-[13px] ${active === anchor(t) ? 'border-sun text-ink' : 'border-line hover:text-ink'}`}>{t}</a>)}
          </>}
        </aside>
      </div>
    </div>
  )
}

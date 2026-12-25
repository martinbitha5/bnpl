import { useEffect, useState } from 'react'
import { Link, useParams } from 'react-router-dom'
import { ArrowUp, FileText } from 'lucide-react'
import { mArticle, mCategory } from '../../help/merchant'
import { AssistButton, Crumbs, HUB, HubSearch, Rich, getRecent, pushRecent } from './kit'
import NotFound from '../help/NotFound'

const anchor = (p: number, q?: number) => (q === undefined ? `s${p + 1}` : `s${p + 1}-${q + 1}`)

export default function Article() {
  const { slug = '' } = useParams()
  const art = mArticle(slug)
  const [vote, setVote] = useState<'yes' | 'no' | null>(null)
  const [recent, setRecent] = useState<string[]>([])
  useEffect(() => {
    setVote(null)
    if (!art) return
    setRecent(getRecent().filter((s) => s !== slug))
    pushRecent(slug)
    document.title = `${art.title} · Goblaire Pay Marchands`
  }, [slug, art])
  if (!art) return <NotFound />

  const cat = mCategory(art.cat)!
  const siblings = cat.sections.find((s) => s.title === art.section)?.articles ?? []
  const next = siblings[siblings.indexOf(slug) + 1]
  const hasToc = art.parts.some((p) => p.title)
  const go = (id: string) => document.getElementById(id)?.scrollIntoView({ behavior: 'smooth', block: 'start' })

  return (
    <div className="min-h-screen bg-white text-ink">
      <div className="h-[100px] bg-night" />
      <section className="px-5 pb-24 pt-6">
        <div className="mx-auto max-w-[1100px]">
          <div className="flex flex-wrap items-center justify-between gap-4">
            <Crumbs items={[['Goblaire Pay Marchands', HUB], [cat.title, `${HUB}/categorie/${cat.id}`], [art.section]]} />
            <HubSearch compact />
          </div>

          <div className="mt-10 grid gap-12 lg:grid-cols-[220px_1fr]">
            {/* Articles in this section */}
            <aside className="hidden lg:block">
              <h2 className="font-display text-[17px] font-medium text-sun">Articles dans cette section</h2>
              <ul className="mt-4 space-y-3 text-[14px]">
                {siblings.map((s) => (
                  <li key={s}><Link to={`${HUB}/article/${s}`} className={s === slug ? 'font-medium text-sun' : 'hover:text-sun'}>{mArticle(s)?.title}</Link></li>
                ))}
              </ul>
            </aside>

            <article key={slug} id="haut" className="anim-fade max-w-[720px] scroll-mt-28">
              <h1 className="font-display text-[34px] font-medium leading-tight tracking-[-0.02em]">{art.title}</h1>
              <p className="mt-3 text-[13px] text-muted">Mis à jour en {art.updated}</p>

              {hasToc && (
                <nav className="mt-8" aria-label="Contenu">
                  <h2 className="font-display text-[19px] font-medium">Contenu</h2>
                  <ol className="mt-3 list-decimal space-y-1.5 pl-6 text-[15px]">
                    {art.parts.map((p, i) => p.title && (
                      <li key={i}>
                        <button onClick={() => go(anchor(i))} className="text-sun hover:underline">{p.title}</button>
                        {p.items.some((x) => x.q) && (
                          <ul className="mt-1.5 list-[circle] space-y-1.5 pl-6">
                            {p.items.map((x, j) => x.q && <li key={j}><button onClick={() => go(anchor(i, j))} className="text-left text-sun hover:underline">{x.q}</button></li>)}
                          </ul>
                        )}
                      </li>
                    ))}
                  </ol>
                </nav>
              )}

              {art.intro && <div className="mt-8"><Rich lines={art.intro} /></div>}

              {art.parts.map((p, i) => (
                <section key={i} id={anchor(i)} className="mt-10 scroll-mt-28">
                  {p.title && <h2 className="font-display text-[24px] font-medium">{p.title}</h2>}
                  {p.items.map((x, j) => (
                    <div key={j} id={anchor(i, j)} className="mt-5 scroll-mt-28">
                      {x.q && <h3 className="mb-2 font-display text-[18px] font-medium">{x.q}</h3>}
                      <Rich lines={x.a} />
                    </div>
                  ))}
                  {hasToc && <button onClick={() => go('haut')} className="mt-5 flex items-center gap-1 text-[14px] text-sun hover:underline"><ArrowUp className="size-3.5" /> Retour en haut</button>}
                </section>
              ))}

              {next && <Link to={`${HUB}/article/${next}`} className="mt-10 block text-[15px] font-medium text-sun hover:underline">› Suivant : {mArticle(next)?.title}</Link>}

              {art.attachment && (
                <div className="mt-8 flex items-center gap-3 rounded-xl border border-line px-4 py-3 text-[14px]">
                  <FileText className="size-5 text-sun" />
                  <span className="flex-1">{art.attachment.name}</span>
                  <span className="text-muted">{art.attachment.size}</span>
                </div>
              )}

              <div className="mt-12 border-t border-line pt-8 text-center">
                {vote ? <p className="text-[15px]">Merci pour votre retour&nbsp;!</p> : (
                  <>
                    <p className="text-[15px] font-medium">Cet article vous a-t-il été utile&nbsp;?</p>
                    <div className="mt-3 flex justify-center gap-2">
                      <button onClick={() => setVote('yes')} className="rounded-lg border border-sun px-5 py-1.5 text-[14px] text-sun hover:bg-tint">Oui</button>
                      <button onClick={() => setVote('no')} className="rounded-lg border border-sun px-5 py-1.5 text-[14px] text-sun hover:bg-tint">Non</button>
                    </div>
                  </>
                )}
                <p className="mt-6 text-[15px] text-muted">Vous avez d’autres questions&nbsp;? <Link to={`${HUB}/demande`} className="font-medium text-sun hover:underline">Envoyer une demande</Link></p>
              </div>

              <div className="mt-12 grid gap-10 sm:grid-cols-2">
                {recent.length > 0 && (
                  <div>
                    <h2 className="font-display text-[18px] font-medium">Articles consultés récemment</h2>
                    <ul className="mt-3 space-y-2 text-[14px]">{recent.map((s) => <li key={s}><Link to={`${HUB}/article/${s}`} className="hover:text-sun hover:underline">{mArticle(s)?.title}</Link></li>)}</ul>
                  </div>
                )}
                {art.related && art.related.length > 0 && (
                  <div>
                    <h2 className="font-display text-[18px] font-medium">Articles associés</h2>
                    <ul className="mt-3 space-y-2 text-[14px]">{art.related.map((s) => mArticle(s) && <li key={s}><Link to={`${HUB}/article/${s}`} className="hover:text-sun hover:underline">{mArticle(s)?.title}</Link></li>)}</ul>
                  </div>
                )}
              </div>
            </article>
          </div>
        </div>
      </section>
      <AssistButton />
    </div>
  )
}

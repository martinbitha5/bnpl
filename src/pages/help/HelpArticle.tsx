import { useEffect, useState } from 'react'
import { useParams } from 'react-router-dom'
import { ThumbsDown, ThumbsUp } from 'lucide-react'
import { articleBySlug, topicById, topics } from '../../help/content'
import { ArticleLink, Breadcrumb, NeedHelp } from './kit'
import NotFound from './NotFound'

/* Render the tiny article format: '## ' heading, '- ' bullet, '1. ' step, else paragraph. */
function Body({ lines }: { lines: string[] }) {
  const out: React.ReactNode[] = []
  for (let i = 0; i < lines.length; i++) {
    const l = lines[i]
    if (l.startsWith('## ')) { out.push(<h2 key={i} className="pt-4 font-display text-[21px] font-medium">{l.slice(3)}</h2>); continue }
    const kind = l.startsWith('- ') ? 'ul' : /^\d+\. /.test(l) ? 'ol' : null
    if (kind) {
      const items: string[] = []
      while (i < lines.length && (kind === 'ul' ? lines[i].startsWith('- ') : /^\d+\. /.test(lines[i]))) items.push(lines[i++].replace(/^(- |\d+\. )/, ''))
      i--
      const L = kind
      out.push(<L key={i} className={`space-y-2 pl-6 ${kind === 'ul' ? 'list-disc' : 'list-decimal'} marker:text-sun`}>{items.map((t) => <li key={t}>{t}</li>)}</L>)
      continue
    }
    out.push(<p key={i}>{l}</p>)
  }
  return <div className="space-y-4 text-[16px] leading-[1.7] text-ink/85">{out}</div>
}

export default function HelpArticle() {
  const { slug = '' } = useParams()
  const a = articleBySlug(slug)
  const [vote, setVote] = useState<'yes' | 'no' | null>(null)
  useEffect(() => setVote(null), [slug])
  useEffect(() => { if (a) document.title = `${a.title} · Centre d’aide Goblaire Pay` }, [a])
  if (!a) return <NotFound />

  const topic = topicById(a.topic)
  const related = a.related ?? topics.find((t) => t.id === a.topic)?.sections.flatMap((s) => s.articles).filter((s) => s !== slug).slice(0, 4) ?? []

  return (
    <div className="bg-white text-ink">
      <section className="px-5 pb-6 pt-[130px]">
        <div className="mx-auto max-w-[1100px]">
          <Breadcrumb items={[['Centre d’aide', '/aide'], [topic?.title ?? 'Sujet', `/aide/sujet/${a.topic}`], [a.title]]} />
          <div className="mt-8 grid gap-12 lg:grid-cols-[1fr_300px]">
            <article key={slug} className="anim-fade">
              <h1 className="display-lg">{a.title}</h1>
              <span className="mt-5 inline-block rounded-full bg-paper px-3 py-1 text-[13px] font-medium">{a.tag}</span>
              <div className="mt-7 max-w-[680px]"><Body lines={a.body} /></div>

              <div className="mt-12 inline-flex flex-wrap items-center gap-3 rounded-2xl bg-paper px-4 py-3 text-[14px]">
                {vote ? <span>Merci pour votre retour{vote === 'no' ? ' : nous allons améliorer cet article.' : ' !'}</span> : (
                  <>
                    <span>Cet article a-t-il été utile ?</span>
                    <button onClick={() => setVote('yes')} className="flex items-center gap-1.5 rounded-full border border-ink/20 bg-white px-3 py-1 hover:border-ink"><ThumbsUp className="size-3.5" /> Oui</button>
                    <button onClick={() => setVote('no')} className="flex items-center gap-1.5 rounded-full border border-ink/20 bg-white px-3 py-1 hover:border-ink"><ThumbsDown className="size-3.5" /> Non</button>
                  </>
                )}
              </div>
            </article>
            {related.length > 0 && (
              <aside className="lg:pt-24">
                <h2 className="font-display text-[22px] font-medium">Articles connexes</h2>
                <div className="mt-4 space-y-3">{related.map((r) => <ArticleLink key={r} slug={r} />)}</div>
              </aside>
            )}
          </div>
        </div>
      </section>
      <NeedHelp />
    </div>
  )
}

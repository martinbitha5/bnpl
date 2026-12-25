import { useState } from 'react'
import { Link, useParams } from 'react-router-dom'
import { mArticle, mCategory } from '../../help/merchant'
import { AssistButton, Crumbs, HUB, HubSearch } from './kit'
import NotFound from '../help/NotFound'

const SHOW = 6

export default function Category() {
  const { id = '' } = useParams()
  const cat = mCategory(id)
  const [expanded, setExpanded] = useState<string[]>([])
  if (!cat) return <NotFound />
  return (
    <div className="min-h-screen bg-white text-ink">
      <div className="h-[100px] bg-night" />
      <section className="px-5 pb-24 pt-6">
        <div className="mx-auto max-w-[1100px]">
          <div className="flex flex-wrap items-center justify-between gap-4">
            <Crumbs items={[['Goblaire Pay Marchands', HUB], [cat.title]]} />
            <HubSearch compact />
          </div>
          <div className="mx-auto mt-10 max-w-[760px]">
            <h1 className="font-display text-[34px] font-medium tracking-[-0.02em]">{cat.title}</h1>
            <p className="mt-3 text-[16px] font-medium italic text-ink/80">{cat.desc}</p>
            {cat.sections.map((s) => {
              const all = expanded.includes(s.title)
              const list = all ? s.articles : s.articles.slice(0, SHOW)
              return (
                <div key={s.title} className="mt-8">
                  <span className="inline-block rounded-full bg-sun px-4 py-1.5 text-[14px] font-medium text-white">{s.title}</span>
                  <ul className="mt-4 space-y-2.5 pl-5">
                    {list.map((a) => <li key={a} className="list-disc marker:text-ink/40"><Link to={`${HUB}/article/${a}`} className="text-[15px] hover:text-sun hover:underline">{mArticle(a)?.title}</Link></li>)}
                  </ul>
                  {s.articles.length > SHOW && !all && (
                    <button onClick={() => setExpanded((e) => [...e, s.title])} className="mt-3 pl-5 text-[14px] font-medium text-sun hover:underline">Afficher les {s.articles.length} articles</button>
                  )}
                </div>
              )
            })}
          </div>
        </div>
      </section>
      <AssistButton />
    </div>
  )
}

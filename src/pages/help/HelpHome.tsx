import { useState } from 'react'
import { Link } from 'react-router-dom'
import { ChevronDown } from 'lucide-react'
import { featured, howItWorks, topics } from '../../help/content'
import { brand } from '../../config/brand'
import { ArticleLink, HelpHero, HelpSearch, NeedHelp, topicIcon } from './kit'

export default function HelpHome() {
  const [more, setMore] = useState(false)
  return (
    <div className="bg-white text-ink">
      <HelpHero tall>
        <h1 className="display-xl anim-rise mx-auto max-w-[760px]">Comment pouvons-nous vous aider ?</h1>
        <div className="anim-rise-2"><HelpSearch /></div>
      </HelpHero>

      <section className="px-5 pt-20">
        <div className="mx-auto max-w-[1100px]">
          <h2 className="font-display text-[28px] font-medium tracking-[-0.02em]">Obtenir de l’aide par sujet</h2>
          <div className="mt-7 grid grid-cols-2 gap-4 md:grid-cols-3 lg:grid-cols-4">
            {topics.map((t) => {
              const I = topicIcon[t.icon]
              return (
                <Link key={t.id} to={`/aide/sujet/${t.id}`}
                  className="group flex min-h-[130px] flex-col items-center justify-center gap-3 rounded-2xl border border-line bg-white p-5 text-center text-[15px] font-medium shadow-[0_2px_10px_rgba(16,18,40,.04)] transition hover:-translate-y-0.5 hover:border-sun/40 hover:shadow-[0_10px_30px_rgba(16,18,40,.08)]">
                  <span className="grid size-10 place-items-center rounded-full bg-tint text-sun transition group-hover:bg-sun group-hover:text-white"><I className="size-5" /></span>
                  {t.title}
                </Link>
              )
            })}
          </div>
        </div>
      </section>

      <section className="px-5 pt-20">
        <div className="mx-auto grid max-w-[1100px] gap-12 md:grid-cols-2">
          <div>
            <h2 className="font-display text-[28px] font-medium tracking-[-0.02em]">Comment fonctionne {brand.name}</h2>
            <div className="mt-6 space-y-3">{howItWorks.map((s) => <ArticleLink key={s} slug={s} />)}</div>
          </div>
          <div>
            <h2 className="font-display text-[28px] font-medium tracking-[-0.02em]">Articles à la une</h2>
            <div className="mt-6 space-y-3">{(more ? featured : featured.slice(0, 4)).map((s) => <ArticleLink key={s} slug={s} />)}</div>
            {!more && (
              <button onClick={() => setMore(true)} className="mx-auto mt-4 flex items-center gap-1 text-[15px] text-sun hover:underline">
                Afficher plus <ChevronDown className="size-4" />
              </button>
            )}
          </div>
        </div>
      </section>

      <NeedHelp />
    </div>
  )
}

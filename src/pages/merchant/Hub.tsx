import { Link } from 'react-router-dom'
import { Award } from 'lucide-react'
import { mArticle, mBestPractices, mCategories } from '../../help/merchant'
import { AssistButton, HUB, HubSearch, catIcon } from './kit'

export default function Hub() {
  return (
    <div className="bg-white text-ink">
      <section className="relative z-10 rounded-b-[28px] bg-night px-5 pb-20 pt-[150px] text-center text-white">
        <div aria-hidden className="pointer-events-none absolute inset-0 overflow-hidden rounded-b-[28px]">
          <span className="absolute left-1/2 top-[70px] size-[620px] -translate-x-1/2 rounded-full border-[56px] border-sun/25" />
          <span className="glow -bottom-40 left-1/4 h-[360px] w-[520px] bg-sun/25" />
        </div>
        <div className="relative">
          <h1 className="font-display text-[clamp(30px,4vw,44px)] font-medium tracking-[-0.02em] anim-rise">Bonjour, comment pouvons-nous vous aider&nbsp;?</h1>
          <div className="anim-rise-2"><HubSearch /></div>
        </div>
      </section>

      <section className="px-5 pt-14">
        <div className="mx-auto grid max-w-[1100px] gap-5 sm:grid-cols-2 lg:grid-cols-3">
          {mCategories.map((c) => {
            const I = catIcon[c.icon]
            return (
              <Link key={c.id} to={`${HUB}/categorie/${c.id}`}
                className="group flex flex-col items-center rounded-2xl border border-line bg-white px-6 py-7 text-center transition hover:-translate-y-0.5 hover:border-sun/40 hover:shadow-[0_12px_34px_rgba(16,18,40,.08)]">
                <span className="grid size-12 place-items-center rounded-2xl bg-tint text-sun transition group-hover:bg-sun group-hover:text-white"><I className="size-6" /></span>
                <h2 className="mt-4 font-display text-[19px] font-medium">{c.title}</h2>
                <p className="mt-2 text-[14px] leading-relaxed text-muted">{c.desc}</p>
              </Link>
            )
          })}
        </div>
      </section>

      <section className="px-5 py-20 text-center">
        <Award className="mx-auto size-8 text-sun" />
        <h2 className="mt-3 font-display text-[22px] font-medium">Bonnes pratiques</h2>
        <span className="mx-auto mt-5 block h-px w-64 bg-sun/50" />
        <ul className="mx-auto mt-5 max-w-md space-y-2 text-left text-[15px]">
          {mBestPractices.map((s) => <li key={s} className="list-inside list-disc"><Link to={`${HUB}/article/${s}`} className="hover:text-sun hover:underline">{mArticle(s)?.title}</Link></li>)}
        </ul>
      </section>
      <AssistButton />
    </div>
  )
}

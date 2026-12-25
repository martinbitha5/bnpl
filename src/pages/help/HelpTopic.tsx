import { NavLink, useParams } from 'react-router-dom'
import { topicById, topics } from '../../help/content'
import { ArticleLink, Breadcrumb, NeedHelp } from './kit'
import NotFound from './NotFound'

export default function HelpTopic() {
  const { id = '' } = useParams()
  const topic = topicById(id)
  if (!topic) return <NotFound />
  return (
    <div className="bg-white text-ink">
      <section className="px-5 pt-[130px]">
        <div className="mx-auto max-w-[1100px]">
          <Breadcrumb items={[['Centre d’aide', '/aide'], [topic.title]]} />
          <h1 className="display-lg mt-8">Obtenir de l’aide par sujet</h1>
          <div className="mt-8 flex gap-1 overflow-x-auto border-b border-line [scrollbar-width:none]">
            {topics.map((t) => (
              <NavLink key={t.id} to={`/aide/sujet/${t.id}`}
                className={({ isActive }) => `shrink-0 border-b-2 px-3.5 pb-3 text-[14px] transition ${isActive ? 'border-sun font-medium text-ink' : 'border-transparent text-muted hover:text-ink'}`}>
                {t.title}
              </NavLink>
            ))}
          </div>
          <div key={topic.id} className="anim-fade mt-12 space-y-14">
            {topic.sections.map((s) => (
              <div key={s.title} className="grid gap-5 md:grid-cols-[1fr_1.15fr]">
                <h2 className="font-display text-[24px] font-medium tracking-[-0.02em]">{s.title}</h2>
                <div className="space-y-3">{s.articles.map((a) => <ArticleLink key={a} slug={a} />)}</div>
              </div>
            ))}
          </div>
        </div>
      </section>
      <NeedHelp />
    </div>
  )
}

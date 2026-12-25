import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { ArrowLeft, BookOpen, CheckCircle2, ChevronRight, Info, MessageCircle, Phone, SendHorizontal } from 'lucide-react'
import { articleBySlug, contactReasons, type Channel } from '../../help/content'
import { brand } from '../../config/brand'
import { NeedHelp } from './kit'

/* Guided contact: reason -> sub-reason -> one recommended channel (+ alternatives). */
const field = 'w-full rounded-xl border border-line px-4 py-3 text-[16px] outline-none focus:border-ink'

function ContactForm({ topic }: { topic: string }) {
  const [sent, setSent] = useState(false)
  if (sent) return (
    <div className="anim-fade flex items-start gap-3 rounded-2xl bg-leaf/10 p-5 text-[15px]">
      <CheckCircle2 className="size-5 shrink-0 text-leaf" />
      <span>Demande envoyée. Nous vous répondons par SMS ou e-mail sous 24 h ouvrables.</span>
    </div>
  )
  return (
    <form onSubmit={(e) => { e.preventDefault(); setSent(true) }} className="mt-4 grid gap-3">
      <input required className={field} placeholder="Nom complet" autoComplete="name" aria-label="Nom complet" />
      <input required className={field} placeholder="Téléphone (+243…)" inputMode="tel" autoComplete="tel" aria-label="Téléphone" />
      <input className={field} placeholder="Numéro de plan (facultatif)" aria-label="Numéro de plan" />
      <textarea required rows={4} className={field} placeholder="Décrivez votre demande" aria-label="Votre demande" defaultValue={`${topic} : `} />
      <button className="btn-dark justify-self-start !py-3 !text-[15px]"><SendHorizontal className="size-4" /> Envoyer</button>
    </form>
  )
}

function Option({ channel, recommended, topic, article }: { channel: Channel; recommended?: boolean; topic: string; article?: string }) {
  const meta = {
    whatsapp: { icon: MessageCircle, title: 'Écrivez-nous sur WhatsApp', text: 'Réponse en général en moins de 15 minutes, ' + brand.hours + '.' },
    call: { icon: Phone, title: 'Appelez-nous', text: 'Le temps d’attente est en général de moins de 2 minutes.' },
    form: { icon: SendHorizontal, title: 'Envoyez-nous une demande', text: 'Pour les demandes qui ont besoin de pièces ou de détails. Réponse sous 24 h ouvrables.' },
    article: { icon: BookOpen, title: 'La réponse est dans le centre d’aide', text: 'Vous pouvez régler cela vous-même, tout de suite.' },
  }[channel]
  const I = meta.icon
  const msg = encodeURIComponent(`Bonjour ${brand.name}, j’ai besoin d’aide : ${topic}`)
  return (
    <div className="rounded-2xl border border-line p-5">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex items-center gap-2 font-display text-[18px] font-medium"><I className="size-5" /> {meta.title}</div>
        {recommended && <span className="rounded-full bg-tint px-2.5 py-0.5 text-[12px] font-medium text-sun">Action recommandée</span>}
      </div>
      <p className="mt-1 text-[15px] text-muted">{meta.text}</p>
      {channel === 'whatsapp' && <a href={`https://wa.me/${brand.whatsapp}?text=${msg}`} target="_blank" rel="noreferrer" className="btn mt-4 !bg-[#25D366] !py-2.5 !text-[15px] text-white hover:!bg-[#1fbd59]">Ouvrir WhatsApp</a>}
      {channel === 'call' && <a href={`tel:${brand.phone.replace(/\s/g, '')}`} className="btn-dark mt-4 !py-2.5 !text-[15px]">{brand.phone}</a>}
      {channel === 'form' && <ContactForm topic={topic} />}
      {channel === 'article' && article && <Link to={`/aide/article/${article}`} className="btn-dark mt-4 !py-2.5 !text-[15px]">Lire : {articleBySlug(article)?.title}</Link>}
    </div>
  )
}

export default function HelpContact() {
  const [reason, setReason] = useState<number | null>(null)
  const [sub, setSub] = useState<number | null>(null)
  useEffect(() => { window.scrollTo({ top: 0 }) }, [reason, sub])
  const r = reason !== null ? contactReasons[reason] : null
  const s = r && sub !== null ? r.subs[sub] : null
  const back = () => (sub !== null ? setSub(null) : reason !== null ? setReason(null) : history.length > 1 ? history.back() : location.assign('/aide'))
  const others: Channel[] = s ? (['whatsapp', 'call', 'form'] as Channel[]).filter((c) => c !== s.channel).slice(0, 2) : []

  return (
    <div className="bg-white text-ink">
      <section className="px-5 pt-[130px]">
        <div className="mx-auto max-w-[640px]">
          <button onClick={back} className="flex items-center gap-2 text-[15px] font-medium text-sun hover:underline"><ArrowLeft className="size-4" /> Retour</button>
          <div key={`${reason}-${sub}`} className="anim-fade">
            <h1 className="display-lg mt-8">{s ? 'Nous joindre' : r ? `Choisissez un sujet concernant ${r.label.toLowerCase()} :` : 'Pourquoi nous contactez-vous ?'}</h1>
            {!r && <p className="mt-4 text-[17px] text-muted">Selon votre demande, nous vous recommandons le meilleur moyen de nous joindre, pour vous aider au plus vite.</p>}
            <div className="mt-6 flex flex-wrap items-center gap-2 rounded-xl bg-paper px-4 py-3 text-[14px]">
              <Info className="size-4" /> Pour une aide plus rapide, connectez-vous à votre compte.
              <Link to="/connexion" className="font-medium text-sun hover:underline">Se connecter</Link>
            </div>

            {!r && (
              <ul className="mt-6 divide-y divide-line">
                {contactReasons.map((x, i) => (
                  <li key={x.label}><button onClick={() => setReason(i)} className="flex w-full items-center justify-between py-5 text-left text-[16px] hover:text-sun">{x.label}<ChevronRight className="size-5" /></button></li>
                ))}
              </ul>
            )}
            {r && !s && (
              <ul className="mt-6 divide-y divide-line">
                {r.subs.map((x, i) => (
                  <li key={x.label}><button onClick={() => setSub(i)} className="flex w-full items-center justify-between py-5 text-left text-[16px] hover:text-sun">{x.label}<ChevronRight className="size-5" /></button></li>
                ))}
              </ul>
            )}
            {s && (
              <div className="mt-6 space-y-4">
                <p className="text-[15px] text-muted">Votre demande : <strong className="text-ink">{s.label}</strong></p>
                <Option channel={s.channel} recommended topic={s.label} article={s.article} />
                <div className="pt-2 text-[14px] font-medium text-muted">Autres options</div>
                {others.map((c) => <Option key={c} channel={c} topic={s.label} />)}
              </div>
            )}
          </div>
        </div>
      </section>
      <NeedHelp />
    </div>
  )
}

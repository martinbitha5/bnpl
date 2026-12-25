import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { Logo } from '../components/Logo'
import { ArrowRight, BellRing, CalendarCheck, GraduationCap, HeartPulse, Lock, Plane, ShieldCheck, Smartphone, Sofa } from 'lucide-react'
import { brand, terms } from '../config/brand'
import { Calculator, ScheduleCard, money, useReveal } from '../components/kit'

const u = (id: string, w = 900) => `https://images.unsplash.com/${id}?auto=format&fit=crop&w=${w}&q=70`

/* Three promise cards that stack on top of each other while you scroll. */
const promises = [
  {
    title: 'Aucuns frais cachés. Aucune surprise.',
    text: `Payez en plusieurs fois avec ${brand.name}. Vous ne payez jamais plus que le montant accepté le premier jour : pas de frais de retard, pas d’intérêts composés.`,
    visual: (
      <div className="relative grid h-full place-items-center">
        <div className="rounded-[26px] bg-white px-8 py-7 text-center text-ink shadow-2xl">
          <div className="text-[14px] text-muted">Total à payer</div>
          <div className="font-display text-[52px] font-light tracking-[-0.04em]">480,00 $</div>
          <div className="mt-2 inline-flex items-center gap-2 rounded-full bg-leaf/10 px-3 py-1 text-[14px] text-leaf">
            <ShieldCheck className="size-4" /> 0 $ de frais
          </div>
        </div>
      </div>
    ),
    tone: 'from-[#2A1A12] to-[#16121A]',
  },
  {
    title: 'Payez en toute confiance',
    text: `${brand.name} protège vos informations et sécurise chaque paiement. Prélèvements par Mobile Money ou carte, avec un rappel avant chaque échéance.`,
    visual: (
      <div className="grid h-full place-items-center">
        <div className="flex flex-col items-center gap-4">
          <span className="grid size-24 place-items-center rounded-[30px] bg-sun text-white shadow-[0_20px_60px_rgba(242,107,29,.45)]"><Lock className="size-10" /></span>
          <div className="flex gap-2 rounded-full bg-white/95 px-4 py-2">
            {['mpesa.svg', 'orange-money.svg', 'airtel.svg', 'visa.png'].map((f) => <img key={f} src={`/logos/${f}`} alt="" className="h-6 w-auto" />)}
          </div>
        </div>
      </div>
    ),
    tone: 'from-[#1B1A2E] to-[#121322]',
  },
  {
    title: 'Sachez toujours quelle est la prochaine étape',
    text: 'Retrouvez tous vos échéanciers, payez en avance quand vous voulez et gérez votre compte au même endroit.',
    visual: <div className="grid h-full place-items-center"><ScheduleCard paid={2} className="anim-float scale-90" /></div>,
    tone: 'from-[#13231E] to-[#111619]',
  },
]

const places = [
  { icon: Plane, title: 'Vols et voyages', sub: 'Goblaire Airlines et agences partenaires', img: u('photo-1436491865332-7a61a109cc05') },
  { icon: Smartphone, title: 'Téléphones et électronique', sub: 'Smartphones, ordinateurs, TV', img: u('photo-1511707171634-5f897ff02aa9') },
  { icon: GraduationCap, title: 'Études et formations', sub: 'Frais académiques, écoles, cours', img: u('photo-1503676260728-1c00da094a0b') },
  { icon: Sofa, title: 'Maison et équipement', sub: 'Meubles, électroménager, panneaux solaires', img: u('photo-1555041469-a586c61ea9bc') },
  { icon: HeartPulse, title: 'Santé', sub: 'Soins, optique, dentaire', img: u('photo-1576091160550-2173dba999ef') },
]

/* Desktop hero: a phone showing the plan picker, with category cards orbiting around it. */
const orbit = [
  { label: 'Maison', img: u('photo-1556911220-bff31c812dba', 400), cls: 'left-[2%] top-[34%] -rotate-[14deg]' },
  { label: 'Études', img: u('photo-1503676260728-1c00da094a0b', 400), cls: 'left-[17%] top-[4%] -rotate-[8deg]' },
  { label: 'Voyages', img: u('photo-1436491865332-7a61a109cc05', 400), cls: 'right-[17%] top-[4%] rotate-[8deg]' },
  { label: 'Électronique', img: u('photo-1511707171634-5f897ff02aa9', 400), cls: 'right-[2%] top-[34%] rotate-[14deg]' },
]
function HeroStage() {
  const [plan, setPlan] = useState(0)
  useEffect(() => { const t = setInterval(() => setPlan((p) => (p + 1) % 3), 3200); return () => clearInterval(t) }, [])
  const plans = [
    { top: `${money(120)} toutes les 2 semaines`, sub: 'pour 4 paiements', rate: '0 % TAP', interest: '0,00 $' },
    { top: `${money(167.4)} / mois`, sub: 'pendant 3 mois', rate: 'Exemple 15 % TAP', interest: '22,20 $' },
    { top: `${money(86.6)} / mois`, sub: 'pendant 6 mois', rate: 'Exemple 15 % TAP', interest: '39,60 $' },
  ]
  const p = plans[plan]
  return (
    <div className="anim-rise-3 relative mx-auto mt-16 h-[560px] max-w-[1180px]">
      <span className="glow bottom-0 left-1/2 h-[300px] w-[900px] -translate-x-1/2 bg-[#7A3CFF]/25" />
      {orbit.map((o, i) => (
        <div key={o.label} className={`glass absolute hidden w-[210px] rounded-[26px] p-3 lg:block ${o.cls}`} style={{ animation: `float 7s ease-in-out ${i * 0.8}s infinite` }}>
          <span className="absolute -top-3 left-4 z-10 rounded-full bg-white px-3 py-1 text-[13px] font-medium text-ink shadow">{o.label}</span>
          <img src={o.img} alt="" className="h-[170px] w-full rounded-[18px] object-cover" />
        </div>
      ))}
      <div className="absolute left-1/2 top-0 h-[560px] w-[290px] -translate-x-1/2 overflow-hidden rounded-[48px] border-[10px] border-[#24263a] bg-gradient-to-b from-[#1d1f33] to-[#15162a] p-4 pt-10 text-left shadow-[0_40px_120px_rgba(0,0,0,.6)]">
        <span className="absolute left-1/2 top-2 h-6 w-24 -translate-x-1/2 rounded-full bg-[#24263a]" />
        <div className="flex items-center justify-between"><Logo /><BellRing className="size-4 text-white/60" /></div>
        <div key={plan} className="anim-fade mt-5 rounded-[22px] bg-white p-4 text-ink">
          <span className="inline-flex rounded-full bg-tint px-2.5 py-0.5 text-[12px] font-medium text-sun">{p.rate}</span>
          <div className="mt-3 flex items-start gap-2">
            <span className="mt-1 grid size-4 place-items-center rounded-full border-2 border-ink"><span className="size-1.5 rounded-full bg-ink" /></span>
            <div><div className="text-[15px] font-medium">{p.top}</div><div className="text-[13px] text-muted">{p.sub}</div></div>
          </div>
          <div className="mt-3 space-y-1 border-t border-line pt-3 text-[13px]">
            <div className="flex justify-between"><span className="text-muted">Intérêts</span><span>{p.interest}</span></div>
            <div className="flex justify-between"><span className="text-muted">Achat</span><span>{money(480)}</span></div>
          </div>
        </div>
        <div className="mt-3 flex gap-1.5">{plans.map((_, i) => <span key={i} className={`h-1 flex-1 rounded-full ${i === plan ? 'bg-sun' : 'bg-white/15'}`} />)}</div>
        <div className="mt-4 overflow-hidden rounded-[22px]">
          <img src={u('photo-1436491865332-7a61a109cc05', 500)} alt="" className="h-[105px] w-full object-cover" />
          <div className="bg-white/5 p-3 text-[13px] text-white/70">Kinshasa → Paris · Goblaire Airlines</div>
        </div>
        <div className="mt-4 flex items-center gap-2 rounded-2xl bg-white/5 p-3 text-[13px] text-white/75">
          <span className="rounded-lg bg-white p-1"><img src="/logos/mpesa.svg" alt="" className="h-4" /></span>
          Prélèvement automatique M-Pesa <CalendarCheck className="ml-auto size-4 text-leaf" />
        </div>
      </div>
    </div>
  )
}

export default function Home() {
  useReveal()
  return (
    <>
      {/* HERO */}
      <section className="relative overflow-hidden px-5 pb-28 pt-[170px] text-center sm:pt-[200px]">
        <span className="glow -top-40 left-1/2 h-[520px] w-[900px] -translate-x-1/2 bg-sun/25" />
        <span className="glow -right-40 top-60 h-[420px] w-[420px] bg-[#7A3CFF]/20" />
        <div className="relative mx-auto max-w-[1000px]">
          <h1 className="display-xl anim-rise">Payez en plusieurs fois,<br className="hidden sm:block" /> sans frais cachés</h1>
          <p className="anim-rise-2 mx-auto mt-7 max-w-[560px] text-[19px] text-white/75">
            Des plans adaptés à votre vie : en {terms.pay4.installments} fois sans intérêts, ou chaque mois pour les achats plus importants.
            Inscrivez-vous pour voir vos plans.
          </p>
          <div className="anim-rise-3 mt-9 flex flex-wrap justify-center gap-3">
            <Link to="/inscription" className="btn-sun">Commencer</Link>
            <Link to="/comment-ca-marche" className="btn-ghost">Comment ça marche</Link>
          </div>
        </div>
        <HeroStage />
      </section>

      {/* STACKED PROMISES */}
      <section id="securite" className="px-5 pb-16">
        <div className="mx-auto max-w-[1100px]">
          {promises.map((p, i) => (
            <article key={p.title} className={`sticky mb-10 grid min-h-[460px] overflow-hidden rounded-[36px] border border-white/10 bg-gradient-to-br md:grid-cols-2 ${p.tone}`}
              style={{ top: 100 + i * 24 }}>
              <div className="flex flex-col justify-center p-8 sm:p-14">
                <span className="text-[15px] text-sun">0{i + 1}</span>
                <h2 className="display-md mt-3">{p.title}</h2>
                <p className="mt-5 max-w-md text-[17px] text-white/65">{p.text}</p>
              </div>
              <div className="relative min-h-[300px] bg-white/[.03]">{p.visual}</div>
            </article>
          ))}
        </div>
      </section>

      {/* PLANS */}
      <section className="px-5 py-24">
        <div className="mx-auto max-w-[1100px]">
          <h2 className="display-lg reveal text-center">Des formules flexibles pour vos achats</h2>
          <div className="mt-14 grid gap-6 md:grid-cols-2">
            <div className="reveal glass flex flex-col rounded-[32px] p-8 sm:p-10">
              <h3 className="display-md">Paiement en {terms.pay4.installments}, sans intérêts</h3>
              <p className="mt-4 text-[17px] text-white/65">L’option la plus simple quand vous avez juste besoin d’un peu de temps. Un versement aujourd’hui, puis toutes les deux semaines.</p>
              <div className="mt-8 flex gap-2">
                {[1, 2, 3, 4].map((n) => <div key={n} className={`flex-1 rounded-2xl p-3 text-center ${n === 1 ? 'bg-sun' : 'bg-white/5'}`}><div className="text-[13px] opacity-70">{n === 1 ? 'Auj.' : `Sem. ${(n - 1) * 2}`}</div><div className="font-display text-[18px]">50 $</div></div>)}
              </div>
              <Link to="/comment-ca-marche" className="mt-auto inline-flex items-center gap-2 pt-8 text-sun hover:gap-3">Voyez comment ça marche <ArrowRight className="size-4" /></Link>
            </div>
            <div className="reveal glass flex flex-col rounded-[32px] p-8 sm:p-10">
              <h3 className="display-md">Paiements mensuels</h3>
              <p className="mt-4 text-[17px] text-white/65">Plus de temps pour les achats importants : {terms.monthly.months.join(', ')} mois. Vos mensualités restent fixes et vous ne payez que ce que vous voyez au départ.</p>
              <div className="mt-8 flex items-end gap-2">
                {[40, 55, 70, 85, 100, 115].map((h, i) => <span key={i} className="flex-1 rounded-t-xl bg-gradient-to-t from-sun/30 to-sun" style={{ height: h }} />)}
              </div>
              <Link to="/comment-ca-marche" className="mt-auto inline-flex items-center gap-2 pt-8 text-sun hover:gap-3">Voyez comment ça marche <ArrowRight className="size-4" /></Link>
            </div>
          </div>
        </div>
      </section>

      {/* CALCULATOR */}
      <section id="calculer" className="scroll-mt-24 px-5 py-16">
        <div className="mx-auto grid max-w-[1100px] items-center gap-12 md:grid-cols-[1fr_1.2fr]">
          <div className="reveal">
            <h2 className="display-lg">Voyez ce que vous paierez, avant d’acheter</h2>
            <p className="mt-5 text-[18px] text-white/65">Faites glisser le montant et comparez les plans. Le total affiché est le total payé : rien ne s’ajoute ensuite.</p>
          </div>
          <div className="reveal"><Calculator /></div>
        </div>
      </section>

      {/* WHERE TO PAY */}
      <section id="ou-payer" className="scroll-mt-24 py-24">
        <div className="mx-auto max-w-[1240px] px-5">
          <h2 className="display-lg reveal max-w-2xl">Trouvez-nous là où vous aimez acheter</h2>
          <p className="reveal mt-5 max-w-xl text-[18px] text-white/65">Des achats du quotidien aux grands projets, {brand.name} est là quand vous êtes prêt à payer.</p>
        </div>
        <div className="mt-12 flex snap-x gap-5 overflow-x-auto px-5 pb-4 [scrollbar-width:none] sm:px-[max(20px,calc((100vw-1240px)/2+20px))]">
          {places.map((p) => (
            <div key={p.title} className="group relative h-[420px] w-[300px] shrink-0 snap-start overflow-hidden rounded-[32px]">
              <img src={p.img} alt="" loading="lazy" className="absolute inset-0 size-full object-cover transition duration-700 group-hover:scale-105" />
              <div className="absolute inset-0 bg-gradient-to-t from-night via-night/30 to-transparent" />
              <div className="absolute inset-x-0 bottom-0 p-6">
                <span className="grid size-11 place-items-center rounded-2xl bg-sun"><p.icon className="size-5" /></span>
                <div className="mt-4 font-display text-[24px]">{p.title}</div>
                <div className="text-[15px] text-white/70">{p.sub}</div>
              </div>
            </div>
          ))}
        </div>
      </section>

      {/* MOBILE MONEY BAND */}
      <section className="px-5 pb-28">
        <div className="reveal relative mx-auto max-w-[1100px] overflow-hidden rounded-[36px] bg-sun px-8 py-14 text-center sm:px-16">
          <span className="glow -left-20 -top-20 h-72 w-72 bg-white/30" />
          <h2 className="display-lg relative">Vos échéances, prélevées automatiquement</h2>
          <p className="relative mx-auto mt-4 max-w-xl text-[18px] text-white/85">Associez M-Pesa, Orange Money, Airtel Money ou votre carte. Un rappel la veille, et c’est réglé.</p>
          <div className="relative mt-8 flex flex-wrap justify-center gap-3">
            {['mpesa.svg', 'orange-money.svg', 'airtel.svg', 'visa.png', 'mastercard.png'].map((f) => (
              <span key={f} className="grid h-14 w-24 place-items-center rounded-2xl bg-white"><img src={`/logos/${f}`} alt="" className="max-h-8 max-w-16" /></span>
            ))}
          </div>
          <Link to="/inscription" className="btn-dark relative mt-10">Créer un compte</Link>
        </div>
      </section>
    </>
  )
}

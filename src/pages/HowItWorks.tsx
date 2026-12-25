import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { BadgeCheck, CheckCircle2, Repeat, ShieldCheck } from 'lucide-react'
import { brand, terms } from '../config/brand'
import { Faq, ScheduleCard, money, useReveal } from '../components/kit'

const steps = [
  { title: `Choisissez ${brand.name} au paiement`, text: `Chez les marchands partenaires, sélectionnez ${brand.name} et entrez quelques informations. Vérifier votre admissibilité n’a aucune conséquence sur votre dossier.` },
  { title: 'Vérifiez et confirmez', text: 'Choisissez votre plan, voyez votre échéancier et le total exact, puis terminez votre achat.' },
  { title: 'Le prélèvement automatique s’occupe du reste', text: 'Vos versements sont prélevés sur le Mobile Money ou la carte associés. Une chose de moins à gérer.' },
]

/* Phone mock whose screen follows the selected step. */
function Phone({ step }: { step: number }) {
  return (
    <div className="relative mx-auto h-[560px] w-[290px] rounded-[48px] border-[10px] border-[#1d1f30] bg-paper text-ink shadow-[0_40px_120px_rgba(0,0,0,.6)]">
      <span className="absolute left-1/2 top-2 h-6 w-24 -translate-x-1/2 rounded-full bg-[#1d1f30]" />
      <div key={step} className="anim-fade flex h-full flex-col p-5 pt-12">
        {step === 0 && (
          <>
            <div className="text-[13px] text-muted">Panier · Goblaire Airlines</div>
            <div className="mt-1 font-display text-[22px]">Kinshasa → Dubaï</div>
            <div className="mt-1 text-[15px]">{money(640)}</div>
            <div className="mt-6 text-[13px] font-medium">Mode de paiement</div>
            {['Carte bancaire', 'Mobile Money', brand.name].map((l, i) => (
              <div key={l} className={`mt-2 flex items-center justify-between rounded-2xl border p-3.5 text-[14px] ${i === 2 ? 'border-sun bg-tint' : 'border-line bg-white'}`}>
                {l}{i === 2 && <span className="rounded-full bg-sun px-2 py-0.5 text-[11px] text-white">4 × {money(160)}</span>}
              </div>
            ))}
            <div className="mt-auto rounded-full bg-sun py-3 text-center text-[15px] text-white">Continuer</div>
          </>
        )}
        {step === 1 && (
          <>
            <div className="font-display text-[22px]">Choisissez votre plan</div>
            {[[`4 × ${money(160)}`, 'Toutes les 2 semaines · 0 %'], [`3 × ${money(219.4)}`, 'Mensuel · exemple 15 % TAP'], [`6 × ${money(111.4)}`, 'Mensuel · exemple 15 % TAP']].map(([a, b], i) => (
              <div key={a} className={`mt-3 rounded-2xl border p-4 ${i === 0 ? 'border-sun bg-tint' : 'border-line bg-white'}`}>
                <div className="text-[16px] font-medium">{a}</div>
                <div className="text-[13px] text-muted">{b}</div>
              </div>
            ))}
            <div className="mt-4 rounded-2xl bg-white p-4 text-[13px]">
              <div className="flex justify-between"><span className="text-muted">Total</span><span>{money(640)}</span></div>
              <div className="mt-1 flex justify-between"><span className="text-muted">Intérêts</span><span className="text-leaf">0,00 $</span></div>
            </div>
            <div className="mt-auto rounded-full bg-sun py-3 text-center text-[15px] text-white">Confirmer</div>
          </>
        )}
        {step === 2 && (
          <div className="flex h-full flex-col items-center">
            <CheckCircle2 className="size-12 text-leaf" />
            <div className="mt-2 font-display text-[20px]">C’est réglé</div>
            <ScheduleCard amount={640} paid={1} title="Kinshasa → Dubaï" className="mt-4 w-full scale-[.92] shadow-none" />
          </div>
        )}
      </div>
    </div>
  )
}

export default function HowItWorks() {
  useReveal()
  const [step, setStep] = useState(0)
  const [auto, setAuto] = useState(true)
  useEffect(() => {
    if (!auto) return
    const t = setInterval(() => setStep((s) => (s + 1) % steps.length), 4500)
    return () => clearInterval(t)
  }, [auto])

  return (
    <>
      <section className="relative overflow-hidden px-5 pb-24 pt-[180px] text-center">
        <span className="glow -right-32 top-20 h-[600px] w-[600px] bg-sun/25" />
        <span className="glow -left-40 top-80 h-[400px] w-[500px] bg-[#7A3CFF]/20" />
        <h1 className="display-xl anim-rise relative mx-auto max-w-[900px]">Votre premier achat en quelques minutes</h1>
        <p className="anim-rise-2 relative mx-auto mt-6 max-w-xl text-[19px] text-white/70">Voici à quoi vous attendre quand vous payez avec {brand.name}.</p>
        <p className="anim-rise-3 relative mt-3 text-[14px] text-white/45">Sous réserve d’admissibilité</p>
      </section>

      <section className="px-5 py-16">
        <div className="mx-auto max-w-[1100px]">
          <h2 className="display-lg reveal">Payez en toute confiance, à chaque étape</h2>
          <div className="mt-14 grid items-center gap-14 md:grid-cols-2">
            <ol className="space-y-4">
              {steps.map((s, i) => (
                <li key={s.title}>
                  <button onClick={() => { setStep(i); setAuto(false) }} aria-current={step === i}
                    className={`w-full rounded-[26px] p-6 text-left transition ${step === i ? 'glass' : 'opacity-50 hover:opacity-80'}`}>
                    <div className="flex items-center gap-3">
                      <span className={`grid size-8 place-items-center rounded-full text-[15px] ${step === i ? 'bg-sun' : 'bg-white/10'}`}>{i + 1}</span>
                      <span className="font-display text-[21px]">{s.title}</span>
                    </div>
                    {step === i && <p className="anim-fade mt-3 pl-11 text-[16px] text-white/70">{s.text}</p>}
                    {step === i && auto && <span key={`bar-${i}`} className="ml-11 mt-4 block h-0.5 origin-left bg-sun" style={{ animation: 'grow 4.5s linear both' }} />}
                  </button>
                </li>
              ))}
            </ol>
            <Phone step={step} />
          </div>
        </div>
        <style>{'@keyframes grow{from{transform:scaleX(0)}to{transform:scaleX(1)}}'}</style>
      </section>

      <section className="px-5 py-24">
        <div className="mx-auto grid max-w-[1100px] gap-5 md:grid-cols-3">
          {[
            [ShieldCheck, 'Pas de frais de retard', 'Un versement manqué ne fait pas grimper votre total. On vous contacte pour trouver une solution.'],
            [Repeat, 'Payez en avance', 'Réglez une échéance ou tout le solde quand vous voulez, sans pénalité.'],
            [BadgeCheck, 'Le total, dès le départ', `En ${terms.pay4.installments} fois : 0 % d’intérêt. En mensuel : le coût total s’affiche avant de confirmer.`],
          ].map(([Icon, t, d]) => {
            const I = Icon as typeof ShieldCheck
            return (
              <div key={t as string} className="reveal glass rounded-[28px] p-8">
                <I className="size-7 text-sun" />
                <h3 className="mt-5 font-display text-[22px]">{t as string}</h3>
                <p className="mt-2 text-[16px] text-white/65">{d as string}</p>
              </div>
            )
          })}
        </div>
      </section>

      <section id="aide" className="scroll-mt-24 px-5 py-16">
        <div className="mx-auto max-w-[900px]">
          <h2 className="display-lg reveal">Trouvez des réponses quand vous en avez besoin</h2>
          <div className="reveal mt-10">
            <Faq items={[
              { q: `Qui peut utiliser ${brand.name} ?`, a: 'Toute personne majeure résidant en RDC, avec une pièce d’identité valide et un compte Mobile Money ou une carte à son nom. L’accord dépend de chaque achat.' },
              { q: 'Est-ce que la demande affecte mon dossier ?', a: 'Non. Voir vos plans et vérifier votre admissibilité n’a aucune conséquence.' },
              { q: 'Comment sont prélevés les versements ?', a: 'Automatiquement sur le moyen de paiement associé : M-Pesa, Orange Money, Airtel Money ou carte. Vous recevez un rappel par SMS la veille.' },
              { q: 'Que se passe-t-il si je rate un versement ?', a: 'Pas de frais de retard. Nous vous prévenons et vous pouvez régler depuis votre compte. Des retards répétés peuvent limiter vos prochains achats.' },
              { q: 'Puis-je rembourser plus tôt ?', a: 'Oui, à tout moment et sans pénalité.' },
              { q: 'Et si je retourne mon achat ?', a: 'Une fois le remboursement validé par le marchand, votre plan est ajusté et les sommes déjà payées vous sont rendues.' },
            ]} />
          </div>
          <div className="reveal mt-12 flex flex-wrap items-center justify-between gap-5 rounded-[28px] bg-night-2 p-8">
            <div>
              <div className="font-display text-[22px]">Besoin d’aide ?</div>
              <div className="text-[16px] text-white/60">Notre équipe à {brand.city} vous répond.</div>
            </div>
            <Link to="/aide" className="btn-sun">Centre d’aide</Link>
          </div>
        </div>
      </section>
    </>
  )
}

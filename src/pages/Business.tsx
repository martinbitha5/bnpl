import { useState } from 'react'
import { Blocks, CalendarRange, CheckCircle2, Gauge, Percent, ShieldCheck, Store, Wallet, Zap } from 'lucide-react'
import { brand, terms } from '../config/brand'
import { Calculator, useReveal } from '../components/kit'

const sectors = ['Voyage et aérien', 'Électronique et téléphonie', 'Éducation', 'Maison et équipement', 'Énergie solaire', 'Santé', 'Mode et beauté', 'Automobile', 'Autre']
const revenue = ['< 50 000 $', '50 000 – 250 000 $', '250 000 $ – 1 M$', '1 – 5 M$', '> 5 M$']
const basket = ['< 100 $', '100 – 250 $', '250 – 500 $', '500 – 1 000 $', '> 1 000 $']
const channel = ['Boutique physique uniquement', 'Site web', 'WhatsApp / réseaux sociaux', 'Application mobile', 'Plusieurs canaux']

const field = 'w-full rounded-xl border border-line bg-white px-4 py-3.5 text-[16px] text-ink outline-none transition placeholder:text-muted focus:border-sun focus:ring-4 focus:ring-sun/15'

/* Lead form. No backend yet: it validates and shows a confirmation locally.
 * Connect it to your CRM or a Supabase table before launch. */
function LeadForm({ id }: { id?: string }) {
  const [sent, setSent] = useState(false)
  if (sent) return (
    <div id={id} className="anim-fade grid min-h-[420px] place-items-center rounded-[28px] bg-white p-8 text-center text-ink shadow-2xl">
      <div>
        <CheckCircle2 className="mx-auto size-12 text-leaf" />
        <div className="mt-4 font-display text-[26px]">Merci, c’est noté</div>
        <p className="mt-2 text-[16px] text-muted">Un conseiller {brand.name} vous recontacte sous 48 h.</p>
      </div>
    </div>
  )
  return (
    <form id={id} onSubmit={(e) => { e.preventDefault(); setSent(true) }}
      className="scroll-mt-28 rounded-[28px] bg-white p-6 text-ink shadow-2xl sm:p-8">
      <div className="grid gap-3 sm:grid-cols-2">
        <input required className={field} placeholder="Prénom" autoComplete="given-name" aria-label="Prénom" />
        <input required className={field} placeholder="Nom de famille" autoComplete="family-name" aria-label="Nom de famille" />
        <input required type="email" className={field} placeholder="Adresse e-mail" autoComplete="email" aria-label="Adresse e-mail" />
        <input className={field} placeholder="Site web ou page" aria-label="Site web" />
        <input required type="tel" className={field} placeholder="Téléphone" autoComplete="tel" aria-label="Téléphone" />
        <select required defaultValue="" className={field} aria-label="Secteur d’activité">
          <option value="" disabled>Secteur d’activité</option>{sectors.map((s) => <option key={s}>{s}</option>)}
        </select>
        <select required defaultValue="" className={field} aria-label="Chiffre d’affaires annuel">
          <option value="" disabled>Chiffre d’affaires annuel</option>{revenue.map((s) => <option key={s}>{s}</option>)}
        </select>
        <select required defaultValue="" className={field} aria-label="Panier moyen">
          <option value="" disabled>Panier moyen</option>{basket.map((s) => <option key={s}>{s}</option>)}
        </select>
        <select required defaultValue="" className={`${field} sm:col-span-2`} aria-label="Canal de vente">
          <option value="" disabled>Où vendez-vous ?</option>{channel.map((s) => <option key={s}>{s}</option>)}
        </select>
      </div>
      <label className="mt-5 flex gap-3 text-[13px] leading-relaxed text-muted">
        <input type="checkbox" className="mt-0.5 size-4 shrink-0 accent-sun" />
        J’accepte de recevoir des e-mails, appels et messages de {brand.name} au sujet de ses services. Je peux retirer mon accord à tout moment. Mes informations ne sont pas partagées en dehors de {brand.parent}.
      </label>
      <button className="btn-sun mt-6 w-full">Commencer</button>
    </form>
  )
}

export default function Business() {
  useReveal()
  return (
    <div className="bg-white text-ink">
      {/* HERO */}
      <section className="relative overflow-hidden bg-sun px-5 pb-20 pt-[130px] text-white">
        <span className="glow -left-40 top-10 h-[500px] w-[500px] bg-white/25" />
        <span className="glow -bottom-40 right-0 h-[400px] w-[700px] bg-[#B83A00]/50" />
        <div className="relative mx-auto grid max-w-[1240px] items-start gap-12 lg:grid-cols-[1fr_560px]">
          <div className="lg:pt-10">
            <h1 className="display-xl anim-rise">Pour votre entreprise, un « achetez maintenant, payez plus tard » plus intelligent</h1>
            <p className="anim-rise-2 mt-7 max-w-xl text-[19px] text-white/90">
              {brand.name} offre à vos clients une façon plus simple de payer, sans frais cachés. Proposez des plans flexibles pour
              attirer plus de clients et augmenter le panier moyen. Vous êtes payé en entier, nous gérons les échéances.
            </p>
          </div>
          <div className="anim-rise-3"><LeadForm /></div>
        </div>
      </section>

      {/* BENEFITS */}
      <section id="avantages" className="scroll-mt-24 px-5 py-24">
        <div className="mx-auto max-w-[1240px]">
          <h2 className="display-lg reveal">Les avantages de {brand.name}</h2>
          <div className="mt-12 grid gap-5 md:grid-cols-3">
            {[
              ['100 %', 'payé d’avance', `Vous recevez le montant total de la vente sous ${terms.payoutDays}. Votre versement ne dépend pas des remboursements du client.`],
              [`${terms.pay4.installments} à ${Math.max(...terms.monthly.months)}`, 'versements possibles', `De ${terms.pay4.min} $ à ${terms.monthly.max.toLocaleString('fr-FR')} $ par achat : la bonne offre pour chaque panier.`],
              ['3', 'moyens de prélèvement', 'M-Pesa, Orange Money et Airtel Money, en plus des cartes Visa et Mastercard.'],
            ].map(([n, l, d]) => (
              <div key={l} className="reveal rounded-[28px] bg-paper p-8">
                <div className="font-display text-[64px] font-light leading-none tracking-[-0.05em] text-sun">{n}</div>
                <div className="mt-2 font-display text-[20px]">{l}</div>
                <p className="mt-3 text-[16px] text-muted">{d}</p>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* SPLIT BLOCKS */}
      <section className="px-5 py-10">
        <div className="mx-auto max-w-[1240px] space-y-6">
          {[
            ['Atteignez vos objectifs de ventes', `Montrez la bonne offre au bon moment : sur la fiche produit, au panier et en caisse. Plusieurs durées pour les achats de ${terms.pay4.min} $ à ${terms.monthly.max.toLocaleString('fr-FR')} $.`, 'photo-1556742049-0cfed4f6a45d'],
            ['Accélérez l’acquisition de clients', `Faites découvrir votre entreprise aux clients ${brand.name} grâce à notre annuaire de marchands, nos campagnes SMS et e-mail et nos réseaux sociaux.`, 'photo-1521791136064-7986c2920216'],
            ['Faites revenir vos clients', 'Des paiements souples rendent l’achat plus facile, et un client satisfait revient. Les plans flexibles renforcent la fidélité.', 'photo-1556740758-90de374c12ad'],
          ].map(([t, d, img], i) => (
            <div key={t} className={`reveal grid items-center gap-8 overflow-hidden rounded-[32px] bg-paper md:grid-cols-2 ${i % 2 ? 'md:[&>img]:order-2' : ''}`}>
              <img src={`https://images.unsplash.com/${img}?auto=format&fit=crop&w=900&q=70`} alt="" loading="lazy" className="h-full max-h-[380px] w-full object-cover" />
              <div className="p-8 sm:p-12">
                <h3 className="display-md">{t}</h3>
                <p className="mt-4 text-[17px] text-muted">{d}</p>
              </div>
            </div>
          ))}
        </div>
      </section>

      {/* ACCELERATORS (dark) */}
      <section className="mt-20 bg-night px-5 py-24 text-white">
        <div className="mx-auto max-w-[1240px]">
          <h2 className="display-lg reveal max-w-3xl">Amplifiez vos résultats avec nos accélérateurs de ventes</h2>
          <div className="mt-12 grid gap-6 lg:grid-cols-[1.3fr_1fr]">
            <div className="reveal glass rounded-[32px] p-8 sm:p-10">
              <Zap className="size-8 text-sun" />
              <h3 className="display-md mt-5">Caisse adaptative</h3>
              <p className="mt-4 text-[17px] text-white/65">Toutes les options dans une seule vue : {terms.pay4.installments} versements sans intérêts toutes les 2 semaines, ou des durées plus longues jusqu’à {Math.max(...terms.monthly.months)} mois. Le client choisit, vous encaissez.</p>
              <div className="mt-8"><Calculator /></div>
            </div>
            <div className="grid gap-4">
              {[
                [CalendarRange, 'Plans de plus longue durée', 'Pour les gros achats, dans le respect du budget du client.'],
                [Percent, '0 % TAP', 'Une offre à proposer en permanence ou le temps d’une promotion.'],
                [Gauge, 'Préqualification', 'Vos clients connaissent leur pouvoir d’achat avant même de choisir.'],
                [Store, 'Omnicanal', 'En ligne, en boutique, par lien de paiement WhatsApp.'],
              ].map(([Icon, t, d]) => {
                const I = Icon as typeof Zap
                return (
                  <div key={t as string} className="reveal glass flex gap-4 rounded-[24px] p-6">
                    <I className="size-6 shrink-0 text-sun" />
                    <div><div className="font-display text-[19px]">{t as string}</div><p className="mt-1 text-[15px] text-white/60">{d as string}</p></div>
                  </div>
                )
              })}
            </div>
          </div>
        </div>
      </section>

      {/* HOW IT WORKS FOR MERCHANTS */}
      <section id="integration" className="scroll-mt-24 px-5 py-24">
        <div className="mx-auto max-w-[1240px]">
          <h2 className="display-lg reveal">Comment ça marche ?</h2>
          <div className="mt-12 grid gap-5 sm:grid-cols-2 lg:grid-cols-4">
            {[
              [Blocks, 'Des options sur mesure', 'Choisissez les plans qui conviennent à votre activité : paiement en 4, mensualités longues, 0 % TAP.'],
              [ShieldCheck, 'Des risques minimisés', 'La vérification des clients et la décision de crédit sont prises par Goblaire Pay et ses prêteurs partenaires : vous n’avez rien à gérer.'],
              [Wallet, 'Des paiements fluides', `Le montant de la vente vous est versé sous ${terms.payoutDays}.`],
              [Zap, 'Une intégration simple', 'Lien de paiement, bouton pour votre site ou API : on vous accompagne jusqu’au lancement.'],
            ].map(([Icon, t, d]) => {
              const I = Icon as typeof Zap
              return (
                <div key={t as string} className="reveal rounded-[28px] border border-line p-7">
                  <span className="grid size-12 place-items-center rounded-2xl bg-tint text-sun"><I className="size-6" /></span>
                  <h3 className="mt-5 font-display text-[21px]">{t as string}</h3>
                  <p className="mt-2 text-[16px] text-muted">{d as string}</p>
                </div>
              )
            })}
          </div>
        </div>
      </section>

      <section className="px-5 pb-10">
        <div className="reveal mx-auto max-w-[1000px] text-center">
          <h2 className="display-lg">Des clients satisfaits, c’est notre raison d’être</h2>
          <p className="mx-auto mt-5 max-w-2xl text-[18px] text-muted">Pas de frais de retard, des plans flexibles, une transparence totale. Nous voulons donner à vos clients une façon pratique de payer, qui les aide à passer à l’achat sans mettre en danger leur budget.</p>
        </div>
      </section>

      {/* CONTACT */}
      <section className="px-5 py-24">
        <div className="mx-auto grid max-w-[1240px] items-center gap-12 rounded-[40px] bg-sun p-8 text-white sm:p-14 lg:grid-cols-[1fr_560px]">
          <div>
            <h2 className="display-lg">Parlez-nous de vous, on vous recontacte</h2>
            <p className="mt-5 text-[18px] text-white/90">Ou écrivez-nous à <a href={`mailto:${brand.email}`} className="underline">{brand.email}</a>.</p>
          </div>
          <LeadForm id="contact" />
        </div>
      </section>
    </div>
  )
}

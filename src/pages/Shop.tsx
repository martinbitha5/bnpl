import { Link } from 'react-router-dom'
import { ArrowUpRight, GraduationCap, HeartPulse, Plane, Smartphone, Store, Sun } from 'lucide-react'
import { brand } from '../config/brand'
import { money } from '../components/kit'

const u = (id: string, w = 700) => `https://images.unsplash.com/${id}?auto=format&fit=crop&w=${w}&q=70`

/* Partner directory, as on the reference "shopping" page: sections of merchant cards.
 * A live partner card opens the merchant's own site in a NEW TAB.
 * Add each real partner here once the contract is signed (live: true + url + logo). */
type Card = { name: string; img: string; url?: string; logo?: React.ReactNode; live?: boolean }

const airlines: Card = {
  name: 'Goblaire Airlines', url: brand.airlinesUrl, live: true, img: u('photo-1436491865332-7a61a109cc05'),
  logo: <span className="grid size-full place-items-center rounded-full bg-[#0B1B3A] text-white"><Plane className="size-5" /></span>,
}
const soon = (name: string, img: string): Card => ({ name, img })

const sections: { title: string; icon: typeof Plane; cards: Card[] }[] = [
  { title: 'Sélectionné pour vous', icon: Store, cards: [airlines, soon('Téléphones et électronique', u('photo-1511707171634-5f897ff02aa9')), soon('Kits solaires', u('photo-1509391366360-2e959784a276')), soon('Électroménager', u('photo-1556911220-bff31c812dba'))] },
  { title: 'Voyages', icon: Plane, cards: [airlines, soon('Hôtels', u('photo-1566073771259-6a8506099945')), soon('Location de voitures', u('photo-1449965408869-eaa3f722e40d')), soon('Agences partenaires', u('photo-1488646953014-85cb44e25828'))] },
  { title: 'Électronique', icon: Smartphone, cards: [soon('Smartphones', u('photo-1511707171634-5f897ff02aa9')), soon('Ordinateurs', u('photo-1496181133206-80ce9b88a853')), soon('Télévisions', u('photo-1593359677879-a4bb92f829d1')), soon('Accessoires', u('photo-1505740420928-5e560c06d30e'))] },
  { title: 'Maison et énergie', icon: Sun, cards: [soon('Kits solaires', u('photo-1509391366360-2e959784a276')), soon('Meubles', u('photo-1555041469-a586c61ea9bc')), soon('Électroménager', u('photo-1556911220-bff31c812dba')), soon('Groupes électrogènes', u('photo-1621905252507-b35492cc74b4'))] },
  { title: 'Tout le reste sur votre liste', icon: GraduationCap, cards: [soon('Écoles et universités', u('photo-1503676260728-1c00da094a0b')), soon('Santé et optique', u('photo-1576091160550-2173dba999ef')), soon('Mode', u('photo-1445205170230-053b83016050')), soon('Motos', u('photo-1558981806-ec527fa84c39'))] },
]

function MerchantCard({ c }: { c: Card }) {
  const body = (
    <>
      <div className="relative aspect-[16/9] overflow-hidden rounded-[18px] bg-paper">
        <img src={c.img} alt="" loading="lazy" className={`size-full object-cover transition duration-700 group-hover:scale-105 ${c.live ? '' : 'opacity-60 grayscale-[.4]'}`} />
        <span className="absolute bottom-3 left-3 grid size-12 place-items-center overflow-hidden rounded-full bg-white p-0.5 shadow-md">
          {c.logo ?? <span className="grid size-full place-items-center rounded-full bg-paper text-muted"><Store className="size-5" /></span>}
        </span>
        {!c.live && <span className="absolute right-3 top-3 rounded-full bg-white/90 px-2.5 py-1 text-[12px] font-medium text-ink">Bientôt</span>}
        {c.live && <span className="absolute right-3 top-3 grid size-8 place-items-center rounded-full bg-white/90 text-ink opacity-0 transition group-hover:opacity-100"><ArrowUpRight className="size-4" /></span>}
      </div>
      <div className="mt-2.5 text-[15px] font-medium">{c.name}</div>
      {!c.live && <div className="text-[13px] text-muted">Vous vendez ici ? Devenez partenaire</div>}
    </>
  )
  // Live partners open their own site in a new tab; placeholders lead to the merchant sign-up form.
  return c.live
    ? <a href={c.url} target="_blank" rel="noopener noreferrer" className="group block" aria-label={`${c.name} (s’ouvre dans un nouvel onglet)`}>{body}</a>
    : <Link to="/entreprises#contact" className="group block">{body}</Link>
}

/* Right-hand visual: a checkout where Goblaire Pay is selected. */
function CheckoutMock() {
  return (
    <div className="relative mx-auto w-full max-w-[460px] overflow-hidden rounded-[28px] bg-gradient-to-b from-[#3a1c0c] via-[#7a3410] to-sun p-8">
      <div className="glass mx-auto rounded-[22px] p-5">
        <div className="mx-auto w-fit rounded-full bg-sun px-4 py-1 text-[13px] font-medium">Paiement</div>
        <div className="mt-4 flex items-center gap-3 border-b border-white/15 pb-4">
          <span className="grid size-12 place-items-center rounded-xl bg-white/10"><Plane className="size-6" /></span>
          <div className="flex-1"><div className="text-[16px] font-medium">Kinshasa → Dubaï</div><div className="text-[13px] text-white/60">Aller-retour · 1 adulte</div></div>
          <div className="text-[15px]">{money(640)}</div>
        </div>
        <div className="mt-4 flex items-center gap-3 rounded-xl px-2 py-2 text-[15px] text-white/75">
          <span className="size-4 rounded-full border-2 border-white/60" /> Mobile Money
          <span className="ml-auto flex gap-1">{['mpesa.svg', 'orange-money.svg', 'airtel.svg'].map((f) => <span key={f} className="rounded bg-white px-1"><img src={`/logos/${f}`} alt="" className="h-3.5" /></span>)}</span>
        </div>
        <div className="mt-2 flex items-center gap-3 rounded-xl bg-white px-3 py-3 text-ink">
          <span className="grid size-4 place-items-center rounded-full border-2 border-ink"><span className="size-1.5 rounded-full bg-ink" /></span>
          <span className="text-[15px] font-medium leading-tight">Payer en plusieurs fois<br /><span className="text-[13px] font-normal text-muted">4 × {money(160)}, sans intérêts</span></span>
          <span className="ml-auto font-display text-[15px] font-medium text-sun">goblaire<span className="font-light">pay</span></span>
        </div>
      </div>
      <p className="mt-5 text-center text-[12px] text-white/70">À titre d’illustration seulement</p>
    </div>
  )
}

export default function Shop() {
  return (
    <div className="bg-white text-ink">
      <section className="relative overflow-hidden rounded-b-[28px] bg-night px-5 pb-16 pt-[150px] text-white">
        <span className="glow -left-40 top-20 h-[420px] w-[520px] bg-sun/15" />
        <div className="relative mx-auto grid max-w-[1240px] items-center gap-12 md:grid-cols-2">
          <div>
            <h1 className="display-xl anim-rise">Choisissez {brand.name} au moment de payer</h1>
            <p className="anim-rise-2 mt-6 max-w-md text-[18px] text-white/75">
              Transformez vos achats en petits versements, avec un plan adapté à votre budget. Choisissez {brand.name} à la caisse pour voir vos options, sans frais cachés.
            </p>
            <div className="anim-rise-3 mt-8 flex flex-wrap gap-3">
              <Link to="/comment-ca-marche" className="btn-light !py-3 !text-[15px]">Comment ça marche ?</Link>
              <a href="/inscription" target="_blank" rel="noopener" className="btn-ghost !py-3 !text-[15px]">Créer un compte</a>
            </div>
          </div>
          <div className="anim-rise-2"><CheckoutMock /></div>
        </div>
      </section>

      <div className="px-5 pb-24">
        <div className="mx-auto max-w-[1240px]">
          {sections.map((s) => (
            <section key={s.title} className="pt-16">
              <h2 className="font-display text-[32px] font-normal tracking-[-0.02em]">{s.title}</h2>
              <div className="mt-6 grid grid-cols-2 gap-x-5 gap-y-8 lg:grid-cols-4">
                {s.cards.map((c) => <MerchantCard key={c.name + s.title} c={c} />)}
              </div>
            </section>
          ))}

          <section className="mt-20 flex flex-wrap items-center justify-between gap-6 rounded-[28px] bg-paper p-8 sm:p-10">
            <div className="flex items-center gap-4">
              <span className="grid size-14 place-items-center rounded-2xl bg-tint text-sun"><HeartPulse className="size-6" /></span>
              <div>
                <div className="font-display text-[24px]">Vous êtes marchand ?</div>
                <p className="text-[16px] text-muted">Proposez {brand.name} à vos clients et apparaissez sur cette page.</p>
              </div>
            </div>
            <Link to="/entreprises#contact" className="btn-dark !py-3 !text-[15px]">Devenir partenaire</Link>
          </section>
        </div>
      </div>
    </div>
  )
}

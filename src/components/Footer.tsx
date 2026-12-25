import { useState } from 'react'
import { ChevronDown } from 'lucide-react'
import { brand, terms } from '../config/brand'
import { Logo } from './Logo'
import { SmartLink } from './Nav'

const cols: { title: string; links: (string | number)[][] }[] = [
  { title: 'Consommateurs', links: [['Magasiner', '/magasiner'], ['Comment ça marche ?', '/comment-ca-marche'], ['Centre d’aide', '/aide', 1], ['Créer un compte', '/inscription', 1]] },
  { title: 'Pour les entreprises', links: [['Commencer', '/entreprises#contact'], ['Avantages', '/entreprises#avantages'], ['Intégration', '/entreprises#integration'], ['Soutien aux marchands', '/marchands/aide', 1], ['Développeurs', '/developpeurs', 1],['Connexion marchand', '/marchands/connexion', 1]] },
  { title: `À propos de ${brand.parent}`, links: [['Goblaire Airlines', '/magasiner'], ['Sécurité', '/aide/sujet/securite'], ['Conditions d’utilisation', '/aide/article/conditions-utilisation'], ['Nous joindre', '/aide/nous-joindre']] },
]

export function Footer({ light = false }: { light?: boolean }) {
  const [open, setOpen] = useState<number | null>(null)
  const sub = light ? 'text-muted' : 'text-white/55'
  return (
    <footer className={`border-t px-5 pb-10 pt-16 ${light ? 'border-line bg-white text-ink' : 'border-white/5 bg-night text-white'}`}>
      <div className="mx-auto max-w-[1240px]">
        <div className="grid gap-10 md:grid-cols-[1.2fr_repeat(3,1fr)]">
          <div>
            <Logo dark={light} />
            <p className={`mt-4 max-w-xs text-[15px] ${sub}`}>Achetez maintenant, payez en plusieurs fois. Pensé à {brand.city}, pour la RDC.</p>
          </div>
          {cols.map((c, i) => (
            <div key={c.title}>
              <button onClick={() => setOpen(open === i ? null : i)} className="flex w-full items-center justify-between text-left text-[15px] font-medium md:pointer-events-none">
                {c.title} <ChevronDown className={`size-4 transition md:hidden ${open === i ? 'rotate-180' : ''}`} />
              </button>
              <ul className={`mt-3 space-y-2 text-[15px] ${light ? 'text-muted' : 'text-white/60'} ${open === i ? 'block' : 'hidden md:block'}`}>
                {c.links.map(([l, to, nt]) => <li key={l}><SmartLink item={{ label: String(l), to: String(to), newTab: !!nt }} className={light ? 'hover:text-ink' : 'hover:text-white'} /></li>)}
              </ul>
            </div>
          ))}
        </div>

        <p className={`mt-14 max-w-4xl text-[13px] leading-relaxed ${light ? 'text-muted' : 'text-white/45'}`}>
          Les options de paiement de {brand.name} sont soumises à une vérification d’admissibilité et dépendent du montant de l’achat,
          du marchand et des modalités choisies. Le paiement en {terms.pay4.installments} fois est sans intérêts. Les paiements mensuels peuvent
          comporter des frais de crédit, toujours affichés avant que vous confirmiez. Par exemple, un achat de 200 $ peut être réparti en
          4 versements de 50 $ toutes les deux semaines. Les plans sont financés par des prêteurs partenaires (banque et institutions de microfinance) ; {brand.name} n’accorde pas de crédit lui-même. Noms des partenaires, conditions et taux à confirmer avant le lancement.
        </p>
        <div className={`mt-6 flex flex-wrap gap-x-6 gap-y-2 text-[13px] ${sub}`}>
          <SmartLink item={{ label: 'Confidentialité', to: '/aide/article/politique-confidentialite' }} className="hover:underline" />
          <SmartLink item={{ label: 'Modalités', to: '/aide/article/conditions-utilisation' }} className="hover:underline" />
          <span>© {brand.year} {brand.parent}. Tous droits réservés.</span>
        </div>
      </div>
    </footer>
  )
}

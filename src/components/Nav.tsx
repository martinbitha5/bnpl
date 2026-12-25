import { useEffect, useState } from 'react'
import { Link, NavLink, useLocation } from 'react-router-dom'
import { Globe, Menu, Search, X } from 'lucide-react'
import { Logo } from './Logo'

export type Variant = 'consumer' | 'merchant' | 'help' | 'merchantHelp'
type Item = { to: string; label: string; newTab?: boolean }

/* Same link behaviour as the reference site: separate spaces (help centres, account,
 * merchant dashboard) open in a NEW TAB; pages of the main site stay in the same tab. */
const menus: Record<Variant, Item[]> = {
  consumer: [
    { to: '/magasiner', label: 'Magasiner' },
    { to: '/comment-ca-marche', label: 'Comment ça marche ?' },
    { to: '/aide', label: 'Centre d’aide', newTab: true },
  ],
  merchant: [{ to: '/marchands/aide', label: 'Soutien aux marchands', newTab: true }],
  help: [],
  merchantHelp: [],
}
const actions: Record<Variant, { secondary: Item; primary: Item }> = {
  consumer: { secondary: { to: '/connexion', label: 'Se connecter', newTab: true }, primary: { to: '/inscription', label: 'Créer un compte', newTab: true } },
  merchant: { secondary: { to: '/marchands/connexion', label: 'Connexion', newTab: true }, primary: { to: '/entreprises#contact', label: 'Créer un compte' } },
  help: { secondary: { to: '/connexion', label: 'Se connecter', newTab: true }, primary: { to: '/aide/nous-joindre', label: 'Nous joindre' } },
  merchantHelp: { secondary: { to: '/marchands/connexion', label: 'Connexion', newTab: true }, primary: { to: '/marchands/aide/demande', label: 'Envoyer une demande' } },
}

/* A link that opens in a new tab when asked to. */
export function SmartLink({ item, className, children }: { item: Item; className?: string; children?: React.ReactNode }) {
  return item.newTab
    ? <a href={item.to} target="_blank" rel="noopener" className={className}>{children ?? item.label}</a>
    : <Link to={item.to} className={className}>{children ?? item.label}</Link>
}

export function Nav({ variant }: { variant: Variant }) {
  const [open, setOpen] = useState(false)
  const [lang, setLang] = useState(false)
  const { pathname, hash } = useLocation()
  useEffect(() => { setOpen(false); setLang(false) }, [pathname, hash])

  const light = variant === 'merchant'
  const isHelp = variant === 'help' || variant === 'merchantHelp'
  const links = menus[variant]
  const { primary, secondary } = actions[variant]
  const pill = light
    ? 'bg-white/95 text-ink border-black/5 shadow-[0_8px_30px_rgba(0,0,0,.08)]'
    : isHelp ? 'bg-night text-white border-white/10 shadow-[0_8px_30px_rgba(14,15,26,.25)]' : 'bg-night-2/75 text-white border-white/10 shadow-[inset_0_1px_0_rgba(255,255,255,.08),0_8px_40px_rgba(0,0,0,.35)]'
  const item = 'rounded-full px-3.5 py-2 text-[15px] transition'

  return (
    <header className="fixed inset-x-0 top-0 z-50 px-3 sm:px-5">
      {/* Audience switch (same tab) */}
      {!isHelp && (
        <div className={`mx-auto hidden h-8 max-w-[1240px] items-center gap-5 px-2 text-[13px] md:flex ${light ? 'text-white' : 'text-white/85'}`}>
          <Link to="/" className={variant === 'consumer' ? 'font-medium underline underline-offset-4' : 'opacity-80 hover:opacity-100'}>Acheteurs</Link>
          <Link to="/entreprises" className={variant === 'merchant' ? 'font-medium underline underline-offset-4' : 'opacity-80 hover:opacity-100'}>Marchands</Link>
        </div>
      )}
      <nav className={`mx-auto mt-3 flex h-[60px] max-w-[1240px] items-center justify-between rounded-[20px] border px-4 backdrop-blur-xl sm:px-5 ${!isHelp ? 'md:mt-0' : ''} ${pill}`}>
        <div className="flex items-center gap-6">
          <Logo dark={light} />
          {variant === 'help' && <Link to="/aide" className="font-display text-[16px] font-medium">Centre d’aide</Link>}
          {variant === 'merchantHelp' && <Link to="/marchands/aide" className="font-display text-[16px] font-medium">Soutien aux marchands</Link>}
          <ul className="hidden items-center gap-0.5 lg:flex">
            {links.map((l) => (
              <li key={l.label}>
                {l.newTab
                  ? <SmartLink item={l} className={`${item} opacity-80 hover:opacity-100`} />
                  : <NavLink to={l.to} end className={({ isActive }) => `${item} ${isActive ? (light ? 'bg-ink/5' : 'bg-white/10') : 'opacity-80 hover:opacity-100'}`}>{l.label}</NavLink>}
              </li>
            ))}
          </ul>
        </div>
        <div className="flex items-center gap-1.5 sm:gap-2">
          {variant === 'help' && (
            <Link to="/aide#recherche" aria-label="Rechercher" className="grid size-10 place-items-center rounded-full opacity-80 hover:bg-white/10 hover:opacity-100"><Search className="size-5" /></Link>
          )}
          <div className="relative hidden sm:block">
            <button onClick={() => setLang((v) => !v)} aria-label="Langue" aria-expanded={lang} className="flex h-10 items-center gap-1 rounded-full px-2.5 opacity-80 hover:opacity-100">
              <Globe className="size-[18px]" /><span className="text-[13px]">FR</span>
            </button>
            {lang && (
              <div className="anim-fade absolute right-0 top-12 w-44 rounded-2xl border border-black/5 bg-white p-1.5 text-[15px] text-ink shadow-xl">
                <div className="rounded-xl bg-paper px-3 py-2">Français · RDC</div>
                <div className="px-3 py-2 text-muted">Lingala (bientôt)</div>
                <div className="px-3 py-2 text-muted">English (soon)</div>
              </div>
            )}
          </div>
          <SmartLink item={secondary} className={`hidden rounded-full px-3 py-2 text-[15px] sm:inline-flex ${light ? 'border border-ink/80 hover:bg-ink/5' : 'opacity-90 hover:opacity-100'}`} />
          <SmartLink item={primary} className={`rounded-full px-4 py-2 text-[15px] transition sm:px-5 ${light ? 'bg-sun text-white hover:bg-sun-2' : 'bg-white text-ink hover:bg-white/85'}`} />
          {links.length > 0 && (
            <button onClick={() => setOpen((o) => !o)} className="grid size-10 place-items-center rounded-full lg:hidden" aria-label="Menu" aria-expanded={open}>
              {open ? <X className="size-6" /> : <Menu className="size-6" />}
            </button>
          )}
        </div>
      </nav>
      {open && (
        <div className={`anim-fade mx-auto mt-2 max-w-[1240px] rounded-[20px] border p-3 backdrop-blur-xl lg:hidden ${pill}`}>
          <div className="mb-2 flex gap-2 px-2 text-[14px] md:hidden">
            <Link to="/" className={`rounded-full px-3 py-1.5 ${variant === 'consumer' ? 'bg-sun text-white' : 'opacity-70'}`}>Acheteurs</Link>
            <Link to="/entreprises" className={`rounded-full px-3 py-1.5 ${variant === 'merchant' ? 'bg-sun text-white' : 'opacity-70'}`}>Marchands</Link>
          </div>
          {links.map((l) => <SmartLink key={l.label} item={l} className="block rounded-xl px-4 py-3 text-[17px] hover:bg-white/5" />)}
          <SmartLink item={secondary} className="block rounded-xl px-4 py-3 text-[17px] sm:hidden" />
        </div>
      )}
    </header>
  )
}

import { useState } from 'react'
import { Link } from 'react-router-dom'
import { CheckCircle2, CircleHelp, Mail } from 'lucide-react'
import { brand } from '../config/brand'

/* Merchant dashboard sign-in: e-mail + one-time code (opened in a new tab from the merchant pages).
 * Front-end only for now: no code is really sent. */
export default function MerchantSignIn() {
  const [step, setStep] = useState<'email' | 'code' | 'done'>('email')
  const [email, setEmail] = useState('')
  const [code, setCode] = useState('')
  const ok = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(email)

  return (
    <div className="min-h-screen bg-paper text-ink">
      <header className="flex h-16 items-center justify-between border-b border-line bg-white px-6">
        <span className="w-16" />
        <Link to="/entreprises" className="flex items-center gap-2">
          <svg viewBox="0 0 32 32" className="size-7" aria-hidden><rect width="32" height="32" rx="9" fill="#F26B1D" /><path d="M8 20.5c0-4.7 3.6-8.5 8-8.5s8 3.8 8 8.5" fill="none" stroke="#fff" strokeWidth="3" strokeLinecap="round" /><circle cx="16" cy="20.5" r="2.6" fill="#fff" /></svg>
          <span className="font-display text-[19px] tracking-[-0.03em]"><span className="font-medium">goblaire</span><span className="font-light text-sun">pay</span></span>
          <span className="text-[15px] text-muted">pour les entreprises</span>
        </Link>
        <Link to="/marchands/aide" className="flex w-16 items-center justify-end gap-1.5 text-[15px] font-medium text-sun">Aide <CircleHelp className="size-5" /></Link>
      </header>

      <div className="px-5 py-16">
        <div className="mx-auto max-w-[440px] rounded-2xl border border-line bg-white p-7 shadow-[0_6px_30px_rgba(16,18,40,.06)]">
          {step === 'email' && (
            <form className="anim-fade" onSubmit={(e) => { e.preventDefault(); if (ok) setStep('code') }}>
              <h1 className="font-display text-[22px] font-medium">Connectez-vous à votre compte marchand</h1>
              <label className="mt-6 block rounded-xl border border-line px-4 pb-2.5 pt-2 focus-within:border-ink">
                <span className="block text-[11px] font-medium uppercase tracking-wide text-muted">Langue</span>
                <select className="w-full bg-transparent text-[16px] outline-none"><option>Français</option><option disabled>English (soon)</option></select>
              </label>
              <input type="email" required value={email} onChange={(e) => setEmail(e.target.value)} placeholder="Adresse e-mail" autoComplete="email" aria-label="Adresse e-mail"
                className="mt-3 w-full rounded-xl border border-line px-4 py-3.5 text-[16px] outline-none focus:border-ink" />
              <button disabled={!ok} className="mt-5 w-full rounded-xl bg-sun py-3.5 text-[16px] font-medium text-white transition enabled:hover:bg-sun-2 disabled:opacity-40">Se connecter</button>
              <p className="mt-6 text-[14px] text-muted">Pas encore partenaire ? <Link to="/entreprises#contact" className="font-medium text-sun underline">Créer un compte marchand</Link></p>
            </form>
          )}
          {step === 'code' && (
            <form className="anim-fade" onSubmit={(e) => { e.preventDefault(); if (code.length === 6) setStep('done') }}>
              <Mail className="size-8 text-sun" />
              <h1 className="mt-3 font-display text-[22px] font-medium">Vérifiez vos e-mails</h1>
              <p className="mt-2 text-[15px] text-muted">Nous avons envoyé un code à 6 chiffres à <strong className="text-ink">{email}</strong>.</p>
              <input value={code} onChange={(e) => setCode(e.target.value.replace(/\D/g, '').slice(0, 6))} inputMode="numeric" autoComplete="one-time-code" placeholder="Code à 6 chiffres" aria-label="Code à 6 chiffres"
                className="mt-5 w-full rounded-xl border border-line px-4 py-3.5 text-center font-display text-[22px] tracking-[0.4em] outline-none focus:border-ink" />
              <button disabled={code.length !== 6} className="mt-5 w-full rounded-xl bg-sun py-3.5 text-[16px] font-medium text-white transition enabled:hover:bg-sun-2 disabled:opacity-40">Valider</button>
              <button type="button" onClick={() => setStep('email')} className="mt-4 w-full text-[14px] text-muted underline">Changer d’adresse</button>
            </form>
          )}
          {step === 'done' && (
            <div className="anim-fade text-center">
              <CheckCircle2 className="mx-auto size-12 text-leaf" />
              <h1 className="mt-3 font-display text-[22px] font-medium">Connexion réussie</h1>
              <p className="mt-2 text-[15px] text-muted">Le tableau de bord marchand (ventes, versements, remboursements) arrive bientôt.</p>
              <Link to="/marchands/aide" className="mt-6 inline-flex rounded-xl border border-line px-5 py-3 text-[15px]">Soutien aux marchands</Link>
            </div>
          )}
        </div>
        <p className="mx-auto mt-6 max-w-[440px] text-center text-[13px] text-muted">Besoin d’aide pour vous connecter ? Écrivez à <a href={`mailto:${brand.email}`} className="underline">{brand.email}</a></p>
      </div>
    </div>
  )
}

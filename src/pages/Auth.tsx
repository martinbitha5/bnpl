import { useEffect, useRef, useState } from 'react'
import { Link, useNavigate, useSearchParams } from 'react-router-dom'
import { ArrowLeft, CheckCircle2, CircleHelp, Lock, UserRound } from 'lucide-react'
import { Logo } from '../components/Logo'
import { brand } from '../config/brand'

/* Phone + SMS code sign-in / sign-up (no password).
 * Front-end only for now: the code step is simulated. Plug an SMS/OTP provider
 * (for example Supabase Auth phone, Africa's Talking or Twilio) before launch. */

const countries = [
  { code: 'CD', dial: '+243', name: 'RD Congo', flag: '🇨🇩' },
  { code: 'CG', dial: '+242', name: 'Congo-Brazzaville', flag: '🇨🇬' },
  { code: 'AO', dial: '+244', name: 'Angola', flag: '🇦🇴' },
]

export default function Auth({ mode }: { mode: 'signin' | 'signup' }) {
  const nav = useNavigate()
  const [params] = useSearchParams()
  const merchant = params.get('espace') === 'marchand'
  const [step, setStep] = useState<'phone' | 'code' | 'done'>('phone')
  const [country, setCountry] = useState('CD')
  const [phone, setPhone] = useState('')
  const [code, setCode] = useState(['', '', '', '', '', ''])
  const [seconds, setSeconds] = useState(0)
  const boxes = useRef<(HTMLInputElement | null)[]>([])
  const dial = countries.find((c) => c.code === country)!.dial
  const digits = phone.replace(/\D/g, '')
  const phoneOk = digits.length >= 9 && digits.length <= 10

  useEffect(() => { setStep('phone'); setCode(['', '', '', '', '', '']) }, [mode])
  useEffect(() => {
    if (seconds <= 0) return
    const t = setTimeout(() => setSeconds((s) => s - 1), 1000)
    return () => clearTimeout(t)
  }, [seconds])

  const title = mode === 'signin' ? 'Se connecter' : 'Créez votre compte'
  const fmt = (d: string) => d.replace(/^0/, '').replace(/(\d{2,3})(\d{3})(\d{0,4})/, '$1 $2 $3').trim()

  // Typing in a box replaces its digit (keep only the newest one).
  const setDigit = (i: number, v: string) => {
    const d = v.replace(/\D/g, '').slice(-1)
    setCode((c) => c.map((x, j) => (j === i ? d : x)))
    if (d && i < 5) boxes.current[i + 1]?.focus()
  }
  // Pasting a whole code fills every box.
  const pasteCode = (e: React.ClipboardEvent) => {
    const d = e.clipboardData.getData('text').replace(/\D/g, '').slice(0, 6)
    if (d.length < 2) return
    e.preventDefault()
    setCode([...d.split(''), ...Array(6 - d.length).fill('')])
    boxes.current[Math.min(d.length, 5)]?.focus()
  }
  const full = code.every(Boolean)

  return (
    <div className="min-h-screen bg-white text-ink">
      <header className="flex h-16 items-center justify-between border-b border-line px-4 sm:px-6">
        <button onClick={() => (step === 'code' ? setStep('phone') : window.history.length > 1 ? nav(-1) : nav('/'))} aria-label="Retour" className="grid size-10 place-items-center rounded-full hover:bg-paper"><ArrowLeft className="size-5" /></button>
        <Logo dark />
        <Link to="/aide" aria-label="Centre d’aide" className="grid size-10 place-items-center rounded-full text-sun hover:bg-tint"><CircleHelp className="size-5" /></Link>
      </header>

      <div className="mx-auto max-w-[420px] px-5 pb-20 pt-14">
        {step === 'phone' && (
          <form key="phone" className="anim-fade" onSubmit={(e) => { e.preventDefault(); if (phoneOk) { setStep('code'); setSeconds(45); setTimeout(() => boxes.current[0]?.focus(), 50) } }}>
            <span className="grid size-11 place-items-center rounded-full border-2 border-ink"><UserRound className="size-5" /></span>
            <h1 className="mt-5 font-display text-[28px] font-medium tracking-[-0.02em]">{merchant ? 'Espace marchand' : title}</h1>
            {mode === 'signup' && <p className="mt-2 text-[16px] text-muted">Parlez-nous un peu de vous. Il nous faut seulement quelques informations de base.</p>}

            <label className="mt-7 block rounded-xl border border-line px-4 pb-2.5 pt-2 focus-within:border-ink">
              <span className="block text-[12px] text-muted">Pays</span>
              <select value={country} onChange={(e) => setCountry(e.target.value)} className="w-full bg-transparent text-[16px] outline-none">
                {countries.map((c) => <option key={c.code} value={c.code}>{c.flag} {c.name} ({c.dial})</option>)}
              </select>
            </label>
            <label className="mt-3 block rounded-xl border border-line px-4 pb-2.5 pt-2 focus-within:border-ink">
              <span className="block text-[12px] text-muted">Langue</span>
              <select className="w-full bg-transparent text-[16px] outline-none"><option>Français</option><option disabled>Lingala (bientôt)</option></select>
            </label>
            <label className="mt-3 flex items-center gap-2 rounded-xl border border-line px-4 py-3.5 focus-within:border-ink">
              <span className="text-[16px] text-muted">{dial}</span>
              <input inputMode="tel" autoComplete="tel-national" placeholder="Numéro de téléphone mobile" value={phone}
                onChange={(e) => setPhone(e.target.value.replace(/[^\d ]/g, '').slice(0, 13))} className="w-full bg-transparent text-[16px] outline-none placeholder:text-muted" aria-label="Numéro de téléphone mobile" />
            </label>
            <p className="mt-2 text-[14px] italic text-muted">Nous vous enverrons un code de vérification par SMS.</p>

            <button disabled={!phoneOk} className="mt-6 flex w-full items-center justify-center gap-2 rounded-full bg-ink py-3.5 text-[16px] font-medium text-white transition enabled:hover:bg-ink/85 disabled:opacity-40">
              <Lock className="size-4" /> Continuer
            </button>
            {mode === 'signin'
              ? <p className="mt-5 text-center text-[15px]"><Link to="/inscription" className="font-medium underline underline-offset-4">Vous n’avez pas de compte ? Créez-en un.</Link></p>
              : <p className="mt-5 text-center text-[15px]"><Link to="/connexion" className="font-medium underline underline-offset-4">Vous avez déjà un compte ? Connectez-vous.</Link></p>}
            <p className="mt-6 text-[13px] leading-relaxed text-muted">
              En continuant, j’accepte les <Link to="/aide/article/conditions-utilisation" className="font-medium text-ink underline">conditions d’utilisation</Link> de {brand.name} et j’autorise {brand.name} à vérifier mon identité. Consultez notre <Link to="/aide/article/politique-confidentialite" className="font-medium text-ink underline">politique de confidentialité</Link>.
            </p>
          </form>
        )}

        {step === 'code' && (
          <form key="code" className="anim-fade" onSubmit={(e) => { e.preventDefault(); if (full) setStep('done') }}>
            <h1 className="font-display text-[28px] font-medium tracking-[-0.02em]">Entrez le code</h1>
            <p className="mt-2 text-[16px] text-muted">Envoyé par SMS au <strong className="text-ink">{dial} {fmt(digits)}</strong>. <button type="button" onClick={() => setStep('phone')} className="text-sun underline">Modifier</button></p>
            <div className="mt-7 flex justify-between gap-2">
              {code.map((d, i) => (
                <input key={i} ref={(el) => { boxes.current[i] = el }} value={d} inputMode="numeric" autoComplete={i === 0 ? 'one-time-code' : 'off'} aria-label={`Chiffre ${i + 1}`}
                  onChange={(e) => setDigit(i, e.target.value)} onPaste={pasteCode} onFocus={(e) => e.target.select()}
                  onKeyDown={(e) => { if (e.key === 'Backspace' && !d && i > 0) boxes.current[i - 1]?.focus() }}
                  className="h-14 w-full rounded-xl border border-line text-center font-display text-[24px] outline-none focus:border-ink focus:ring-4 focus:ring-ink/10" />
              ))}
            </div>
            <button disabled={!full} className="mt-6 w-full rounded-full bg-ink py-3.5 text-[16px] font-medium text-white transition enabled:hover:bg-ink/85 disabled:opacity-40">Vérifier</button>
            <p className="mt-5 text-center text-[15px] text-muted">
              {seconds > 0 ? <>Renvoyer le code dans {seconds} s</> : <button type="button" onClick={() => setSeconds(45)} className="font-medium text-ink underline">Renvoyer le code</button>}
            </p>
            <p className="mt-6 rounded-xl bg-paper p-4 text-[13px] text-muted">Ne partagez jamais ce code. Notre équipe ne vous le demandera jamais.</p>
          </form>
        )}

        {step === 'done' && (
          <div className="anim-fade text-center">
            <CheckCircle2 className="mx-auto size-14 text-leaf" />
            <h1 className="mt-4 font-display text-[28px] font-medium">{mode === 'signin' ? 'Vous êtes connecté' : 'Numéro vérifié'}</h1>
            <p className="mt-2 text-[16px] text-muted">
              {mode === 'signin' ? 'Votre espace client arrive bientôt. En attendant, retrouvez toutes les réponses dans le centre d’aide.' : 'Prochaine étape : votre nom, votre date de naissance et votre pièce d’identité. Cette étape arrive bientôt.'}
            </p>
            <div className="mt-8 flex flex-col gap-3">
              <Link to="/" className="rounded-full bg-ink py-3.5 text-[16px] font-medium text-white">Retour à l’accueil</Link>
              <Link to="/aide" className="rounded-full border border-line py-3.5 text-[16px]">Centre d’aide</Link>
            </div>
          </div>
        )}
      </div>
    </div>
  )
}

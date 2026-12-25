import { useEffect, useMemo, useState } from 'react'
import { Check, Plane } from 'lucide-react'
import { terms } from '../config/brand'

/* Fade elements with .reveal in as they enter the viewport. */
export function useReveal() {
  useEffect(() => {
    const els = document.querySelectorAll('.reveal:not(.in)')
    const io = new IntersectionObserver((es) => es.forEach((e) => {
      if (e.isIntersecting) { e.target.classList.add('in'); io.unobserve(e.target) }
    }), { threshold: 0.12 })
    els.forEach((el) => io.observe(el))
    return () => io.disconnect()
  })
}

export const money = (n: number) => n.toLocaleString('fr-FR', { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + ' $'

/* Amortised monthly payment. */
export function monthly(amount: number, months: number, apr: number) {
  const r = apr / 12
  return r === 0 ? amount / months : (amount * r) / (1 - Math.pow(1 + r, -months))
}

/* A payment-schedule card, drawn in CSS: used as the product visual. */
export function ScheduleCard({ amount = 480, paid = 1, title = 'Kinshasa → Paris', sub = 'Goblaire Airlines', className = '' }: {
  amount?: number; paid?: number; title?: string; sub?: string; className?: string
}) {
  const part = amount / 4
  const dates = ['Aujourd’hui', 'Dans 2 sem.', 'Dans 4 sem.', 'Dans 6 sem.']
  return (
    <div className={`w-[300px] rounded-[26px] bg-white p-5 text-ink shadow-[0_30px_80px_rgba(0,0,0,.45)] ${className}`}>
      <div className="flex items-center gap-3">
        <span className="grid size-11 place-items-center rounded-2xl bg-tint text-sun"><Plane className="size-5" /></span>
        <div>
          <div className="text-[15px] font-medium leading-tight">{title}</div>
          <div className="text-[13px] text-muted">{sub}</div>
        </div>
      </div>
      <div className="mt-4 font-display text-[34px] font-light tracking-[-0.03em]">{money(amount)}</div>
      <div className="text-[13px] text-muted">4 versements de {money(part)} · 0 % d’intérêt</div>
      <div className="mt-4 flex gap-1.5">
        {dates.map((_, i) => <span key={i} className={`h-1.5 flex-1 rounded-full ${i < paid ? 'bg-sun' : 'bg-line'}`} />)}
      </div>
      <ul className="mt-4 space-y-2.5">
        {dates.map((d, i) => (
          <li key={d} className="flex items-center justify-between text-[14px]">
            <span className="flex items-center gap-2">
              <span className={`grid size-5 place-items-center rounded-full ${i < paid ? 'bg-leaf text-white' : 'border border-line'}`}>
                {i < paid && <Check className="size-3" strokeWidth={3} />}
              </span>
              {d}
            </span>
            <span className={i < paid ? 'text-muted line-through' : ''}>{money(part)}</span>
          </li>
        ))}
      </ul>
    </div>
  )
}

/* Interactive calculator: pay-in-4 and monthly plans side by side. */
export function Calculator({ light = false }: { light?: boolean }) {
  const [amount, setAmount] = useState(800)
  const [months, setMonths] = useState(terms.monthly.months[2])
  const [mode, setMode] = useState<'pay4' | 'monthly'>('pay4')
  const pay4Ok = amount <= terms.pay4.max
  const m = useMemo(() => monthly(amount, months, terms.monthly.aprExample), [amount, months])
  const total = m * months
  const fg = light ? 'text-ink' : 'text-white'
  const sub = light ? 'text-muted' : 'text-white/60'
  const card = light ? 'bg-white border border-line' : 'glass'

  return (
    <div className={`rounded-[32px] p-6 sm:p-10 ${card} ${fg}`}>
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <label htmlFor="amt" className={`text-[15px] ${sub}`}>Montant de l’achat</label>
          <div className="font-display text-[48px] font-light leading-none tracking-[-0.04em]">{money(amount)}</div>
        </div>
        <div className={`inline-flex rounded-full p-1 ${light ? 'bg-paper' : 'bg-white/5'}`} role="tablist">
          {([['pay4', 'Paiement en 4'], ['monthly', 'Mensuel']] as const).map(([k, l]) => (
            <button key={k} role="tab" aria-selected={mode === k} onClick={() => setMode(k)}
              className={`rounded-full px-4 py-2 text-[15px] transition ${mode === k ? 'bg-sun text-white' : sub}`}>{l}</button>
          ))}
        </div>
      </div>
      <input id="amt" type="range" min={terms.pay4.min} max={terms.monthly.max} step={10} value={amount}
        onChange={(e) => setAmount(Number(e.target.value))} className="mt-6 w-full" />
      <div className={`flex justify-between text-[13px] ${sub}`}><span>{money(terms.pay4.min)}</span><span>{money(terms.monthly.max)}</span></div>

      {mode === 'pay4' ? (
        <div key="p4" className="anim-fade mt-8">
          {pay4Ok ? (
            <>
              <div className="grid grid-cols-4 gap-2 sm:gap-3">
                {[0, 1, 2, 3].map((i) => (
                  <div key={i} className={`rounded-2xl p-3 text-center sm:p-4 ${light ? 'bg-paper' : 'bg-white/5'}`}>
                    <div className={`text-[12px] sm:text-[13px] ${sub}`}>{i === 0 ? 'Aujourd’hui' : `Sem. ${i * 2}`}</div>
                    <div className="mt-1 font-display text-[17px] sm:text-[22px]">{money(amount / 4)}</div>
                  </div>
                ))}
              </div>
              <p className={`mt-4 text-[15px] ${sub}`}>Total : <strong className={fg}>{money(amount)}</strong>. Aucun intérêt, aucuns frais.</p>
            </>
          ) : (
            <p className={`text-[16px] ${sub}`}>Le paiement en 4 va jusqu’à {money(terms.pay4.max)}. Pour ce montant, passez aux paiements mensuels.</p>
          )}
        </div>
      ) : (
        <div key="mo" className="anim-fade mt-8">
          <div className="flex gap-2">
            {terms.monthly.months.map((n) => (
              <button key={n} onClick={() => setMonths(n)}
                className={`flex-1 rounded-2xl border py-3 text-[15px] transition ${months === n ? 'border-sun bg-sun/10 text-sun' : light ? 'border-line' : 'border-white/10'}`}>
                {n} mois
              </button>
            ))}
          </div>
          {amount < terms.monthly.min ? (
            <p className={`mt-5 text-[16px] ${sub}`}>Les paiements mensuels commencent à {money(terms.monthly.min)}.</p>
          ) : (
            <div className="mt-5 flex flex-wrap items-baseline gap-x-3">
              <span className="font-display text-[40px] font-light tracking-[-0.03em]">{money(m)}</span>
              <span className={sub}>/ mois pendant {months} mois</span>
              <p className={`mt-2 w-full text-[14px] ${sub}`}>
                Exemple à {Math.round(terms.monthly.aprExample * 100)} % TAP : total {money(total)}, dont {money(total - amount)} de frais de crédit. Votre taux réel s’affiche avant de confirmer.
              </p>
            </div>
          )}
        </div>
      )}
    </div>
  )
}

export function Faq({ items, light = false }: { items: { q: string; a: string }[]; light?: boolean }) {
  const [open, setOpen] = useState<number | null>(0)
  return (
    <div className={`divide-y ${light ? 'divide-line' : 'divide-white/10'}`}>
      {items.map((it, i) => (
        <div key={it.q}>
          <button onClick={() => setOpen(open === i ? null : i)} aria-expanded={open === i}
            className="flex w-full items-center justify-between gap-6 py-6 text-left font-display text-[20px] sm:text-[22px]">
            {it.q}
            <span className={`grid size-8 shrink-0 place-items-center rounded-full text-[22px] leading-none transition ${open === i ? 'rotate-45 bg-sun text-white' : light ? 'bg-paper' : 'bg-white/10'}`}>+</span>
          </button>
          {open === i && <p className={`anim-fade -mt-2 max-w-3xl pb-6 text-[17px] ${light ? 'text-muted' : 'text-white/65'}`}>{it.a}</p>}
        </div>
      ))}
    </div>
  )
}

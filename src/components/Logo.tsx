import { Link } from 'react-router-dom'
import { brand } from '../config/brand'

/* Wordmark: a rising arc (the payments that add up) over a dot. */
export function Logo({ dark = false }: { dark?: boolean }) {
  const [a, b] = brand.name.split(' ')
  return (
    <Link to="/" aria-label={`${brand.name}, accueil`} className={`flex items-center gap-2 ${dark ? 'text-ink' : 'text-white'}`}>
      <svg viewBox="0 0 32 32" className="size-8" aria-hidden>
        <rect width="32" height="32" rx="9" fill="#F26B1D" />
        <path d="M8 20.5c0-4.7 3.6-8.5 8-8.5s8 3.8 8 8.5" fill="none" stroke="#fff" strokeWidth="3" strokeLinecap="round" />
        <circle cx="16" cy="20.5" r="2.6" fill="#fff" />
      </svg>
      <span className="font-display text-[21px] tracking-[-0.03em]">
        <span className="font-medium">{a.toLowerCase()}</span>
        <span className="font-light text-sun">{b?.toLowerCase()}</span>
      </span>
    </Link>
  )
}

import { Link } from 'react-router-dom'
import { HelpHero } from './kit'

export default function NotFound() {
  return (
    <div className="bg-white text-ink">
      <HelpHero><div className="h-10" /></HelpHero>
      <section className="px-5 pb-24 text-center">
        <h1 className="mx-auto -mt-2 max-w-[520px] pt-12 font-display text-[34px] font-medium leading-tight tracking-[-0.02em]">Nous l’avons cherché, mais nous ne l’avons pas trouvé</h1>
        <p className="mx-auto mt-4 max-w-sm text-[16px] text-muted">Revenez en arrière pour chercher un autre article ou une autre réponse.</p>
        <Link to="/aide" className="btn-dark mt-8 !py-3 !text-[15px]">Retourner au centre d’aide</Link>
      </section>
    </div>
  )
}

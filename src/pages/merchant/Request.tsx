import { useState } from 'react'
import { CheckCircle2, Paperclip, X } from 'lucide-react'
import { mCategories } from '../../help/merchant'
import { AssistButton, Crumbs, HUB, HubSearch } from './kit'

/* "Envoyer une demande": front-end only for now (nothing is sent). Connect it to a ticketing tool or a database table. */
const field = 'w-full rounded-lg border border-line px-4 py-3 text-[16px] outline-none focus:border-ink'

export default function Request() {
  const [files, setFiles] = useState<File[]>([])
  const [sent, setSent] = useState(false)
  return (
    <div className="min-h-screen bg-white text-ink">
      <div className="h-[100px] bg-night" />
      <section className="px-5 pb-24 pt-6">
        <div className="mx-auto max-w-[1100px]">
          <div className="flex flex-wrap items-center justify-between gap-4">
            <Crumbs items={[['Goblaire Pay Marchands', HUB], ['Envoyer une demande']]} />
            <HubSearch compact />
          </div>
          <div className="mt-10 max-w-[720px]">
            <h1 className="font-display text-[34px] font-medium tracking-[-0.02em]">Envoyer une demande</h1>
            {sent ? (
              <div className="anim-fade mt-8 flex items-start gap-3 rounded-2xl bg-leaf/10 p-5 text-[15px]">
                <CheckCircle2 className="size-5 shrink-0 text-leaf" /> Demande envoyée. Un membre de l’équipe marchands vous répond par e-mail sous 1 jour ouvrable.
              </div>
            ) : (
              <form onSubmit={(e) => { e.preventDefault(); setSent(true) }} className="mt-8 space-y-5">
                <label className="block"><span className="mb-1.5 block text-[14px] font-medium">Adresse e-mail</span><input required type="email" autoComplete="email" className={field} /></label>
                <label className="block"><span className="mb-1.5 block text-[14px] font-medium">Nom de l’entreprise</span><input required className={field} /></label>
                <label className="block"><span className="mb-1.5 block text-[14px] font-medium">Où votre entreprise est-elle établie&nbsp;?</span>
                  <select required defaultValue="" className={field}><option value="" disabled>-</option><option>RD Congo – Kinshasa</option><option>RD Congo – autre province</option><option>Autre pays</option></select>
                </label>
                <label className="block"><span className="mb-1.5 block text-[14px] font-medium">Catégorie</span>
                  <select required defaultValue="" className={field}><option value="" disabled>-</option>{mCategories.map((c) => <option key={c.id}>{c.title}</option>)}</select>
                </label>
                <label className="block"><span className="mb-1.5 block text-[14px] font-medium">Sujet</span><input required className={field} /></label>
                <label className="block"><span className="mb-1.5 block text-[14px] font-medium">Description</span>
                  <textarea required rows={6} className={field} />
                  <span className="mt-1.5 block text-[13px] text-muted">Donnez les détails de votre demande (numéro de plan, date, montant). Un membre de notre équipe vous répondra au plus vite.</span>
                </label>
                <div>
                  <span className="mb-1.5 block text-[14px] font-medium">Pièces jointes <span className="font-normal text-muted">(facultatif)</span></span>
                  <label className="flex cursor-pointer items-center justify-center gap-2 rounded-lg border border-dashed border-line px-4 py-5 text-[14px] text-muted hover:border-sun hover:text-sun">
                    <Paperclip className="size-4" /> Ajoutez un fichier ou faites-le glisser ici
                    <input type="file" multiple className="hidden" onChange={(e) => setFiles((f) => [...f, ...Array.from(e.target.files ?? [])])} />
                  </label>
                  {files.length > 0 && (
                    <ul className="mt-2 space-y-1 text-[14px]">
                      {files.map((f, i) => <li key={i} className="flex items-center gap-2"><Paperclip className="size-3.5 text-muted" />{f.name}<button type="button" onClick={() => setFiles((x) => x.filter((_, j) => j !== i))} aria-label="Retirer"><X className="size-3.5 text-muted" /></button></li>)}
                    </ul>
                  )}
                </div>
                <button className="rounded-lg bg-sun px-6 py-3 text-[15px] font-medium text-white hover:bg-sun-2">Envoyer</button>
              </form>
            )}
          </div>
        </div>
      </section>
      <AssistButton />
    </div>
  )
}

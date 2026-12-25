// Change the BNPL brand here: the whole site reads these values.
export const brand = {
  name: 'Goblaire Pay',
  shortName: 'Goblaire Pay',
  parent: 'Goblaire',
  email: 'marchands@goblaire-pay.com',
  phone: '+243 000 000 000',
  whatsapp: '243000000000', // international format, no +, for wa.me links
  hours: 'du lundi au samedi, de 8 h à 20 h',
  city: 'Kinshasa',
  airlinesUrl: 'https://goblaire-airlines.com', // the agency site: set the real address once it is online
  currency: '$',
  // Clé PUBLIQUE du widget Cloudflare Turnstile « Goblaire Pay » (anti-robots des formulaires de connexion).
  // Domaine autorisé pour l'instant : localhost ; ajouter le vrai domaine dans Cloudflare dès qu'il est choisi.
  // La clé SECRÈTE ne va jamais ici : elle est uniquement dans Supabase (Attack Protection).
  turnstileSiteKey: '0x4AAAAAAGZZ7pi7VlmOVRAf',
  year: new Date().getFullYear(),
}

/* Plan terms. These drive the calculator and every number on the site.
 * Placeholder values: set the real ones before going live. */
export const terms = {
  pay4: { installments: 4, everyDays: 14, min: 50, max: 1500 },
  monthly: { months: [3, 6, 12], aprExample: 0.15, min: 300, max: 10000 },
  payoutDays: '1 à 3 jours ouvrables',
}

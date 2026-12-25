import { brand, terms } from '../config/brand'

/* Merchant support hub content: categories -> sections -> articles.
 * Answer lines use a tiny format:
 *   '- x'        list item          '1. x'   numbered step
 *   '| a | b |'  table row (first row = header)
 *   anything else -> paragraph
 * Placeholders such as fees are marked « à définir » until the contract terms exist. */

const B = brand.name
const PAY = terms.payoutDays

export type MArticle = {
  slug: string; title: string; cat: string; section: string; updated: string
  intro?: string[]
  parts: { title?: string; items: { q?: string; a: string[] }[] }[]
  attachment?: { name: string; size: string }
  related?: string[]
}
export type MCategory = { id: string; icon: 'help' | 'about' | 'handshake' | 'code' | 'portal' | 'settings' | 'cart' | 'growth' | 'megaphone'; title: string; desc: string; sections: { title: string; articles: string[] }[] }

export const mCategories: MCategory[] = [
  { id: 'depannage', icon: 'help', title: 'Dépannage', desc: `Un souci avec ${B} ? Les solutions aux problèmes les plus fréquents.`, sections: [
    { title: 'Problèmes de connexion', articles: ['service-en-panne', 'connexion-impossible'] },
    { title: 'Demande de partenariat', articles: ['etat-demande', 'pas-admissible'] },
    { title: 'Accès et autorisations', articles: ['pas-acces-portail', 'ajouter-administrateurs'] },
    { title: 'Intégration et API', articles: ['cles-api-ne-marchent-pas', 'messagerie-invisible'] },
    { title: 'Règlements et versements', articles: ['pas-recu-reglement', 'remboursement-impossible'] },
  ] },
  { id: 'a-propos', icon: 'about', title: `À propos de ${B}`, desc: 'Comment nous proposons un paiement en plusieurs fois honnête et transparent.', sections: [
    { title: 'Notre approche', articles: ['comment-fonctionne-marchand', 'risque-impaye'] },
  ] },
  { id: 'partenariat', icon: 'handshake', title: `Partenariat avec ${B}`, desc: 'Nos services et comment nous aidons votre entreprise à vendre plus.', sections: [
    { title: `Intérêt pour ${B}`, articles: ['faq-avant-de-commencer', 'inscription-creation-compte', 'conformite-directives', 'etre-paye', 'prelevement-automatique-client'] },
    { title: 'Processus d’intégration', articles: ['guide-libre-service'] },
  ] },
  { id: 'integration', icon: 'code', title: 'Intégration et ressources techniques', desc: 'Des guides pas à pas pour proposer le paiement en plusieurs fois.', sections: [
    { title: `Intégrer ${B}`, articles: ['integration-apercu', 'lien-de-paiement', 'bouton-site-web', 'integration-woocommerce', 'api-directe'] },
    { title: 'Mises à jour importantes', articles: ['messagerie-promotionnelle'] },
  ] },
  { id: 'portail', icon: 'portal', title: 'Portail marchand', desc: 'Vos statistiques, vos frais, vos versements et vos clés API.', sections: [
    { title: 'Comprendre le portail', articles: ['portail-accueil', 'portail-frais', 'portail-reglements', 'portail-cles-api', 'portail-journaux-api'] },
    { title: 'Accéder au portail', articles: ['acceder-portail', 'sandbox-production'] },
  ] },
  { id: 'compte', icon: 'settings', title: 'Gérer votre compte', desc: 'Les paramètres de votre compte, au même endroit.', sections: [
    { title: 'Informations du compte', articles: ['compte-versement', 'changement-entite'] },
    { title: 'Transactions', articles: ['frais-transaction', 'statuts-transactions', 'capturer', 'annuler', 'rembourser-total', 'rembourser-partiel'] },
    { title: 'Règlements', articles: ['comprendre-reglements', 'rapports-reglement'] },
    { title: `Votre relation avec ${B}`, articles: ['mettre-fin'] },
  ] },
  { id: 'experience', icon: 'cart', title: 'Comprendre l’expérience d’achat', desc: 'Ce que voit votre client, de la fiche produit à la confirmation.', sections: [
    { title: 'Le parcours client', articles: ['parcours-client'] },
  ] },
  { id: 'croissance', icon: 'growth', title: `Grandir avec ${B}`, desc: 'Les leviers pour augmenter vos ventes et votre panier moyen.', sections: [
    { title: 'Bonnes pratiques', articles: ['premieres-ventes', 'versements-rapprochements'] },
  ] },
  { id: 'marketing', icon: 'megaphone', title: 'Marketing', desc: 'Logos, bannières et messages prêts à utiliser.', sections: [
    { title: 'Ressources', articles: ['ressources-marketing'] },
  ] },
]

export const mBestPractices = ['premieres-ventes', 'versements-rapprochements']

const a = (x: MArticle) => x
export const mArticles: MArticle[] = [
  /* ===================== Partenariat */
  a({ slug: 'faq-avant-de-commencer', cat: 'partenariat', section: `Intérêt pour ${B}`, updated: 'novembre 2026',
    title: `Démarrer avec ${B} : questions fréquentes avant de commencer`,
    intro: [`Voici les questions que se posent le plus souvent les entreprises qui découvrent ${B}. Pour la partie technique, consultez aussi l’aperçu de l’intégration.`],
    attachment: { name: 'Politique des commerces interdits.pdf', size: 'à venir' },
    related: ['inscription-creation-compte', 'integration-apercu', 'conformite-directives', 'etre-paye'],
    parts: [
      { title: 'Questions de mise en route', items: [
        { q: 'Comment commencer ?', a: [`Remplissez le formulaire de la page Entreprises. Notre équipe commerciale vous répond sous 3 jours ouvrables avec une proposition adaptée à votre secteur.`] },
        { q: `Dans quels pays ${B} est-il disponible ?`, a: [`${B} est disponible pour les entreprises établies en République démocratique du Congo, à condition :`, '- de vendre à des clients résidant en RDC ;', '- d’avoir une existence légale en RDC (RCCM, numéro d’identification nationale) ;', '- d’avoir un compte bancaire ou un compte Mobile Money marchand en RDC pour recevoir les versements.'] },
        { q: 'Avec quels types d’entreprises travaillez-vous ?', a: ['Des entreprises de toutes tailles : agences de voyage, vendeurs d’électronique, écoles, cliniques, vendeurs d’équipement et de kits solaires, etc. Aucun volume minimum n’est exigé. Votre activité doit respecter notre politique des commerces interdits.'] },
        { q: 'Je n’ai pas de site web. Puis-je quand même m’inscrire ?', a: ['Oui. Vous pouvez vendre par lien de paiement (WhatsApp, SMS) ou en boutique avec un QR code. Un site web n’est nécessaire que pour l’intégration du bouton de paiement.'] },
      ] },
      { title: 'L’expérience client', items: [
        { q: `Comment ${B} fonctionne-t-il pour mes clients ?`, a: [`Vos clients voient ${B} sur vos fiches produits, au panier et à la caisse. Au moment de payer, ils choisissent ${B}, se connectent avec leur numéro de téléphone et un code SMS, puis reçoivent une réponse en quelques secondes.`, 'Ils voient 1 à 3 plans selon le montant, leur historique et le programme que vous avez choisi. Une fois le plan confirmé, vous traitez la commande normalement.'] },
        { q: 'Quels programmes proposez-vous ?', a: [`- Paiement en ${terms.pay4.installments} fois sans intérêts, toutes les 2 semaines ;`, `- Paiements mensuels sur ${terms.monthly.months.join(', ')} mois ;`, '- Les deux à la fois : le client choisit.', 'Avec un programme « 0 % », vos clients admissibles paient sans intérêts ; vous prenez en charge un taux un peu plus élevé.'] },
        { q: 'Puis-je vendre en boutique et à distance ?', a: ['Oui. En boutique, le client scanne votre QR code et choisit son plan sur son téléphone. À distance, vous lui envoyez un lien de paiement par WhatsApp ou SMS.'] },
        { q: 'Que paieront mes clients ?', a: ['Jamais plus que le montant accepté le premier jour. Pas de frais de retard. En mensuel, les intérêts éventuels sont affichés avant la confirmation.'] },
      ] },
      { title: 'Frais marchands', items: [
        { q: 'Quels sont mes frais ?', a: ['Une commission en pourcentage du montant, plus des frais fixes par transaction. Le taux dépend de votre secteur, de votre volume et du programme choisi. Pas de frais d’installation, ni mensuels, ni annuels.', '| Élément | Montant |', '| Commission | à définir au contrat |', '| Frais fixes par transaction | à définir au contrat |', '| Installation, abonnement | 0 $ |'] },
        { q: 'Comment et quand suis-je payé ?', a: [`En totalité et d’avance, moins les frais, sous ${PAY} après la capture de la transaction, sur votre compte bancaire ou Mobile Money marchand.`] },
        { q: 'Comment fonctionnent les remboursements ?', a: ['Comme pour une carte bancaire : depuis le portail marchand ou votre plateforme. Un remboursement partiel est d’abord déduit de la dernière échéance du client. La commission et les frais de transaction ne sont pas remboursés.'] },
      ] },
      { title: 'Intégration', items: [
        { q: 'Comment se passe l’intégration ?', a: ['Une fois le contrat signé, vous accédez au portail marchand et à un guide pas à pas. Selon votre cas : lien de paiement (aucune technique), bouton à copier sur votre site, plugin WooCommerce ou API directe.'] },
        { q: 'Où trouver mes clés API ?', a: ['Dans le portail marchand, rubrique Clés API, une fois votre compte activé. Avant l’activation, vous disposez de clés de test (sandbox).'] },
        { q: 'Pourquoi ai-je une erreur « identifiants incorrects » ?', a: ['Le plus souvent, votre compte n’est pas encore approuvé ou vous utilisez des clés de test en production. Si votre compte est actif et que l’erreur persiste, envoyez-nous une demande.'] },
      ] },
    ] }),
  a({ slug: 'inscription-creation-compte', cat: 'partenariat', section: `Intérêt pour ${B}`, updated: 'novembre 2026', title: `Premiers pas avec ${B} : inscription et création de compte`, related: ['faq-avant-de-commencer', 'conformite-directives'],
    parts: [{ items: [{ a: ['1. Remplissez le formulaire de la page Entreprises.', '2. Un conseiller vous appelle pour comprendre votre activité.', '3. Vous recevez une invitation par e-mail pour créer votre compte marchand.', '4. Ajoutez les documents de l’entreprise : RCCM, identification nationale, pièce d’identité du gérant.', '5. Indiquez votre compte de versement (banque ou Mobile Money marchand).', '6. Signez le contrat en ligne : votre compte est activé.'] }] }] }),
  a({ slug: 'conformite-directives', cat: 'partenariat', section: `Intérêt pour ${B}`, updated: 'novembre 2026', title: `Premiers pas avec ${B} : conformité et directives`, related: ['faq-avant-de-commencer'],
    parts: [{ items: [{ a: ['Pour protéger vos clients et notre réseau, chaque marchand doit :', '- présenter clairement le prix, les plans et le total à payer ;', '- ne jamais facturer de frais supplémentaires au client qui choisit de payer en plusieurs fois ;', '- respecter la politique des commerces interdits (armes, produits illégaux, monnaies et cryptomonnaies, etc.) ;', '- utiliser nos logos et messages selon la charte fournie.'] }] }] }),
  a({ slug: 'etre-paye', cat: 'partenariat', section: `Intérêt pour ${B}`, updated: 'novembre 2026', title: `Premiers pas avec ${B} : être payé`, related: ['comprendre-reglements', 'compte-versement'],
    parts: [{ items: [{ a: [`Après chaque capture, nous vous versons le montant de la vente moins les frais, sous ${PAY}. Les versements sont regroupés par jour.`, 'Vous suivez chaque versement dans le portail, rubrique Règlements, avec le détail des ventes et des remboursements inclus.'] }] }] }),
  a({ slug: 'prelevement-automatique-client', cat: 'partenariat', section: `Intérêt pour ${B}`, updated: 'novembre 2026', title: `Le prélèvement automatique de ${B}`, related: ['parcours-client'],
    parts: [{ items: [{ a: ['Vos clients peuvent activer le prélèvement automatique de leurs échéances sur M-Pesa, Orange Money, Airtel Money ou leur carte. Cela réduit les retards. Vous n’avez rien à faire : vous êtes payé d’avance quoi qu’il arrive.'] }] }] }),
  a({ slug: 'guide-libre-service', cat: 'partenariat', section: 'Processus d’intégration', updated: 'novembre 2026', title: 'Intégration des marchands : guide en libre-service', related: ['integration-apercu', 'lien-de-paiement'],
    parts: [{ items: [{ a: ['1. Connectez-vous au portail marchand.', '2. Choisissez votre mode de vente : lien de paiement, bouton, plugin ou API.', '3. Suivez le guide correspondant, d’abord en mode test (sandbox).', '4. Faites une vente test de bout en bout.', '5. Passez en production depuis le portail.'] }] }] }),

  /* ===================== Intégration */
  a({ slug: 'integration-apercu', cat: 'integration', section: `Intégrer ${B}`, updated: 'novembre 2026', title: `Intégration avec ${B} : aperçu`, related: ['lien-de-paiement', 'bouton-site-web', 'api-directe'],
    parts: [{ items: [{ a: ['Quatre façons de proposer le paiement en plusieurs fois :', '| Mode | Pour qui | Technique |', '| Lien de paiement | WhatsApp, SMS, boutique | Aucune |', '| Bouton sur votre site | Sites simples | Copier-coller |', '| Plugin WooCommerce | Boutiques WordPress | Installation |', '| API directe | Plateformes sur mesure | Développeur |'] }] }] }),
  a({ slug: 'lien-de-paiement', cat: 'integration', section: `Intégrer ${B}`, updated: 'novembre 2026', title: 'Créer un lien de paiement (WhatsApp, SMS, QR code)', related: ['integration-apercu'],
    parts: [{ items: [{ a: ['1. Dans le portail, ouvrez Liens de paiement, puis Nouveau lien.', '2. Indiquez le montant, la description et la référence de commande.', '3. Partagez le lien par WhatsApp ou SMS, ou affichez le QR code en boutique.', 'Le client ouvre le lien, choisit son plan et paie la première échéance. Vous êtes notifié dès la confirmation.'] }] }] }),
  a({ slug: 'bouton-site-web', cat: 'integration', section: `Intégrer ${B}`, updated: 'novembre 2026', title: 'Ajouter le bouton de paiement sur votre site', related: ['messagerie-promotionnelle'],
    parts: [{ items: [{ a: ['Copiez le code fourni dans le portail et collez-le sur votre page de paiement. Le bouton affiche les plans du client selon le montant du panier.'] }] }] }),
  a({ slug: 'integration-woocommerce', cat: 'integration', section: `Intégrer ${B}`, updated: 'novembre 2026', title: 'Intégration de plateforme : WooCommerce', related: ['integration-apercu'],
    parts: [{ items: [{ a: [`Un plugin WooCommerce ${B} est prévu. Il ajoutera le moyen de paiement à votre caisse et synchronisera captures et remboursements. Disponibilité annoncée dans cette rubrique.`] }] }] }),
  a({ slug: 'api-directe', cat: 'integration', section: `Intégrer ${B}`, updated: 'novembre 2026', title: 'Intégration par API directe', related: ['sandbox-production', 'portail-cles-api', 'statuts-transactions'],
    parts: [{ items: [{ a: ['L’API suit le cycle de vie d’une transaction : créer une demande, recevoir l’autorisation, puis capturer, annuler ou rembourser.', 'Testez tout en sandbox avant de passer en production. La documentation complète est disponible dans le portail.'] }] }] }),
  a({ slug: 'messagerie-promotionnelle', cat: 'integration', section: 'Mises à jour importantes', updated: 'novembre 2026', title: 'Ajouter la messagerie promotionnelle à votre site', related: ['premieres-ventes'],
    parts: [{ items: [{ a: [`Affichez « ou 4 × X $ avec ${B} » sous vos prix. Le module calcule le montant automatiquement. C’est le levier le plus efficace pour faire connaître l’option avant la caisse.`] }] }] }),

  /* ===================== Portail */
  a({ slug: 'portail-accueil', cat: 'portail', section: 'Comprendre le portail', updated: 'novembre 2026', title: 'Comprendre le portail marchand : accueil', related: ['portail-reglements', 'statuts-transactions'],
    parts: [{ items: [{ a: ['L’accueil affiche vos ventes récentes, le montant vendu sur la période, le panier moyen et le prochain versement.'] }] }] }),
  a({ slug: 'portail-frais', cat: 'portail', section: 'Comprendre le portail', updated: 'novembre 2026', title: 'Comprendre le portail marchand : frais', related: ['frais-transaction'],
    parts: [{ items: [{ a: ['Chaque vente affiche la commission et les frais fixes appliqués. Un récapitulatif mensuel est téléchargeable.'] }] }] }),
  a({ slug: 'portail-reglements', cat: 'portail', section: 'Comprendre le portail', updated: 'novembre 2026', title: 'Comprendre le portail marchand : règlements', related: ['comprendre-reglements', 'rapports-reglement'],
    parts: [{ items: [{ a: ['La rubrique Règlements liste chaque versement : date, montant brut, frais, remboursements déduits et montant net reçu.'] }] }] }),
  a({ slug: 'portail-cles-api', cat: 'portail', section: 'Comprendre le portail', updated: 'novembre 2026', title: 'Comprendre le portail marchand : clés API', related: ['sandbox-production', 'cles-api-ne-marchent-pas'],
    parts: [{ items: [{ a: ['Vous y trouvez une clé publique et une clé privée pour chaque environnement. Ne partagez jamais la clé privée ; vous pouvez la régénérer à tout moment.'] }] }] }),
  a({ slug: 'portail-journaux-api', cat: 'portail', section: 'Comprendre le portail', updated: 'novembre 2026', title: 'Comprendre le portail marchand : journaux API', related: ['api-directe'],
    parts: [{ items: [{ a: ['Les journaux API listent chaque appel reçu, sa réponse et son heure. Utile pour comprendre une erreur d’intégration.'] }] }] }),
  a({ slug: 'acceder-portail', cat: 'portail', section: 'Accéder au portail', updated: 'novembre 2026', title: 'Accéder au portail marchand', related: ['pas-acces-portail'],
    parts: [{ items: [{ a: ['Cliquez sur Connexion depuis la page Entreprises, saisissez votre adresse e-mail professionnelle et le code reçu par e-mail.'] }] }] }),
  a({ slug: 'sandbox-production', cat: 'portail', section: 'Accéder au portail', updated: 'novembre 2026', title: 'Portails sandbox et production', related: ['portail-cles-api', 'api-directe'],
    parts: [{ items: [{ a: ['| Environnement | Usage | Argent réel |', '| Sandbox | Tester votre intégration | Non |', '| Production | Vendre à vos clients | Oui |', 'Les clés et les transactions de chaque environnement sont séparées.'] }] }] }),

  /* ===================== Compte */
  a({ slug: 'compte-versement', cat: 'compte', section: 'Informations du compte', updated: 'novembre 2026', title: 'Mettre à jour le compte de versement', related: ['etre-paye'],
    parts: [{ items: [{ a: ['Paramètres, puis Versements. Choisissez un compte bancaire ou un compte Mobile Money marchand au nom de l’entreprise. Pour votre sécurité, tout changement est confirmé par e-mail et prend effet après vérification.'] }] }] }),
  a({ slug: 'changement-entite', cat: 'compte', section: 'Informations du compte', updated: 'novembre 2026', title: 'Changement d’entité légale ou de propriétaire', related: ['compte-versement'],
    parts: [{ items: [{ a: ['Nouveau propriétaire, fusion, nouveau RCCM ? Envoyez-nous une demande avec les documents à jour : le contrat doit être mis à jour avant les prochains versements.'] }] }] }),
  a({ slug: 'frais-transaction', cat: 'compte', section: 'Transactions', updated: 'novembre 2026', title: 'Frais de traitement des transactions', related: ['portail-frais'],
    parts: [{ items: [{ a: ['Chaque transaction capturée supporte la commission et les frais fixes prévus au contrat. Ils sont déduits du versement, jamais facturés au client.'] }] }] }),
  a({ slug: 'statuts-transactions', cat: 'compte', section: 'Transactions', updated: 'novembre 2026', title: 'Événements et statuts des transactions', related: ['capturer', 'annuler', 'rembourser-partiel'],
    intro: ['Une transaction correspond au plan accordé à votre client. Vous la gérez depuis le portail ou par API.'],
    parts: [
      { title: 'La page Transactions', items: [{ a: ['Les transactions sont classées de la plus récente à la plus ancienne. Chacune affiche le numéro de plan, le nom du client, le statut et le total. Cliquez sur une ligne pour voir son journal d’événements.'] }] },
      { title: 'Les événements', items: [{ a: ['| Action | Effet |', '| Capturer | Confirme le plan et déclenche votre versement |', '| Annuler | Annule un plan autorisé, non capturé |', '| Rembourser | Rembourse tout ou partie d’un plan capturé |', '| Mettre à jour | Modifie les infos de commande ou de livraison |'] }] },
      { title: 'Les statuts', items: [{ a: ['- Autorisé : prêt à être capturé ou annulé.', '- Capturé : le versement suit ; vous pouvez rembourser.', '- Autorisation expirée : non capturé dans les 30 jours.', '- Annulé : plus aucune action possible.', '- Partiellement remboursé : un autre remboursement reste possible.', '- Remboursé : entièrement remboursé.', '- Contesté / Litige remboursé : un litige est ouvert ou a été résolu en faveur du client.'] }] },
    ] }),
  a({ slug: 'capturer', cat: 'compte', section: 'Transactions', updated: 'novembre 2026', title: 'Capturer une transaction', related: ['statuts-transactions'],
    parts: [{ items: [{ a: ['Capturez quand vous livrez le produit ou émettez le billet. Sans capture, l’autorisation expire après 30 jours.'] }] }] }),
  a({ slug: 'annuler', cat: 'compte', section: 'Transactions', updated: 'novembre 2026', title: 'Annuler une transaction', related: ['statuts-transactions'],
    parts: [{ items: [{ a: ['Seule une transaction autorisée et non capturée peut être annulée. Après capture, utilisez un remboursement.'] }] }] }),
  a({ slug: 'rembourser-total', cat: 'compte', section: 'Transactions', updated: 'novembre 2026', title: 'Rembourser entièrement une transaction', related: ['rembourser-partiel'],
    parts: [{ items: [{ a: ['Ouvrez la transaction, choisissez Rembourser et laissez le montant total. Le montant est déduit du versement du jour et le plan du client est clôturé.'] }] }] }),
  a({ slug: 'rembourser-partiel', cat: 'compte', section: 'Transactions', updated: 'novembre 2026', title: 'Rembourser une partie d’une transaction', related: ['rembourser-total', 'statuts-transactions'],
    parts: [{ items: [{ a: ['Indiquez le montant à rembourser. Il est d’abord appliqué à la dernière échéance du client, puis à l’avant-dernière, etc. Les autres échéances ne changent pas.'] }] }] }),
  a({ slug: 'comprendre-reglements', cat: 'compte', section: 'Règlements', updated: 'novembre 2026', title: 'Comprendre les règlements', related: ['rapports-reglement', 'etre-paye'],
    parts: [{ items: [{ a: ['Montant net versé = ventes capturées − remboursements − frais. Un versement regroupe toutes les opérations d’une journée.'] }] }] }),
  a({ slug: 'rapports-reglement', cat: 'compte', section: 'Règlements', updated: 'novembre 2026', title: 'Accéder à vos rapports de règlement', related: ['comprendre-reglements'],
    parts: [{ items: [{ a: ['Téléchargez chaque rapport en CSV ou PDF depuis la rubrique Règlements, ou programmez un envoi automatique par e-mail chaque jour, semaine ou mois.'] }] }] }),
  a({ slug: 'mettre-fin', cat: 'compte', section: `Votre relation avec ${B}`, updated: 'novembre 2026', title: `Mettre fin à votre relation avec ${B}`, related: ['nous-contacter-marchand'],
    parts: [{ items: [{ a: ['Envoyez-nous une demande. Les plans déjà accordés continuent normalement ; les remboursements restent possibles pendant la durée prévue au contrat.'] }] }] }),

  /* ===================== Dépannage */
  a({ slug: 'service-en-panne', cat: 'depannage', section: 'Problèmes de connexion', updated: 'novembre 2026', title: `${B} a-t-il un problème ou est-il en panne ?`, related: ['connexion-impossible'],
    parts: [{ items: [{ a: ['En cas d’incident, nous publions un message sur ce centre et prévenons les marchands par e-mail. Si vous constatez un problème, envoyez-nous une demande avec l’heure et une capture d’écran.'] }] }] }),
  a({ slug: 'connexion-impossible', cat: 'depannage', section: 'Problèmes de connexion', updated: 'novembre 2026', title: 'Pourquoi ne puis-je pas me connecter ?', related: ['acceder-portail', 'pas-acces-portail'],
    parts: [{ items: [{ a: ['Vérifiez l’adresse e-mail utilisée (celle de votre invitation) et vos courriers indésirables pour le code. Le code expire après 10 minutes.'] }] }] }),
  a({ slug: 'etat-demande', cat: 'depannage', section: 'Demande de partenariat', updated: 'novembre 2026', title: 'Où en est ma demande de partenariat ?', related: ['faq-avant-de-commencer'],
    parts: [{ items: [{ a: ['Nous répondons sous 3 jours ouvrables. Sans nouvelles après ce délai, envoyez-nous une demande avec le nom de votre entreprise.'] }] }] }),
  a({ slug: 'pas-admissible', cat: 'depannage', section: 'Demande de partenariat', updated: 'novembre 2026', title: 'Pourquoi mon entreprise n’est-elle pas admissible ?', related: ['conformite-directives'],
    parts: [{ items: [{ a: ['Les raisons les plus fréquentes : activité figurant dans la politique des commerces interdits, documents légaux incomplets, ou compte de versement qui n’est pas au nom de l’entreprise.'] }] }] }),
  a({ slug: 'pas-acces-portail', cat: 'depannage', section: 'Accès et autorisations', updated: 'novembre 2026', title: 'Pourquoi n’ai-je pas accès au portail ?', related: ['ajouter-administrateurs'],
    parts: [{ items: [{ a: ['Seuls les utilisateurs invités par un administrateur ont accès. Demandez à l’administrateur de votre compte de vous inviter.'] }] }] }),
  a({ slug: 'ajouter-administrateurs', cat: 'depannage', section: 'Accès et autorisations', updated: 'novembre 2026', title: 'Comment ajouter des administrateurs ?', related: ['pas-acces-portail'],
    parts: [{ items: [{ a: ['Paramètres, puis Utilisateurs, puis Inviter. Choisissez le rôle : administrateur, comptable ou vendeur.'] }] }] }),
  a({ slug: 'cles-api-ne-marchent-pas', cat: 'depannage', section: 'Intégration et API', updated: 'novembre 2026', title: 'Pourquoi mes clés API ne fonctionnent-elles pas ?', related: ['sandbox-production', 'portail-cles-api'],
    parts: [{ items: [{ a: ['- Vérifiez que vous utilisez les clés du bon environnement (sandbox ou production).', '- Vérifiez que votre compte est activé.', '- Si vous avez régénéré la clé privée, mettez-la à jour partout.'] }] }] }),
  a({ slug: 'messagerie-invisible', cat: 'depannage', section: 'Intégration et API', updated: 'novembre 2026', title: 'Pourquoi la messagerie promotionnelle n’apparaît pas ?', related: ['messagerie-promotionnelle'],
    parts: [{ items: [{ a: ['Le prix doit être dans la fourchette des plans proposés et le code doit être placé sur la page. Videz le cache de votre site, puis réessayez.'] }] }] }),
  a({ slug: 'pas-recu-reglement', cat: 'depannage', section: 'Règlements et versements', updated: 'novembre 2026', title: 'Pourquoi n’ai-je pas reçu de versement ?', related: ['comprendre-reglements', 'compte-versement'],
    parts: [{ items: [{ a: [`- Les transactions doivent être capturées : comptez ${PAY} ensuite.`, '- Les remboursements du jour peuvent réduire le versement à zéro.', '- Un changement de compte de versement en cours de vérification suspend les versements.'] }] }] }),
  a({ slug: 'remboursement-impossible', cat: 'depannage', section: 'Règlements et versements', updated: 'novembre 2026', title: 'Pourquoi ne puis-je pas rembourser une transaction ?', related: ['annuler', 'statuts-transactions'],
    parts: [{ items: [{ a: ['Une transaction encore « autorisée » (non capturée) ne se rembourse pas : il faut l’annuler. Une transaction déjà entièrement remboursée ne peut plus l’être.'] }] }] }),

  /* ===================== Autres */
  a({ slug: 'comment-fonctionne-marchand', cat: 'a-propos', section: 'Notre approche', updated: 'novembre 2026', title: `Comment fonctionne ${B} pour les marchands`, related: ['faq-avant-de-commencer'],
    parts: [{ items: [{ a: [`Votre client paie en plusieurs fois ; vous êtes payé tout de suite. ${B} vérifie le client et lui présente l’offre ; le plan est accordé par l’un de nos prêteurs partenaires (banque ou institution de microfinance), après consultation de la centrale des risques.`] }] }] }),
  a({ slug: 'risque-impaye', cat: 'a-propos', section: 'Notre approche', updated: 'novembre 2026', title: 'Qui assume le risque d’impayé ?', related: ['etre-paye'],
    parts: [{ items: [{ a: [`Pas vous. Une fois la transaction capturée, votre versement ne dépend pas des paiements du client. Le crédit est accordé et financé par nos prêteurs partenaires.`] }] }] }),
  a({ slug: 'parcours-client', cat: 'experience', section: 'Le parcours client', updated: 'novembre 2026', title: 'Ce que voit votre client à la caisse', related: ['prelevement-automatique-client'],
    parts: [{ items: [{ a: [`1. Le client choisit ${B} au paiement.`, '2. Il entre son numéro et le code reçu par SMS.', '3. Il voit 1 à 3 plans et le total exact.', '4. Il paie la première échéance par Mobile Money ou carte.', '5. Vous recevez la confirmation et traitez la commande.'] }] }] }),
  a({ slug: 'premieres-ventes', cat: 'croissance', section: 'Bonnes pratiques', updated: 'novembre 2026', title: 'Guide des bonnes pratiques : réussir vos premières ventes', related: ['messagerie-promotionnelle', 'ressources-marketing'],
    parts: [{ items: [{ a: ['- Affichez le prix en versements sur vos fiches produits.', '- Annoncez l’option sur WhatsApp et vos réseaux sociaux.', '- Formez vos vendeurs en boutique à présenter le QR code.', '- Mettez en avant l’option pour les achats de plus de 200 $.'] }] }] }),
  a({ slug: 'versements-rapprochements', cat: 'croissance', section: 'Bonnes pratiques', updated: 'novembre 2026', title: 'Guide des bonnes pratiques : versements et rapprochements', related: ['comprendre-reglements', 'rapports-reglement'],
    parts: [{ items: [{ a: ['Programmez un rapport quotidien, rapprochez-le avec vos ventes du jour, et capturez chaque commande dès la livraison pour être payé plus vite.'] }] }] }),
  a({ slug: 'ressources-marketing', cat: 'marketing', section: 'Ressources', updated: 'novembre 2026', title: 'Ressources marketing', related: ['premieres-ventes'],
    parts: [{ items: [{ a: [`Logos ${B}, bannières pour réseaux sociaux, affiches A4 pour la boutique et messages types pour WhatsApp, à télécharger depuis le portail.`] }] }] }),
  a({ slug: 'nous-contacter-marchand', cat: 'depannage', section: 'Problèmes de connexion', updated: 'novembre 2026', title: 'Contacter l’équipe marchands', related: [],
    parts: [{ items: [{ a: [`Envoyez une demande depuis ce centre, ou écrivez à ${brand.email}. Réponse sous 1 jour ouvrable.`] }] }] }),
]

export const mArticle = (s: string) => mArticles.find((x) => x.slug === s)
export const mCategory = (id: string) => mCategories.find((c) => c.id === id)

const norm = (s: string) => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase()
export function mSearch(q: string) {
  const w = norm(q).split(/\s+/).filter((x) => x.length > 1)
  if (!w.length) return []
  return mArticles.map((x) => {
    const t = norm(x.title), b = norm([...(x.intro ?? []), ...x.parts.flatMap((p) => [p.title ?? '', ...p.items.flatMap((i) => [i.q ?? '', ...i.a])])].join(' '))
    return { x, s: w.reduce((n, k) => n + (t.includes(k) ? 5 : 0) + (b.includes(k) ? 1 : 0), 0) }
  }).filter((r) => r.s > 0).sort((a, b) => b.s - a.s).map((r) => r.x)
}

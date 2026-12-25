import { brand, terms } from '../config/brand'

/* Help-centre content. Article bodies use a tiny format:
 *   '## Titre'  -> sub-heading
 *   '- texte'   -> list item (consecutive items form one list)
 *   '1. texte'  -> numbered step
 *   anything else -> paragraph
 * Write your own articles here: the pages build themselves from this file. */

export type Topic = { id: string; title: string; icon: 'info' | 'wallet' | 'refund' | 'shield' | 'plan' | 'phone'; sections: { title: string; articles: string[] }[] }
export type Article = { slug: string; title: string; tag: string; topic: string; body: string[]; related?: string[] }

const B = brand.name
const P4 = terms.pay4

export const topics: Topic[] = [
  { id: 'a-propos', title: `À propos de ${B}`, icon: 'info', sections: [
    { title: 'Comment ça fonctionne', articles: ['comment-fonctionne', 'nous-joindre', 'verification-admissibilite', 'conditions-utilisation'] },
    { title: 'Plaintes et réclamations', articles: ['deposer-plainte'] },
    { title: 'Pour commencer', articles: ['creer-un-compte', 'ou-utiliser'] },
  ] },
  { id: 'compte-paiements', title: 'Compte et paiements', icon: 'wallet', sections: [
    { title: `Gérer votre compte ${B}`, articles: ['changer-numero', 'creer-un-compte', 'notifications', 'ajouter-moyen-paiement', 'fermer-compte', 'rouvrir-compte'] },
    { title: 'Effectuer un paiement', articles: ['effectuer-un-paiement', 'rappels-paiement'] },
    { title: 'Questions de paiement', articles: ['paiement-anticipe-retard', 'dates-echeance', 'acompte', 'retenue-acompte', 'prelevement-automatique', 'annuler-paiement-programme', 'regrouper-plans', 'paiement-accidentel'] },
    { title: 'Problèmes de paiement', articles: ['paiement-echoue', 'trop-paye', 'difficulte-paiement', 'plan-radie'] },
  ] },
  { id: 'litiges-remboursements', title: 'Litiges et remboursements', icon: 'refund', sections: [
    { title: 'Problèmes de commande et livraison', articles: ['signaler-probleme-achat', 'pas-de-confirmation', 'ou-est-ma-commande'] },
    { title: 'Litiges', articles: ['ouvrir-un-litige'] },
    { title: 'Annulations et retours', articles: ['obtenir-remboursement', 'annuler-commande', 'ou-est-mon-remboursement', 'vol-annule'] },
  ] },
  { id: 'securite', title: 'Sécurité et confidentialité', icon: 'shield', sections: [
    { title: 'Protection de vos informations', articles: ['proteger-informations', 'politique-confidentialite', 'acces-mes-donnees'] },
    { title: 'Sécurité de votre compte', articles: ['code-sms', 'activite-non-autorisee', 'arnaques'] },
  ] },
  { id: 'plans', title: 'Plans de paiement', icon: 'plan', sections: [
    { title: 'Admissibilité', articles: ['disponibilite-restrictions', 'identite-non-verifiee', 'verification-admissibilite', 'prequalifie-non-approuve'] },
    { title: 'Demandes', articles: ['demander-un-plan', 'demande-refusee'] },
    { title: 'Gérer vos plans', articles: ['voir-mes-plans', 'plan-en-traitement', 'numero-de-plan', 'solde-calendrier'] },
  ] },
  { id: 'mobile-money', title: 'Mobile Money', icon: 'phone', sections: [
    { title: 'Payer avec Mobile Money', articles: ['mobile-money-compatibles', 'associer-mobile-money', 'solde-insuffisant'] },
    { title: 'Devises', articles: ['usd-cdf'] },
  ] },
]

export const articles: Article[] = [
  /* ---------------- À propos */
  { slug: 'comment-fonctionne', tag: 'Comment ça fonctionne', topic: 'a-propos', title: `Comment fonctionne ${B}`, related: ['nous-joindre', 'verification-admissibilite', 'creer-un-compte'], body: [
    `Avec ${B}, vous achetez maintenant et payez en plusieurs versements chez nos marchands partenaires : billets d’avion, téléphones, frais académiques, équipement de la maison et plus encore.`,
    `Au moment de payer, choisissez ${B}, puis le plan qui vous convient. Vous voyez le total exact avant de confirmer, et vous ne paierez jamais plus que ce montant.`,
    '## Les intérêts',
    `Le paiement en ${P4.installments} fois est toujours sans intérêts. Les paiements mensuels peuvent comporter des intérêts : leur montant total s’affiche avant que vous acceptiez, et nous ne facturons jamais plus.`,
    '## Aucuns frais',
    'Pas de frais de retard, pas de frais de remboursement anticipé, pas de frais annuels, pas de frais d’ouverture ni de fermeture de compte.',
  ] },
  { slug: 'nous-joindre', tag: 'Comment ça fonctionne', topic: 'a-propos', title: 'Nous joindre', related: ['comment-fonctionne', 'activite-non-autorisee'], body: [
    'La plupart des réponses se trouvent dans ce centre d’aide, disponible à toute heure. Si vous ne trouvez pas ce qu’il vous faut, notre équipe à Kinshasa est là.',
    '- Utilisez le bouton « Nous joindre » : on vous oriente vers le bon canal selon votre demande.',
    `- Écrivez-nous sur WhatsApp ou appelez le ${brand.phone}, du lundi au samedi de 8 h à 20 h (heure de Kinshasa).`,
    'Nous ne vous demanderons jamais votre code SMS ni votre code PIN Mobile Money, par téléphone ou par message.',
  ] },
  { slug: 'verification-admissibilite', tag: 'Admissibilité', topic: 'plans', title: 'Vérifier votre admissibilité', related: ['identite-non-verifiee', 'disponibilite-restrictions'], body: [
    `Vérifier votre admissibilité vous donne une estimation du montant que vous pourriez dépenser avec ${B}. Vous n’êtes pas obligé de l’utiliser, et vous ne remboursez rien tant que vous n’avez pas acheté.`,
    '## Montant estimé ou limite de crédit ?',
    'Le montant estimé indique ce qui pourrait vous être accordé pour un prochain achat. Ce n’est pas une limite garantie : chaque achat est évalué au moment du paiement.',
    'La vérification prend une minute. Avec votre accord, elle peut s’appuyer sur la centrale des risques.',
  ] },
  { slug: 'conditions-utilisation', tag: 'Comment ça fonctionne', topic: 'a-propos', title: 'Conditions d’utilisation', related: ['politique-confidentialite'], body: [
    `Les conditions d’utilisation décrivent vos droits et vos obligations lorsque vous utilisez ${B}. Elles s’affichent et doivent être acceptées avant chaque plan.`,
    'Le contrat de crédit de chaque plan est conclu avec le prêteur partenaire qui le finance (banque ou institution de microfinance). Il précise le montant, le calendrier, le taux éventuel et le coût total. Vous en recevez une copie par SMS et dans votre compte.',
  ] },
  { slug: 'creer-un-compte', tag: 'Pour commencer', topic: 'compte-paiements', title: 'Créer un compte', related: ['changer-numero', 'code-sms', 'verification-admissibilite'], body: [
    `Il suffit d’un numéro de téléphone pour créer un compte ${B}. Pas de mot de passe à retenir : chaque connexion se fait avec un code reçu par SMS.`,
    '1. Cliquez sur « Créer un compte ».',
    '2. Entrez votre numéro de téléphone (+243).',
    '3. Saisissez le code à 6 chiffres reçu par SMS.',
    '4. Indiquez votre nom, votre date de naissance et votre pièce d’identité.',
    'Votre compte est prêt. Vous pouvez aussi le créer directement en payant chez un marchand partenaire.',
  ] },
  { slug: 'ou-utiliser', tag: 'Pour commencer', topic: 'a-propos', title: `Où utiliser ${B}`, related: ['comment-fonctionne'], body: [
    `${B} est disponible chez nos marchands partenaires, en ligne et en boutique. Cherchez l’option ${B} au moment de payer.`,
    '- Vols et voyages, dont Goblaire Airlines',
    '- Téléphones et électronique',
    '- Études et formations',
    '- Maison, équipement et énergie solaire',
    '- Santé',
  ] },

  /* ---------------- Compte et paiements */
  { slug: 'changer-numero', tag: 'Mon compte', topic: 'compte-paiements', title: 'Changer mon numéro de téléphone', related: ['code-sms', 'creer-un-compte'], body: [
    'Votre numéro sert à vous connecter et à recevoir vos rappels. Pour le changer :',
    '1. Connectez-vous à votre compte.',
    '2. Allez dans Paramètres, puis Numéro de téléphone.',
    '3. Entrez le nouveau numéro et confirmez avec le code reçu par SMS.',
    'Si vous n’avez plus accès à l’ancien numéro, contactez-nous avec votre pièce d’identité : nous vérifierons votre identité avant tout changement.',
  ] },
  { slug: 'notifications', tag: 'Mon compte', topic: 'compte-paiements', title: 'Gérer mes notifications', related: ['rappels-paiement'], body: [
    'Choisissez comment recevoir nos messages : SMS, WhatsApp ou e-mail. Dans Paramètres, puis Notifications, activez ou désactivez chaque canal.',
    'Les rappels d’échéance et les alertes de sécurité restent toujours actifs, pour vous protéger.',
  ] },
  { slug: 'ajouter-moyen-paiement', tag: 'Mon compte', topic: 'compte-paiements', title: 'Ajouter un moyen de paiement', related: ['associer-mobile-money', 'prelevement-automatique'], body: [
    'Vous pouvez associer un compte Mobile Money (M-Pesa, Orange Money, Airtel Money) ou une carte Visa ou Mastercard.',
    '1. Dans votre compte, ouvrez Moyens de paiement.',
    '2. Choisissez Ajouter, puis le type de moyen.',
    '3. Confirmez sur votre téléphone (Mobile Money) ou avec le code de votre banque (carte).',
    'Le moyen doit être à votre nom.',
  ] },
  { slug: 'fermer-compte', tag: 'Mon compte', topic: 'compte-paiements', title: 'Fermer mon compte', related: ['nous-joindre'], body: [
    'Vous pouvez fermer votre compte quand vous voulez, sans frais, une fois tous vos plans remboursés. Contactez-nous depuis « Nous joindre », motif Mon compte.',
  ] },
  { slug: 'effectuer-un-paiement', tag: 'Paiements', topic: 'compte-paiements', title: 'Effectuer un paiement', related: ['paiement-anticipe-retard', 'prelevement-automatique', 'dates-echeance'], body: [
    'Vous pouvez payer une échéance à tout moment, même avant la date prévue.',
    '1. Connectez-vous et ouvrez Mes plans.',
    '2. Choisissez le plan, puis Payer.',
    '3. Indiquez le montant et le moyen de paiement.',
    '4. Validez sur votre téléphone avec votre code PIN Mobile Money.',
    'Vous recevez une confirmation par SMS dès que le paiement est reçu.',
  ] },
  { slug: 'rappels-paiement', tag: 'Paiements', topic: 'compte-paiements', title: 'Rappels de paiement', related: ['notifications', 'dates-echeance'], body: [
    'Nous vous envoyons un rappel 3 jours avant chaque échéance, puis la veille. Si le prélèvement automatique est actif, le rappel indique le moyen qui sera débité.',
  ] },
  { slug: 'paiement-anticipe-retard', tag: 'Questions de paiement', topic: 'compte-paiements', title: 'Paiements anticipés ou en retard', related: ['acompte', 'dates-echeance', 'prelevement-automatique', 'paiement-accidentel'], body: [
    '## Y a-t-il des frais si je paie en avance ?',
    'Non. Payer en avance est toujours gratuit. Pour un plan mensuel avec intérêts, rembourser plus tôt vous fait économiser les intérêts pas encore courus.',
    '## Que se passe-t-il si je paie en retard ?',
    'Nous ne facturons pas de frais de retard. En revanche, des retards ou des paiements partiels peuvent limiter vos prochains achats avec nous.',
    '## Paiement partiel',
    'Si vous payez moins que l’échéance, la différence reste due au plus tard à la date de cette échéance.',
    'Vous savez que vous serez en retard ? Prévenez-nous : nous noterons votre date de paiement prévue.',
  ] },
  { slug: 'dates-echeance', tag: 'Questions de paiement', topic: 'compte-paiements', title: 'Dates d’échéance', related: ['rappels-paiement', 'paiement-anticipe-retard'], body: [
    `En ${P4.installments} fois, la première échéance est payée le jour de l’achat, puis toutes les ${P4.everyDays / 7} semaines. En mensuel, l’échéance tombe chaque mois à la même date.`,
    'Vous voyez toutes vos dates dans Mes plans. Elles ne peuvent pas être déplacées, mais vous pouvez toujours payer plus tôt.',
  ] },
  { slug: 'acompte', tag: 'Questions de paiement', topic: 'compte-paiements', title: 'Payer un acompte', related: ['demander-un-plan'], body: [
    'Pour certains achats, un acompte peut être demandé au moment du paiement. Son montant est indiqué avant que vous confirmiez et il réduit d’autant vos échéances.',
    'Pour un billet d’avion, l’acompte bloque votre place et votre prix. Le billet est émis selon les conditions de la compagnie, indiquées avant le paiement.',
  ] },
  { slug: 'prelevement-automatique', tag: 'Questions de paiement', topic: 'compte-paiements', title: 'Utiliser le prélèvement automatique', related: ['associer-mobile-money', 'solde-insuffisant'], body: [
    'Le prélèvement automatique débite chaque échéance sur le moyen de paiement choisi, à la date prévue.',
    '## Activer le prélèvement',
    '1. Ouvrez Mes plans et choisissez un plan.',
    '2. Sélectionnez Activer le prélèvement automatique.',
    '3. Choisissez le moyen de paiement et confirmez.',
    'Pour l’activer ou le désactiver à temps, faites-le au moins 24 h avant la prochaine échéance.',
    'Pour Mobile Money, vous recevez une demande de validation sur votre téléphone : il suffit d’entrer votre code PIN.',
  ] },
  { slug: 'paiement-accidentel', tag: 'Questions de paiement', topic: 'compte-paiements', title: 'J’ai payé par erreur', related: ['trop-paye', 'annuler-paiement-programme'], body: [
    'Un paiement en double ou sur le mauvais plan ? Demandez son annulation au plus tard 3 jours après l’avoir envoyé, depuis « Nous joindre », motif Paiements.',
    'Nous annulons le paiement en entier (pas une partie) et le montant revient sur le moyen d’origine sous 3 à 10 jours ouvrables. Certains opérateurs ne permettent pas l’annulation : dans ce cas, nous vous le disons.',
    'Attention : si une échéance approche, l’annulation peut vous mettre en retard sur ce plan.',
  ] },
  { slug: 'paiement-echoue', tag: 'Problèmes de paiement', topic: 'compte-paiements', title: 'Mon paiement a échoué', related: ['solde-insuffisant', 'effectuer-un-paiement'], body: [
    'Un paiement peut échouer si le solde est insuffisant, si la demande de validation Mobile Money a expiré ou si la carte est refusée.',
    'Vous recevez un SMS en cas d’échec. Payez depuis votre compte avec un autre moyen, ou rechargez votre compte Mobile Money : nous retenterons le prélèvement.',
  ] },
  { slug: 'trop-paye', tag: 'Problèmes de paiement', topic: 'compte-paiements', title: 'J’ai payé plus que prévu', related: ['paiement-accidentel'], body: [
    'Tout montant payé en plus réduit ce qu’il vous reste à payer.',
    '## Un paiement plus grand que l’échéance',
    'Le surplus réduit le capital restant : vous aurez moins d’échéances, une dernière échéance plus petite, ou les deux, et vous économisez les intérêts pas encore courus. Votre prochaine échéance garde le même montant.',
    '## Plusieurs paiements dans la même période',
    'Une fois l’échéance du mois réglée, les paiements suivants de la même période sont appliqués à l’échéance d’après.',
    '## Plan entièrement payé',
    'Si vous payez plus que le solde total, la différence vous est rendue automatiquement sur le moyen d’origine sous 3 à 10 jours ouvrables. Vous ne vouliez pas payer en plus ? Demandez un remboursement depuis « Nous joindre ».',
  ] },

  /* ---------------- Litiges et remboursements */
  { slug: 'signaler-probleme-achat', tag: 'Commandes', topic: 'litiges-remboursements', title: 'Signaler un problème avec un achat', related: ['ouvrir-un-litige', 'obtenir-remboursement', 'ou-est-ma-commande'], body: [
    'Commencez par contacter le marchand : la plupart des problèmes se règlent directement avec lui.',
    'Si vous ne trouvez pas de solution avec lui, vous pouvez ouvrir un litige chez nous dans les 60 jours suivant l’achat. Voir « Ouvrir un litige ».',
  ] },
  { slug: 'pas-de-confirmation', tag: 'Commandes', topic: 'litiges-remboursements', title: 'Je n’ai pas reçu de confirmation', related: ['plan-en-traitement'], body: [
    'La confirmation arrive par SMS et dans votre compte, généralement en quelques minutes. Si rien après une heure, vérifiez Mes plans : le plan y apparaît dès qu’il est validé.',
  ] },
  { slug: 'ou-est-ma-commande', tag: 'Commandes', topic: 'litiges-remboursements', title: 'Où est ma commande ?', related: ['signaler-probleme-achat'], body: [
    `La livraison et l’émission des billets sont gérées par le marchand. ${B} finance votre achat, mais ne suit pas les colis. Contactez le marchand avec votre numéro de commande.`,
  ] },
  { slug: 'obtenir-remboursement', tag: 'Annulations et retours', topic: 'litiges-remboursements', title: 'Obtenir un remboursement', related: ['annuler-commande', 'ou-est-mon-remboursement', 'vol-annule'], body: [
    'Demandez le remboursement au marchand, selon sa propre politique de retour. Une fois qu’il nous le confirme, le montant est déduit du solde de votre plan sous 3 à 10 jours ouvrables.',
    'En attendant, continuez à payer les échéances prévues.',
    '## Remboursement inférieur au solde',
    'Le montant est déduit de ce qu’il reste à payer : vous aurez moins d’échéances ou une dernière échéance plus petite.',
    '## Remboursement supérieur au solde',
    'Le solde est annulé et la différence vous est rendue sur le moyen de paiement d’origine.',
    '## Les intérêts déjà payés',
    'Les intérêts déjà payés sur un plan mensuel ne sont pas remboursés : c’est le seul coût du crédit.',
  ] },
  { slug: 'annuler-commande', tag: 'Annulations et retours', topic: 'litiges-remboursements', title: 'Annuler une commande', related: ['obtenir-remboursement'], body: [
    'Pour annuler, contactez le marchand. S’il annule la commande, le plan est annulé et ce que vous avez déjà payé vous est rendu.',
  ] },
  { slug: 'ou-est-mon-remboursement', tag: 'Annulations et retours', topic: 'litiges-remboursements', title: 'Où est mon remboursement ?', related: ['obtenir-remboursement'], body: [
    'Comptez 3 à 10 jours ouvrables après la confirmation du marchand. Le solde mis à jour apparaît dans Mes plans. Au-delà, contactez-nous avec votre numéro de plan.',
  ] },
  { slug: 'vol-annule', tag: 'Annulations et retours', topic: 'litiges-remboursements', title: 'Mon vol a été annulé ou modifié', related: ['obtenir-remboursement', 'acompte'], body: [
    'Si la compagnie annule votre vol, l’agence vous propose un autre vol ou un remboursement selon les règles du billet. En cas de remboursement, votre plan est ajusté comme pour tout retour.',
    'Si vous changez vous-même de date, les éventuels frais de la compagnie s’ajoutent au plan, avec votre accord.',
  ] },

  /* ---------------- Sécurité */
  { slug: 'proteger-informations', tag: 'Confidentialité', topic: 'securite', title: 'Comment nous protégeons vos informations', related: ['politique-confidentialite', 'arnaques'], body: [
    'Vos données circulent de façon chiffrée et sont stockées sur des serveurs sécurisés. Seules les personnes qui en ont besoin pour traiter votre dossier y ont accès.',
    'Nous ne vendons jamais vos données. Nous ne conservons pas votre code PIN Mobile Money ni le numéro complet de votre carte.',
  ] },
  { slug: 'politique-confidentialite', tag: 'Confidentialité', topic: 'securite', title: 'Politique de confidentialité', related: ['proteger-informations'], body: [
    'La politique de confidentialité explique quelles données nous collectons, pourquoi, et combien de temps nous les gardons. Vous pouvez demander une copie de vos données ou leur suppression depuis « Nous joindre ».',
  ] },
  { slug: 'code-sms', tag: 'Sécurité du compte', topic: 'securite', title: 'Le code de connexion par SMS', related: ['arnaques', 'changer-numero'], body: [
    'À chaque connexion, nous envoyons un code à 6 chiffres sur votre téléphone. Il expire après 10 minutes.',
    'Ne partagez jamais ce code, même avec quelqu’un qui dit travailler chez nous. Notre équipe ne vous le demandera jamais.',
  ] },
  { slug: 'activite-non-autorisee', tag: 'Sécurité du compte', topic: 'securite', title: 'Signaler une activité suspecte', related: ['arnaques', 'code-sms'], body: [
    'Un plan que vous ne reconnaissez pas ? Un code reçu sans l’avoir demandé ? Contactez-nous tout de suite depuis « Nous joindre », motif Sécurité et fraude. Nous bloquons le compte le temps de vérifier.',
  ] },
  { slug: 'arnaques', tag: 'Sécurité du compte', topic: 'securite', title: 'Reconnaître les arnaques', related: ['activite-non-autorisee', 'code-sms'], body: [
    'Méfiez-vous des messages qui :',
    '- vous demandent votre code SMS ou votre code PIN ;',
    '- promettent un crédit garanti contre un paiement à l’avance ;',
    '- vous pressent d’agir dans l’urgence.',
    `${B} ne demande jamais de frais pour accorder un plan.`,
  ] },

  /* ---------------- Plans */
  { slug: 'disponibilite-restrictions', tag: 'Admissibilité', topic: 'plans', title: 'Disponibilité et restrictions', related: ['verification-admissibilite', 'identite-non-verifiee'], body: [
    `${B} est disponible pour les personnes majeures résidant en République démocratique du Congo, avec une pièce d’identité valide et un numéro de téléphone à leur nom.`,
    'Nos plans ne peuvent pas servir à acheter :',
    '- des biens ou activités illégaux ;',
    '- des armes, munitions ou produits réglementés ;',
    '- de la monnaie, des cryptomonnaies ou des cartes prépayées ;',
    '- des biens volés.',
    'Cette liste n’est pas exhaustive. Voir les conditions d’utilisation.',
  ] },
  { slug: 'identite-non-verifiee', tag: 'Admissibilité', topic: 'plans', title: 'Mon identité n’a pas pu être vérifiée', related: ['disponibilite-restrictions', 'demande-refusee'], body: [
    'Nous vérifions l’identité de chaque client pour le protéger contre la fraude. La vérification peut échouer si :',
    '- le nom ne correspond pas à celui du compte Mobile Money ;',
    '- la photo de la pièce d’identité est floue ou coupée ;',
    '- la pièce d’identité est expirée.',
    'Réessayez avec une photo nette, en pleine lumière. Si cela ne fonctionne toujours pas, contactez-nous.',
  ] },
  { slug: 'demander-un-plan', tag: 'Demandes', topic: 'plans', title: 'Demander un plan de paiement', related: ['verification-admissibilite', 'demande-refusee', 'acompte'], body: [
    `1. Chez un marchand partenaire, choisissez ${B} au moment de payer.`,
    '2. Connectez-vous avec votre numéro et le code SMS.',
    '3. Choisissez un plan parmi ceux proposés et lisez le total.',
    '4. Confirmez et payez la première échéance ou l’acompte.',
    'La réponse est immédiate dans la plupart des cas.',
  ] },
  { slug: 'demande-refusee', tag: 'Demandes', topic: 'plans', title: 'Si votre demande n’est pas approuvée', related: ['identite-non-verifiee', 'verification-admissibilite'], body: [
    'Chaque demande est évaluée, pour le compte de nos prêteurs partenaires, selon plusieurs éléments : votre historique avec nous, les informations de la centrale des risques (avec votre accord), le montant de l’achat, vos plans en cours et la vérification de votre identité.',
    'Un refus ne vous empêche pas de réessayer plus tard. Vous pouvez aussi essayer un montant plus petit ou proposer un acompte plus élevé.',
    'Vous recevez par SMS les raisons principales du refus.',
  ] },
  { slug: 'voir-mes-plans', tag: 'Gérer vos plans', topic: 'plans', title: 'Voir mes plans', related: ['solde-calendrier', 'numero-de-plan'], body: [
    'Connectez-vous et ouvrez Mes plans : vous y voyez chaque plan, son solde, ses prochaines dates et les paiements déjà faits.',
  ] },
  { slug: 'plan-en-traitement', tag: 'Gérer vos plans', topic: 'plans', title: 'Mon plan est toujours en traitement', related: ['pas-de-confirmation'], body: [
    'Votre plan est confirmé, même s’il est encore « en traitement ». Il devient définitif quand le marchand finalise la commande : émission du billet pour un vol, expédition ou remise pour un produit.',
    'Pour un billet d’avion, cela prend en général moins de 24 h. Vous recevez alors un SMS avec les dates exactes de vos échéances.',
    'Seule la première échéance ou l’acompte est prélevé avant. Pendant le traitement, un litige ne peut pas encore être ouvert.',
  ] },
  { slug: 'numero-de-plan', tag: 'Gérer vos plans', topic: 'plans', title: 'Trouver mon numéro de plan', related: ['voir-mes-plans'], body: [
    'Le numéro de plan (par exemple GP-4K7Q-92XD) figure dans le SMS de confirmation et en haut de chaque plan dans votre compte. Donnez-le quand vous nous contactez.',
  ] },
  { slug: 'solde-calendrier', tag: 'Gérer vos plans', topic: 'plans', title: 'Voir mon solde et mon calendrier', related: ['voir-mes-plans', 'dates-echeance'], body: [
    'Dans Mes plans, chaque plan affiche le montant restant, la prochaine échéance et le calendrier complet. Vous pouvez télécharger un relevé en PDF.',
  ] },

  /* ---------------- Ajouts (étude du 30/11/2026) */
  { slug: 'prequalifie-non-approuve', tag: 'Admissibilité', topic: 'plans', title: 'Préqualifié, mais pas approuvé', related: ['verification-admissibilite', 'demande-refusee'], body: [
    'Le montant de préqualification est une estimation, pas une garantie. Il peut changer ou disparaître selon votre historique de paiement chez nous et ailleurs.',
    'Exemple : vous êtes préqualifié, puis vous manquez une échéance sur un autre plan. Pendant un temps, vous voyez encore le montant estimé, mais la nouvelle demande peut être refusée.',
    'Dans ce cas, réglez vos échéances en cours et réessayez plus tard.',
  ] },
  { slug: 'retenue-acompte', tag: 'Questions de paiement', topic: 'compte-paiements', title: 'Une retenue apparaît après mon acompte', related: ['acompte', 'pas-de-confirmation'], body: [
    'Si la commande n’a pas abouti, l’acompte n’est en général pas encaissé. Il peut cependant apparaître comme une retenue temporaire sur votre compte Mobile Money ou votre carte.',
    'Ce n’est pas un paiement : la retenue disparaît en 7 à 10 jours ouvrables. Au-delà, contactez-nous avec la date et le montant.',
    'L’acompte ne se choisit pas et ne se modifie pas : il est demandé seulement quand le montant total ne peut pas être financé.',
  ] },
  { slug: 'annuler-paiement-programme', tag: 'Questions de paiement', topic: 'compte-paiements', title: 'Annuler un paiement programmé', related: ['prelevement-automatique', 'paiement-accidentel'], body: [
    'Vous pouvez annuler un paiement programmé, ou désactiver le prélèvement automatique, jusqu’à 24 h avant la date prévue.',
    '1. Connectez-vous et ouvrez Mes plans.',
    '2. Choisissez le plan, puis le paiement programmé.',
    '3. Sélectionnez Annuler le paiement.',
    'Moins de 24 h avant, le paiement peut déjà être lancé. Pensez à régler l’échéance autrement pour ne pas prendre de retard.',
  ] },
  { slug: 'regrouper-plans', tag: 'Questions de paiement', topic: 'compte-paiements', title: 'Regrouper mes plans en un seul paiement', related: ['dates-echeance', 'effectuer-un-paiement'], body: [
    'Ce n’est pas possible : chaque plan a son propre calendrier et ses propres dates d’échéance, et se paie séparément.',
    'Pour ne rien oublier, activez le prélèvement automatique sur chaque plan : vous recevez un rappel 3 jours avant chaque échéance.',
  ] },
  { slug: 'difficulte-paiement', tag: 'Problèmes de paiement', topic: 'compte-paiements', title: 'Je risque de manquer un paiement', related: ['paiement-anticipe-retard', 'plan-radie'], body: [
    'Perte de revenu, maladie, imprévu : prévenez-nous avant la date d’échéance, depuis « Nous joindre », motif Paiements.',
    'Nous ne facturons jamais de frais de retard. Nous ne pouvons pas déplacer vos dates, mais nous notons la date à laquelle vous pensez payer et nous cherchons une solution avec vous.',
    'Vous pouvez aussi payer une partie de l’échéance : la différence reste due.',
  ] },
  { slug: 'plan-radie', tag: 'Problèmes de paiement', topic: 'compte-paiements', title: 'Mon plan a été radié', related: ['difficulte-paiement', 'nous-joindre'], body: [
    'Si aucun paiement n’est fait pendant plusieurs mois, nous pouvons radier le plan : il passe alors en recouvrement.',
    'La somme reste due, toujours sans frais de retard. Contactez-nous : nous vous expliquons vos options et construisons avec vous un échéancier réaliste.',
    'Tant qu’un plan radié n’est pas réglé, vous ne pouvez pas obtenir de nouveau plan.',
  ] },
  { slug: 'rouvrir-compte', tag: 'Mon compte', topic: 'compte-paiements', title: 'Rouvrir mon compte', related: ['fermer-compte', 'creer-un-compte'], body: [
    'Un compte fermé ne peut pas être rouvert. Pour acheter de nouveau avec nous, créez un nouveau compte avec votre numéro de téléphone.',
    'L’historique de l’ancien compte n’est plus visible, mais vous pouvez demander un relevé depuis « Nous joindre ».',
  ] },
  { slug: 'ouvrir-un-litige', tag: 'Litiges', topic: 'litiges-remboursements', title: 'Ouvrir un litige', related: ['signaler-probleme-achat', 'obtenir-remboursement', 'vol-annule'], body: [
    'Contactez d’abord le marchand : il est le mieux placé pour les retours, annulations, commandes manquantes ou produits défectueux.',
    '## Quand ouvrir un litige ?',
    '- le marchand ne répond pas ou refuse une solution juste ;',
    '- l’achat date de moins de 60 jours (le délai peut être différent pour une commande jamais reçue) ;',
    '- le plan n’est plus « en traitement ».',
    '## Comment faire',
    '1. Connectez-vous et ouvrez Mes plans.',
    '2. Choisissez le plan, puis Litiges, remboursements et problèmes de commande.',
    '3. Répondez aux questions et ajoutez vos preuves : photos, échanges avec le marchand, bon de livraison.',
    '4. Envoyez.',
    '## Pendant l’examen',
    'Nous contactons le marchand, qui a 15 jours pour répondre. Vos échéances de ce plan sont suspendues. La décision arrive en général sous 15 jours.',
    '## Après la décision',
    '- En votre faveur : le montant de l’achat vous est remboursé, moins les intérêts déjà payés.',
    '- En faveur du marchand : votre calendrier reprend, et les échéances suspendues sont à payer tout de suite.',
  ] },
  { slug: 'acces-mes-donnees', tag: 'Confidentialité', topic: 'securite', title: 'Obtenir une copie de mes données', related: ['proteger-informations', 'politique-confidentialite'], body: [
    'Vous pouvez demander une copie des informations personnelles que nous détenons sur vous, leur correction, ou leur suppression lorsque la loi le permet.',
    'Faites la demande depuis « Nous joindre », motif Sécurité et fraude, puis Demande sur mes données personnelles. Pour vous protéger, nous vérifions d’abord votre identité.',
  ] },
  { slug: 'deposer-plainte', tag: 'Plaintes', topic: 'a-propos', title: 'Déposer une plainte', related: ['nous-joindre', 'ouvrir-un-litige'], body: [
    'Un service qui ne vous a pas satisfait ? Dites-le-nous : chaque plainte est enregistrée et suivie jusqu’à sa réponse.',
    '1. Ouvrez « Nous joindre », motif Autre chose, puis Je souhaite déposer une plainte.',
    '2. Décrivez ce qui s’est passé, avec la date et votre numéro de plan.',
    '3. Vous recevez un accusé de réception avec un numéro de suivi.',
    'Pour un problème avec un produit ou une commande, ouvrez plutôt un litige : il suspend vos échéances pendant l’examen.',
  ] },

  /* ---------------- Mobile Money */
  { slug: 'mobile-money-compatibles', tag: 'Mobile Money', topic: 'mobile-money', title: 'Quels services Mobile Money sont acceptés ?', related: ['associer-mobile-money', 'usd-cdf'], body: [
    `${B} accepte M-Pesa (Vodacom), Orange Money et Airtel Money. Le compte doit être à votre nom et actif.`,
  ] },
  { slug: 'associer-mobile-money', tag: 'Mobile Money', topic: 'mobile-money', title: 'Associer mon compte Mobile Money', related: ['prelevement-automatique', 'ajouter-moyen-paiement'], body: [
    '1. Dans Moyens de paiement, choisissez Mobile Money.',
    '2. Sélectionnez votre opérateur et entrez le numéro.',
    '3. Validez la demande reçue sur votre téléphone avec votre code PIN.',
    'Une fois associé, le compte peut servir au prélèvement automatique.',
  ] },
  { slug: 'solde-insuffisant', tag: 'Mobile Money', topic: 'mobile-money', title: 'Solde insuffisant le jour de l’échéance', related: ['paiement-echoue', 'paiement-anticipe-retard'], body: [
    'Si le solde est insuffisant, le prélèvement échoue et vous recevez un SMS. Nous retentons automatiquement le lendemain. Vous pouvez aussi payer vous-même dès que votre compte est rechargé. Aucuns frais de retard ne s’appliquent.',
  ] },
  { slug: 'usd-cdf', tag: 'Devises', topic: 'mobile-money', title: 'Payer en dollars ou en francs congolais', related: ['mobile-money-compatibles'], body: [
    'Les plans sont établis en dollars américains (USD). Vous pouvez payer chaque échéance en USD ou en francs congolais (CDF) : le montant en CDF est calculé au taux du jour, affiché avant que vous validiez.',
  ] },
]

export const featured = ['demande-refusee', 'identite-non-verifiee', 'vol-annule', 'demander-un-plan', 'prelevement-automatique', 'usd-cdf']
export const howItWorks = ['comment-fonctionne', 'verification-admissibilite', 'creer-un-compte', 'demander-un-plan']

export const articleBySlug = (s: string) => articles.find((a) => a.slug === s)
export const topicById = (id: string) => topics.find((t) => t.id === id)

/* Accent-insensitive search over titles, tags and bodies. */
const norm = (s: string) => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase()
export function searchArticles(q: string) {
  const words = norm(q).split(/\s+/).filter((w) => w.length > 1)
  if (!words.length) return []
  return articles
    .map((a) => {
      const t = norm(a.title), b = norm(a.tag + ' ' + a.body.join(' '))
      const score = words.reduce((s, w) => s + (t.includes(w) ? 5 : 0) + (b.includes(w) ? 1 : 0), 0)
      return { a, score }
    })
    .filter((x) => x.score > 0)
    .sort((x, y) => y.score - x.score)
    .map((x) => x.a)
}

/* "Nous joindre": reason -> sub-reason -> recommended channel. */
export type Channel = 'whatsapp' | 'call' | 'form' | 'article'
export type Reason = { label: string; subs: { label: string; channel: Channel; article?: string }[] }
export const contactReasons: Reason[] = [
  { label: 'Litiges', subs: [
    { label: 'Je veux ouvrir un litige', channel: 'article', article: 'ouvrir-un-litige' },
    { label: 'Je n’ai pas reçu ma commande', channel: 'form' },
    { label: 'Le produit est défectueux ou différent', channel: 'form' },
    { label: 'Je veux suivre un litige en cours', channel: 'whatsapp' },
  ] },
  { label: 'Paiements', subs: [
    { label: 'Je dois effectuer un paiement', channel: 'article', article: 'effectuer-un-paiement' },
    { label: 'J’ai une préoccupation concernant mon prochain paiement', channel: 'call' },
    { label: 'J’ai une question générale sur les paiements', channel: 'whatsapp' },
    { label: 'J’ai payé par erreur', channel: 'call' },
    { label: 'Je risque de manquer un paiement', channel: 'call' },
    { label: 'Je dois annuler un paiement programmé', channel: 'article', article: 'annuler-paiement-programme' },
    { label: 'Mon prélèvement Mobile Money a échoué', channel: 'article', article: 'solde-insuffisant' },
    { label: 'Je dois désactiver le prélèvement automatique', channel: 'article', article: 'prelevement-automatique' },
    { label: 'Je dois changer de moyen de paiement', channel: 'article', article: 'ajouter-moyen-paiement' },
  ] },
  { label: 'Plans en cours', subs: [
    { label: 'Je ne trouve pas mon plan', channel: 'article', article: 'numero-de-plan' },
    { label: 'Mon plan est toujours en traitement', channel: 'article', article: 'plan-en-traitement' },
    { label: 'Je veux rembourser tout le solde', channel: 'whatsapp' },
    { label: 'Mon plan a été radié', channel: 'call' },
    { label: 'J’ai besoin d’un relevé de compte', channel: 'form' },
  ] },
  { label: 'Commandes et achats', subs: [
    { label: 'Je veux annuler ma commande', channel: 'article', article: 'annuler-commande' },
    { label: 'Mon vol a été annulé ou modifié', channel: 'call' },
    { label: 'J’attends un remboursement', channel: 'article', article: 'ou-est-mon-remboursement' },
  ] },
  { label: 'Demandes et refus', subs: [
    { label: 'Ma demande a été refusée', channel: 'article', article: 'demande-refusee' },
    { label: 'J’étais préqualifié mais j’ai été refusé', channel: 'article', article: 'prequalifie-non-approuve' },
    { label: 'Mon identité n’a pas pu être vérifiée', channel: 'form' },
  ] },
  { label: 'Mon compte', subs: [
    { label: 'Je n’ai plus accès à mon numéro', channel: 'call' },
    { label: 'Je ne reçois pas le code SMS', channel: 'whatsapp' },
    { label: 'Je veux fermer mon compte', channel: 'form' },
    { label: 'Je veux rouvrir mon compte', channel: 'article', article: 'rouvrir-compte' },
  ] },
  { label: 'Sécurité et fraude', subs: [
    { label: 'Je ne reconnais pas un plan ou un paiement', channel: 'call' },
    { label: 'Quelqu’un m’a demandé mon code', channel: 'call' },
    { label: 'Demande sur mes données personnelles', channel: 'form' },
  ] },
  { label: 'Autre chose', subs: [
    { label: 'Je souhaite déposer une plainte', channel: 'article', article: 'deposer-plainte' },
    { label: 'Je suis un marchand', channel: 'form' },
    { label: 'Autre question', channel: 'form' },
  ] },
]

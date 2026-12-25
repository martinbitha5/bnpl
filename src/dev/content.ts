/* Goblaire Pay developer documentation.
 * Structure modelled on what payment-provider docs usually offer (tabs, tree, on-page
 * summary, code blocks); the API described here is OUR planned API, written by us.
 * Text supports `code` and **bold**. Amounts are always integers in cents. */

import { brand, terms } from '../config/brand'

export type Block =
  | ['h2', string]
  | ['p', string]
  | ['list', string[]]
  | ['steps', string[]]
  | ['code', string, string] // language, source
  | ['table', string[][]] // first row = header
  | ['note', 'info' | 'warn' | 'danger', string]
  | ['endpoint', string, string, string] // method, path, description

export type DevPage = { slug: string; tab: string; group: string; title: string; lead: string; blocks: Block[] }

export const DEV = '/developpeurs'
export const SANDBOX = 'https://sandbox.goblaire-pay.com'
export const LIVE = 'https://api.goblaire-pay.com'
export const tabs = ['Démarrer', 'Intégrations', 'Gérer les paiements', 'Référence API'] as const

const SCRIPT = `<script>
  window._gpay_config = {
    public_key: "VOTRE_CLE_PUBLIQUE",
    script: "https://cdn-sandbox.goblaire-pay.com/js/v1/gpay.js",
    locale: "fr_CD",      // fr_CD, en_CD, ln_CD
    country_code: "CD"
  };
</script>
<script async src="https://cdn-sandbox.goblaire-pay.com/js/v1/gpay.js"></script>`

const CHECKOUT = `gpay.checkout({
  merchant: {
    name: "Goblaire Airlines",
    public_key: "VOTRE_CLE_PUBLIQUE",
    confirmation_url: "https://votre-site.cd/paiement/confirme",
    cancel_url: "https://votre-site.cd/paiement/annule",
    confirmation_url_action: "POST"
  },
  customer: {
    name: { first: "Grâce", last: "Mbuyi" },
    phone_number: "+243990000001",
    email: "grace@example.cd"
  },
  items: [{
    display_name: "Vol FIH → LBV, aller simple",
    sku: "GA-FIH-LBV-2412",
    unit_price: 42000,   // 420,00 $
    qty: 1
  }],
  order_id: "CMD-2412-0091",
  currency: "USD",
  total: 42000,
  metadata: { mode: "modal" }
});`

export const pages: DevPage[] = [
  // ───────────── Démarrer
  {
    slug: 'introduction', tab: 'Démarrer', group: 'Bien commencer', title: 'Bienvenue chez les développeurs Goblaire Pay',
    lead: 'Proposez le paiement en plusieurs fois sur votre site, dans votre application, en boutique ou par lien WhatsApp. Vous êtes payé tout de suite ; votre client rembourse Goblaire Pay par Mobile Money.',
    blocks: [
      ['note', 'info', '**Proposition d’API, rien n’est encore en ligne.** Les adresses, les clés, les numéros de test et les délais marqués « à définir » seront fixés avec l’équipe technique. Les règles de fonctionnement reprennent le modèle étudié (docs/etude-doc-developpeur-affirm.md).'],
      ['h2', 'Comment ça marche'],
      ['steps', [
        'Votre client choisit **Payer avec Goblaire Pay** au moment de payer.',
        'Il se connecte avec son numéro de téléphone (+243) et un code reçu par SMS, choisit son plan (4 paiements ou mensualités) et confirme.',
        'Vous recevez un **jeton de paiement** et vous **autorisez** la transaction depuis votre serveur.',
        'Quand la commande est livrée (ou le billet émis), vous **capturez** : Goblaire Pay vous verse le montant sous ' + terms.payoutDays + '.',
        'Votre client paie ses échéances par M-Pesa, Orange Money ou Airtel Money. Le plan est financé par l’un de nos prêteurs partenaires (banque ou institution de microfinance) : votre versement ne dépend pas de ses remboursements.',
      ]],
      ['h2', 'Choisir son intégration'],
      ['table', [
        ['Intégration', 'Pour qui', 'Effort'],
        ['Paiement en ligne (API directe)', 'Site sur mesure', 'Script + 2 appels serveur'],
        ['Lien de paiement', 'Vente par WhatsApp, téléphone, réseaux sociaux', 'Un appel API ou le portail, sans site'],
        ['QR code en boutique', 'Magasins, agences, comptoirs', 'Aucune caisse à modifier'],
        ['Extension e-commerce', 'WooCommerce (prévue)', 'Installer et coller ses clés'],
        ['SDK mobile', 'Applications Android (plus tard)', 'Bibliothèque fournie'],
      ]],
      ['h2', 'Les notions à connaître'],
      ['list', [
        '**Paiement (checkout)** : la demande de financement créée quand le client choisit Goblaire Pay.',
        '**Transaction** : le prêt une fois autorisé. C’est elle que vous capturez, annulez ou remboursez.',
        '**Versement** : l’argent que nous vous envoyons, diminué de nos frais.',
        '**Webhook** : un message que nos serveurs envoient aux vôtres quand quelque chose change.',
      ]],
    ],
  },
  {
    slug: 'demarrage-rapide', tab: 'Démarrer', group: 'Bien commencer', title: 'Démarrage rapide',
    lead: 'De zéro à votre premier paiement de test en cinq étapes.',
    blocks: [
      ['h2', '1. Récupérer vos clés de test'],
      ['p', 'Dans le portail marchand, ouvrez **Paramètres › Clés API** et copiez la paire de la **sandbox** : une clé publique (utilisable dans le navigateur) et une clé privée (serveur uniquement).'],
      ['h2', '2. Ajouter le script'],
      ['p', 'Collez ce code dans le `<head>` de toutes vos pages. Le script se charge toujours depuis notre domaine.'],
      ['code', 'html', SCRIPT],
      ['h2', '3. Créer et ouvrir le paiement'],
      ['code', 'javascript', CHECKOUT + `

gpay.checkout.open({
  onSuccess: ({ checkout_token }) => envoyerAuServeur(checkout_token),
  onFail: ({ reason }) => afficherAutreMoyen(reason)   // "canceled" ou "declined"
});`],
      ['h2', '4. Autoriser côté serveur'],
      ['code', 'bash', `curl ${SANDBOX}/api/v1/transactions \\
  -u "CLE_PUBLIQUE:CLE_PRIVEE" \\
  -H "Content-Type: application/json" \\
  -d '{ "checkout_token": "CKT_7Q2M9F", "order_id": "CMD-2412-0091" }'`],
      ['p', 'Vérifiez que `amount` dans la réponse est égal au total de la commande, puis enregistrez l’`id` de la transaction.'],
      ['h2', '5. Capturer après livraison'],
      ['code', 'bash', `curl ${SANDBOX}/api/v1/transactions/TX-8K2P-4QZD/capture \\
  -u "CLE_PUBLIQUE:CLE_PRIVEE" \\
  -H "Idempotency-Key: 6f1c0f5e-2b8e-4e57-9d61-3c1a6c0b7e21" \\
  -X POST`],
      ['note', 'info', 'Les numéros de test et le code SMS de la sandbox seront fournis à son ouverture (à définir). Voir Tester votre intégration.'],
    ],
  },
  {
    slug: 'cles-et-environnements', tab: 'Démarrer', group: 'Bien commencer', title: 'Clés API et environnements',
    lead: 'Deux environnements séparés, deux paires de clés, une authentification simple.',
    blocks: [
      ['h2', 'Les environnements'],
      ['table', [
        ['', 'Sandbox (test)', 'Production'],
        ['API (domaines à définir)', SANDBOX, LIVE],
        ['Script (à définir)', 'cdn-sandbox.goblaire-pay.com/js/v1/gpay.js', 'cdn.goblaire-pay.com/js/v1/gpay.js'],
        ['Argent réel', 'Non : faux clients, faux Mobile Money', 'Oui'],
        ['Messages SMS / WhatsApp', 'Remplacés par un aperçu dans le portail', 'Envoyés'],
      ]],
      ['note', 'warn', 'Une clé de sandbox ne fonctionne pas en production et inversement : l’API répond `401 api-key-wrong-environment`.'],
      ['h2', 'Authentification'],
      ['p', 'Chaque appel serveur utilise l’authentification **HTTP Basic** : nom d’utilisateur = clé publique, mot de passe = clé privée. Toutes les requêtes passent en **HTTPS (TLS 1.2 ou plus)** ; les appels en HTTP sont refusés.'],
      ['code', 'bash', `curl ${SANDBOX}/api/v1/transactions/TX-8K2P-4QZD -u "CLE_PUBLIQUE:CLE_PRIVEE"`],
      ['h2', 'Garder vos clés en sécurité'],
      ['list', [
        'La clé **privée** ne quitte jamais votre serveur : ni dans le JavaScript, ni dans une application mobile, ni dans un dépôt de code.',
        'Rangez-la dans un coffre à secrets ou une variable d’environnement chiffrée.',
        'Seuls les **administrateurs** du compte voient et régénèrent les clés. Régénérez-les au départ d’un employé qui y avait accès.',
        'Activez la double authentification sur le portail et créez un accès nominatif par personne.',
        'N’épinglez pas nos certificats : ils sont renouvelés sans préavis.',
      ]],
    ],
  },
  {
    slug: 'tester', tab: 'Démarrer', group: 'Tester et lancer', title: 'Tester votre intégration',
    lead: 'La sandbox simule tout le parcours : connexion, décision, Mobile Money et webhooks.',
    blocks: [
      ['h2', 'Clients de test'],
      ['p', 'La sandbox fournira un numéro de test pour chaque résultat à vérifier, avec un code SMS fixe. Numéros et code : **à définir**.'],
      ['table', [
        ['Résultat à tester', 'Numéro'],
        ['Approuvé', 'à définir'],
        ['Refusé', 'à définir'],
        ['Approuvé avec acompte', 'à définir'],
        ['Vérification d’identité demandée', 'à définir'],
      ]],
      ['h2', 'Mobile Money de test'],
      ['p', 'La sandbox simulera les paiements M-Pesa, Orange Money et Airtel Money, y compris un solde insuffisant et une absence de réponse de l’opérateur. Numéros de simulation : **à définir**.'],
      ['h2', 'Plan de test avant la mise en ligne'],
      ['steps', [
        'L’option Goblaire Pay s’affiche au paiement, avec le bon montant minimum.',
        'Paiement complet : connexion, choix du plan, confirmation, retour sur votre page de confirmation.',
        'Abandon : le client ferme la fenêtre et revient sur `cancel_url`, la commande reste non payée.',
        'Refus : votre site propose un autre moyen de paiement.',
        'Autorisation, puis capture totale ; capture partielle ; annulation ; remboursement total et partiel.',
        'Les messages « à partir de … $/mois » s’affichent et se mettent à jour quand le prix change.',
        'Votre `order_id` apparaît dans le portail et dans le rapport de versements.',
        'Vos webhooks sont reçus, vérifiés et traités une seule fois.',
      ]],
      ['note', 'info', 'Prévu : tant que vous êtes en sandbox, un bandeau « Mode test » s’affiche dans la fenêtre de paiement.'],
    ],
  },
  {
    slug: 'mise-en-production', tab: 'Démarrer', group: 'Tester et lancer', title: 'Mise en production',
    lead: 'La liste à cocher avant d’accepter de vrais paiements.',
    blocks: [
      ['steps', [
        'Dossier marchand validé (RCCM, identification nationale, compte de versement Mobile Money ou bancaire).',
        'Plan de test de la sandbox entièrement passé.',
        'Clés de **production** dans votre coffre, script de production dans le `<head>`.',
        'Adresse de webhook de production déclarée dans le portail et secret de signature enregistré.',
        'Notre équipe vérifie avec vous un paiement réel de petit montant, puis son annulation.',
        'Prévenez-nous avant une grosse promotion ou une période de pointe (fêtes, vacances scolaires) pour que nous ajustions la capacité.',
      ]],
    ],
  },
  {
    slug: 'ressources', tab: 'Démarrer', group: 'Tester et lancer', title: 'Outils et assistance',
    lead: 'Ce qui vous fera gagner du temps.',
    blocks: [
      ['h2', 'Outils conseillés'],
      ['list', ['**Postman** ou **Bruno** pour appeler l’API à la main.', 'Un capteur de requêtes (webhook.site, par exemple) pour voir nos webhooks en test.', 'Un formateur JSON pour lire les réponses.']],
      ['h2', 'Vidéos'],
      ['p', 'Quatre vidéos courtes arrivent : ajouter le script, afficher les messages promotionnels, ouvrir le paiement, autoriser la transaction.'],
      ['h2', 'Nous écrire'],
      ['p', 'Équipe intégration : ' + brand.email + ', ' + brand.hours + '. Indiquez votre identifiant marchand et l’`id` de la transaction concernée, jamais votre clé privée.'],
    ],
  },

  // ───────────── Intégrations
  {
    slug: 'paiement-en-ligne', tab: 'Intégrations', group: 'Sur votre site', title: 'Paiement en ligne (API directe)',
    lead: 'Le parcours complet sur un site web : script, objet de paiement, ouverture, autorisation.',
    blocks: [
      ['h2', 'Le parcours'],
      ['steps', [
        'Le client choisit Goblaire Pay ; votre page appelle `gpay.checkout({...})` avec la commande.',
        '`gpay.checkout.open()` ouvre notre fenêtre (mode **modal**) ou redirige vers notre page (mode **redirect**).',
        'Le client confirme : vous recevez un `checkout_token` dans `onSuccess` (modal) ou sur `confirmation_url` (redirect).',
        'Votre serveur **autorise** immédiatement avec `POST /api/v1/transactions`. Sans autorisation, le prêt n’existe pas.',
        'Vous vérifiez le montant, enregistrez l’`id` de transaction et marquez la commande « paiement en attente ».',
      ]],
      ['h2', 'Modal ou redirection'],
      ['table', [
        ['', 'Modal', 'Redirect'],
        ['Expérience', 'Fenêtre par-dessus votre page', 'Page Goblaire Pay, puis retour'],
        ['Jeton reçu par', 'Fonction `onSuccess`', 'Requête sur `confirmation_url` (POST ou GET)'],
        ['Conseillé pour', 'Ordinateur, site rapide', 'Mobile, connexions lentes'],
      ]],
      ['h2', 'Les fonctions de rappel'],
      ['code', 'javascript', `gpay.checkout.open({
  onOpen: () => {},                                  // fenêtre affichée
  onSuccess: ({ checkout_token }) => {},             // prêt confirmé
  onFail: ({ reason }) => {},                        // "canceled" | "declined"
  onValidationError: ({ field, message }) => {}      // objet de paiement invalide
});`],
      ['note', 'warn', 'Le refus n’est jamais détaillé au marchand : seul le client en connaît la raison. Proposez simplement un autre moyen de paiement.'],
      ['h2', 'Variante 100 % serveur'],
      ['p', 'Sans script, créez le paiement depuis votre serveur avec `POST /api/v1/checkouts` : vous recevez `checkout_id` et `redirect_url`, vers laquelle vous envoyez le client.'],
      ['h2', 'Donner plus d’informations, obtenir plus d’accords'],
      ['p', 'Un nom complet, un e-mail et, pour un voyage, l’itinéraire complet réduisent les vérifications supplémentaires demandées au client et augmentent le taux d’approbation.'],
    ],
  },
  {
    slug: 'objet-paiement', tab: 'Intégrations', group: 'Sur votre site', title: 'L’objet de paiement',
    lead: 'Tous les champs que vous pouvez envoyer avec `gpay.checkout()` ou `POST /checkouts`.',
    blocks: [
      ['code', 'javascript', CHECKOUT],
      ['h2', 'merchant'],
      ['table', [
        ['Champ', 'Type', 'Description'],
        ['`name`', 'texte', 'Nom affiché au client.'],
        ['`public_key`', 'texte', 'Votre clé publique.'],
        ['`confirmation_url`', 'url', 'Retour après confirmation ; reçoit le `checkout_token`.'],
        ['`cancel_url`', 'url', 'Retour si le client abandonne ou est refusé.'],
        ['`confirmation_url_action`', 'POST | GET', 'Comment le jeton est transmis. POST par défaut.'],
      ]],
      ['h2', 'customer'],
      ['table', [
        ['Champ', 'Type', 'Description'],
        ['`name.first`, `name.last`', 'texte', 'Nom du client.'],
        ['`phone_number`', 'texte', 'Format international, **obligatoire** : +243…'],
        ['`email`', 'texte', 'Facultatif, recommandé.'],
        ['`address`', 'objet', 'Facultatif : `line1`, `city` (Kinshasa…), `province`, `country` (CD).'],
      ]],
      ['h2', 'items[]'],
      ['table', [
        ['Champ', 'Type', 'Description'],
        ['`display_name`', 'texte', 'Nom de l’article.'],
        ['`sku`', 'texte', 'Votre référence (n° de réservation pour un billet).'],
        ['`unit_price`', 'entier', 'Prix unitaire en centimes.'],
        ['`qty`', 'entier', 'Quantité.'],
        ['`item_url`, `item_image_url`', 'url', 'Facultatif : lien et image.'],
        ['`categories`', 'liste', 'Facultatif, ex. `[["Voyage", "Vol"]]`.'],
      ]],
      ['h2', 'Montants et autres champs'],
      ['table', [
        ['Champ', 'Type', 'Description'],
        ['`order_id`', 'texte', 'Votre numéro de commande, repris partout (portail, rapports).'],
        ['`currency`', 'USD | CDF', 'Devise ISO 4217. USD par défaut.'],
        ['`total`', 'entier', '**Obligatoire**, en centimes, taxes et frais compris.'],
        ['`shipping_amount`, `tax_amount`', 'entier', 'Facultatifs, en centimes.'],
        ['`discounts`', 'objet', '`{ "CODE": { "discount_amount": 500, "discount_display_name": "…" } }`'],
        ['`financing_program`', 'texte', 'Programme spécial convenu avec nous (ex. 0 % en 3 mois).'],
        ['`metadata.mode`', 'modal | redirect', 'Mode d’ouverture.'],
        ['`metadata.itinerary`', 'liste', 'Obligatoire pour les agences de voyage. Voir Voyage.'],
        ['`expires_at`', 'date ISO 8601', 'Facultatif : date limite pour terminer ce paiement.'],
      ]],
      ['note', 'info', 'Tous les montants sont des **entiers en centimes** : 420,00 $ s’écrit `42000`. Dates en ISO 8601, en UTC.'],
    ],
  },
  {
    slug: 'voyage', tab: 'Intégrations', group: 'Sur votre site', title: 'Voyage : l’itinéraire',
    lead: 'Obligatoire pour les compagnies et les agences. Il protège contre la fraude et améliore l’approbation.',
    blocks: [
      ['code', 'javascript', `metadata: {
  itinerary: [{
    type: "flight",
    sku: "PNR-QX7K2L",
    display_name: "Kinshasa → Libreville",
    flight_number: "GA 214",
    origin: "FIH",
    destination: "LBV",
    date_start: "2026-12-24T07:30:00Z",
    date_start_local: "2026-12-24T08:30:00",
    fare_type: "economy",
    num_travelers: 2,
    travelers: [
      { first: "Grâce", last: "Mbuyi" },
      { first: "Joël", last: "Mbuyi" }
    ],
    add_ons: [{ display_name: "Bagage 23 kg", unit_price: 4500, qty: 2 }]
  }]
}`],
      ['h2', 'Types acceptés'],
      ['p', '`flight`, `hotel`, `rental_car`, `event`. Pour un aller-retour, envoyez deux éléments `flight`.'],
      ['h2', 'Ce que nous vérifions'],
      ['list', ['Le même billet acheté plusieurs fois avec des comptes différents.', 'Un voyageur absent de la liste des passagers.', 'Une date de départ très proche avec un nouveau client.']],
      ['h2', 'Quand le prix change'],
      ['p', 'Si le tarif n’est plus disponible au moment d’émettre le billet, **annulez** la transaction (`void`) puis créez un nouveau paiement au bon prix : le client n’est jamais débité de la différence sans son accord.'],
    ],
  },
  {
    slug: 'messages-promotionnels', tab: 'Intégrations', group: 'Sur votre site', title: 'Messages promotionnels et bouton',
    lead: 'Affichez « à partir de 35 $/mois » près du prix et un bouton de paiement prêt à l’emploi.',
    blocks: [
      ['h2', 'Le message « à partir de »'],
      ['code', 'html', `<p class="gpay-as-low-as"
   data-amount="42000"
   data-page-type="product"
   data-logo="symbol"
   data-color="orange"></p>`],
      ['table', [
        ['Attribut', 'Valeurs'],
        ['`data-amount`', 'Prix en centimes (obligatoire pour un montant précis).'],
        ['`data-page-type`', '`homepage`, `landing`, `search`, `category`, `product`, `cart`, `payment`, `banner`'],
        ['`data-logo`', '`logo`, `symbol`, `text`'],
        ['`data-color`', '`orange`, `black`, `white`'],
        ['`data-promo-id`', 'Message d’un programme spécial (facultatif).'],
      ]],
      ['p', 'Quand le prix change (option, quantité, date de vol), mettez à jour `data-amount` puis appelez `gpay.ui.refresh()`.'],
      ['note', 'warn', 'Obligation : chaque message « à partir de » garde un lien visible **En savoir plus** vers les conditions (taux, durée, acompte possible). Le script l’ajoute pour vous ; ne le masquez pas.'],
      ['p', 'Sous le minimum, le message devient « Payez en plusieurs fois dès 50 $ ».'],
      ['h2', 'Le bouton de paiement'],
      ['code', 'html', `<div class="gpay-checkout-button"
     data-page-type="cart"
     data-size="large"
     data-theme="dark"
     data-shape="pill"
     data-text="pay-later"></div>`],
      ['p', 'Valeurs : `data-size` small, medium, large ; `data-theme` dark, light ; `data-shape` sharp, rounded, pill ; `data-text` pay-later, checkout, logo-only ; `data-full-width` pour 100 % de largeur. Dans une application d’une seule page, appelez `gpay.ui.renderButtons()` après avoir ajouté un bouton.'],
      ['h2', 'Préqualification'],
      ['p', 'Un clic sur le message ouvre la préqualification : le client connaît son montant disponible avant de choisir, sans effet sur son dossier.'],
      ['h2', 'Mesurer les ventes'],
      ['code', 'javascript', `gpay.analytics.orderConfirmed(
  { order_id: "CMD-2412-0091", total: 42000, payment_method: "goblaire_pay" },
  [{ sku: "GA-FIH-LBV-2412", qty: 1 }]
);`],
    ],
  },
  {
    slug: 'lien-de-paiement', tab: 'Intégrations', group: 'Sans site web', title: 'Lien de paiement (WhatsApp, SMS)',
    lead: 'Vendez par WhatsApp ou au téléphone : le client reçoit un lien et fait sa demande sur son propre téléphone.',
    blocks: [
      ['code', 'bash', `curl ${SANDBOX}/api/v1/checkout-links \\
  -u "CLE_PUBLIQUE:CLE_PRIVEE" \\
  -H "Content-Type: application/json" \\
  -d '{
    "channel": "whatsapp",
    "customer": { "phone_number": "+243990000001", "name": { "full": "Grâce Mbuyi" } },
    "items": [{ "display_name": "Vol FIH → LBV", "sku": "GA-FIH-LBV-2412", "unit_price": 42000, "qty": 1 }],
    "order_id": "CMD-2412-0091",
    "total": 42000,
    "currency": "USD",
    "expires_in_hours": 48
  }'`],
      ['code', 'json', `{
  "link_id": "LNK_4Z8Q1C",
  "url": "https://pay.goblaire-pay.com/l/4Z8Q1C",
  "status": "sent",
  "expires_at": "2026-12-02T10:00:00Z"
}`],
      ['p', '`channel` : `whatsapp`, `sms`, `email` ou `none` (vous partagez l’URL vous-même). Renvoyer le lien : `POST /api/v1/checkout-links/{link_id}/resend`.'],
      ['h2', 'Suivre le client en direct'],
      ['table', [
        ['Événement', 'Signification'],
        ['`checkout_link.sent`', 'Lien envoyé.'],
        ['`checkout_link.opened`', 'Le client a ouvert le lien.'],
        ['`checkout_link.approved`', 'Demande approuvée.'],
        ['`checkout_link.declined`', 'Demande refusée.'],
        ['`checkout_link.confirmed`', 'Prêt confirmé : contient le `checkout_token` à autoriser.'],
        ['`checkout_link.expired`', 'Lien expiré sans paiement.'],
      ]],
      ['note', 'danger', 'Le client fait sa demande lui-même, sur son téléphone. Un vendeur ne remplit jamais la demande à sa place et ne promet jamais l’accord.'],
    ],
  },
  {
    slug: 'boutique-qr', tab: 'Intégrations', group: 'Sans site web', title: 'En boutique : QR code',
    lead: 'Au comptoir ou en agence, sans modifier votre caisse.',
    blocks: [
      ['steps', [
        'Le vendeur saisit le montant dans le portail marchand (ou votre caisse appelle `POST /api/v1/checkout-links` avec `"channel": "qr"`).',
        'Un QR code s’affiche à l’écran ; le client le scanne avec son téléphone.',
        'Le client se connecte, choisit son plan et confirme sur son téléphone.',
        'Le portail (ou votre caisse, via le webhook `checkout_link.confirmed`) passe la vente en « payée » en quelques secondes.',
        'Le vendeur remet l’achat et le reçu. La capture est automatique en boutique.',
      ]],
      ['h2', 'Bonnes pratiques au comptoir'],
      ['list', [
        'Proposer l’option à tous les clients, de la même façon.',
        'Vérifier la pièce d’identité du client.',
        'Ne pas poser de questions sur l’âge, les revenus ou les dettes : c’est notre rôle.',
        'En cas de refus, proposer un autre moyen de paiement avec courtoisie ; le client reçoit l’explication par SMS.',
      ]],
    ],
  },
  {
    slug: 'extensions', tab: 'Intégrations', group: 'Extensions', title: 'Extension WooCommerce (prévue)',
    lead: 'Pour les boutiques WordPress : installer, coller ses clés, régler.',
    blocks: [
      ['h2', 'Réglages prévus'],
      ['table', [
        ['Réglage', 'Choix'],
        ['Activer Goblaire Pay', 'Oui / non'],
        ['Mode', 'Sandbox / production, avec les clés de chaque environnement'],
        ['Transaction', 'Autorisation seule, ou autorisation + capture automatique'],
        ['Ouverture', 'Modal ou redirection'],
        ['Retour en cas d’abandon', 'Panier, paiement, ou adresse personnalisée'],
        ['Messages', 'Pages catégorie, produit, panier ; logo et couleur ; lien « En savoir plus »'],
        ['Montants', 'Minimum (50 $ par défaut) et maximum du panier'],
        ['Gestion', 'Capturer, annuler, rembourser depuis la commande WooCommerce'],
      ]],
    ],
  },

  // ───────────── Gérer les paiements
  {
    slug: 'etats-transaction', tab: 'Gérer les paiements', group: 'Transactions', title: 'États d’une transaction',
    lead: 'Ce qu’une transaction peut devenir, et ce que vous pouvez faire à chaque étape.',
    blocks: [
      ['table', [
        ['État', 'Signification', 'Actions possibles'],
        ['`authorized`', 'Prêt créé, montant réservé. Expire après **30 jours**.', 'capture, void, update, read'],
        ['`partially_captured`', 'Une partie capturée, le reste encore réservé.', 'capture, void, refund, update'],
        ['`captured`', 'Commande livrée ; versement sous ' + terms.payoutDays + ' ; échéancier du client lancé.', 'refund, update, read'],
        ['`partially_refunded`', 'Remboursement partiel, solde restant.', 'refund, update, read'],
        ['`refunded`', 'Entièrement remboursé. Définitif.', 'read'],
        ['`voided`', 'Annulé avant capture, ou autorisation expirée.', 'read'],
        ['`disputed`', 'Litige ouvert par le client.', 'read, répondre au litige'],
      ]],
      ['h2', 'L’objet transaction'],
      ['code', 'json', `{
  "id": "TX-8K2P-4QZD",
  "checkout_id": "CHK_9R2M7Q",
  "order_id": "CMD-2412-0091",
  "status": "authorized",
  "amount": 42000,
  "amount_captured": 0,
  "amount_refunded": 0,
  "currency": "USD",
  "plan": { "type": "pay_in_4", "installments": 4, "every_days": 14 },
  "authorization_expires_at": "2026-12-30T10:00:00Z",
  "created": "2026-11-30T10:00:00Z",
  "events": []
}`],
      ['p', 'Chaque action crée un **événement** (`auth`, `capture`, `void`, `refund`, `update`) avec `id`, `amount`, `fee`, `reference_id` et `created`.'],
    ],
  },
  {
    slug: 'capturer-annuler-rembourser', tab: 'Gérer les paiements', group: 'Transactions', title: 'Capturer, annuler, rembourser',
    lead: 'Les actions de votre back-office, avec des exemples de livraison en plusieurs fois.',
    blocks: [
      ['h2', 'Capturer'],
      ['p', 'Sans `amount`, tout le montant autorisé est capturé. Avec `amount`, vous capturez une partie ; répétez autant de fois que nécessaire dans la fenêtre de 30 jours, sans dépasser le montant autorisé. Nous vous écrivons 7 jours avant l’expiration.'],
      ['code', 'bash', `curl ${SANDBOX}/api/v1/transactions/TX-8K2P-4QZD/capture \\
  -u "CLE_PUBLIQUE:CLE_PRIVEE" \\
  -H "Idempotency-Key: 0b6c…" \\
  -H "Content-Type: application/json" \\
  -d '{ "amount": 30000, "reference_id": "LIV-1" }'`],
      ['h2', 'Annuler (void)'],
      ['p', 'Libère tout ou partie du montant **non capturé**. À utiliser si la commande est annulée avant livraison ou si un article ne sera jamais livré.'],
      ['h2', 'Rembourser'],
      ['p', 'Rend tout ou partie du montant **capturé**, en une ou plusieurs fois. Le remboursement réduit les échéances restantes du client ; s’il a déjà tout payé, nous lui renvoyons l’argent sur son Mobile Money. Un montant remboursé ne peut plus être capturé.'],
      ['h2', 'Exemple : commande livrée en deux fois'],
      ['table', [
        ['Jour', 'Action', 'Montant'],
        ['J0', 'Autorisation (téléphone + écouteurs)', '500,00 $'],
        ['J1', 'Capture du téléphone', '400,00 $'],
        ['J12', 'Écouteurs en rupture : void du reste', '100,00 $'],
      ]],
      ['h2', 'Exemple : annuler une commande déjà en partie livrée'],
      ['p', 'D’abord `void` de la partie non capturée, puis `refund` de la partie capturée.'],
      ['h2', 'Mettre à jour'],
      ['p', '`POST /api/v1/transactions/{id}` avec `order_id`, `shipping_carrier`, `tracking_number` ou un nouveau n° de billet.'],
      ['note', 'info', 'Ajoutez un en-tête `Idempotency-Key` (identifiant unique) sur capture, void et refund : si le réseau coupe, renvoyez la même requête avec la même clé, elle ne sera jamais exécutée deux fois. Clé valable 24 h.'],
    ],
  },
  {
    slug: 'versements', tab: 'Gérer les paiements', group: 'Argent', title: 'Versements et rapprochement',
    lead: 'Retrouvez chaque dollar versé, transaction par transaction.',
    blocks: [
      ['p', 'Paiement en plusieurs fois (prépaiement) : l’argent d’une transaction vous est versé quand **toutes ses échéances sont payées**. Le versement part sur votre compte déclaré, diminué de vos frais et des remboursements faits après un versement : Mobile Money (M-Pesa, Orange Money ou Airtel Money) ou compte bancaire dans l’une des 16 banques agréées par la Banque Centrale du Congo. Le virement bancaire est passé par notre équipe et confirmé sur notre relevé, puis le webhook `payout.paid` vous donne sa référence bancaire. Afrimoney n’est pas encore possible. Le rythme des versements et le montant des frais sont fixés avec vous : à définir.'],
      ['list', [
        'Un remboursement fait **après** le versement d’une transaction est retenu sur le versement suivant (ligne `payout_adjustment`).',
        'Chaque versement est vérifié par deux personnes de notre équipe, et seulement si le rapprochement quotidien avec l’opérateur ne montre aucun écart.',
        'Un nouveau compte de versement n’est utilisé qu’après un délai de sécurité (48 heures, valeur proposée).',
        'Le webhook `payout.paid` vous prévient quand l’opérateur a confirmé le versement.',
      ]],
      ['endpoint', 'GET', '/api/v1/settlements/events', 'Chaque mouvement d’argent : encaissement, remboursement, ligne de versement, frais. Paramètres : from, to (AAAA-MM-JJ), limit (100 max), next_page.'],
      ['endpoint', 'GET', '/api/v1/settlements/daily', 'Un résumé par jour (fuseau de votre boutique) et par devise. Paramètres : from, to.'],
      ['h2', 'Un mouvement'],
      ['code', 'json', `{
  "id": "poi_5c1e…",
  "date": "2026-12-02",
  "at": "2026-12-02T14:09:01Z",
  "event_type": "payout",
  "order_id": "CMD-2412-0091",
  "transaction_id": "7f480a9f-…",
  "sales": 0,
  "refunds": 0,
  "fees": 30,
  "total_settled": 1970,
  "payout_id": "cbc456ea-…",
  "currency": "USD"
}`],
      ['table', [
        ['`event_type`', 'Sens'],
        ['`collection`', 'Une échéance payée par le client (`sales`).'],
        ['`refund`', 'Un remboursement terminé (`refunds`).'],
        ['`payout`', 'La part d’une transaction dans un versement (`fees`, `total_settled`).'],
        ['`payout_adjustment`', 'Une retenue pour un remboursement fait après versement (`total_settled` négatif).'],
        ['`payout_fee`', 'Les frais fixes d’un versement.'],
      ]],
      ['p', 'Les listes sont paginées : `limit`, puis `next_page` dans la réponse, à renvoyer tel quel. Les montants sont en centimes.'],
    ],
  },
  {
    slug: 'litiges', tab: 'Gérer les paiements', group: 'Argent', title: 'Litiges',
    lead: 'Quand un client conteste un achat, répondez avec vos preuves avant la date limite.',
    blocks: [
      ['table', [
        ['Statut', 'Signification'],
        ['`action_required`', 'À vous de répondre avant la date `response_due_by` (15 jours après l’ouverture). Sans réponse, le dossier passe en examen.'],
        ['`under_review`', 'Nous examinons le dossier.'],
        ['`won`', 'Tranché en votre faveur : le calendrier du client reprend.'],
        ['`lost`', 'Tranché pour le client : le montant contesté lui est remboursé, les échéances restantes sont annulées, et le montant est retenu sur vos versements.'],
        ['`partially_lost`', 'Remboursement partiel du client (`customer_won_amount`) ; le calendrier reprend.'],
      ]],
      ['p', 'Motifs : `not_received`, `not_as_described`, `wrong_amount`, `cancellation_not_processed`, `refund_not_processed`, `unrecognized`. Le client ouvre un litige depuis son espace, dans les 60 jours suivant l’achat.'],
      ['steps', [
        'Téléversez vos preuves en PDF (11 Mo maximum) : `POST /api/v1/files`, avec le PDF brut dans le corps et `Content-Type: application/pdf`. Les PDF avec JavaScript, actions automatiques ou fichiers joints sont refusés.',
        'Envoyez-les avec un commentaire : `POST /api/v1/disputes/{id}/evidence` avec `file_ids[]`, `comment` (obligatoire) et, si utile, `delivery` (`carrier`, `tracking_number`, `delivered_on`).',
        'Ou acceptez le litige : `POST /api/v1/disputes/{id}/accept`. Le client est alors remboursé du montant contesté.',
      ]],
      ['p', '`GET /api/v1/disputes/{id}` renvoie la description du client, les preuves des deux côtés et l’historique (`transition_logs`). `GET /api/v1/files/{id}` donne un lien de téléchargement valable 15 minutes, pour vos fichiers uniquement.'],
      ['p', 'Les webhooks `dispute.opened`, `dispute.updated` et `dispute.resolved` vous préviennent à chaque étape. Tant qu’un litige est ouvert, la transaction ne peut pas être remboursée par l’API ni encaissée (erreur 403 `transaction_disputed`), et son argent ne vous est pas versé.'],
    ],
  },
  {
    slug: 'webhooks', tab: 'Gérer les paiements', group: 'Notifications', title: 'Webhooks',
    lead: 'Nos serveurs préviennent les vôtres en temps réel. Vérifiez toujours la signature.',
    blocks: [
      ['h2', 'Événements'],
      ['table', [
        ['Événement', 'Quand'],
        ['`checkout_link.opened`', 'Le client a ouvert le lien de paiement.'],
        ['`checkout_link.confirmed`', 'Le client a choisi son plan : contient le `checkout_token` à autoriser.'],
        ['`checkout_link.expired`', 'Lien expiré sans paiement.'],
        ['`transaction.authorized`', 'Transaction créée avec ses échéances.'],
        ['`installment.paid` / `installment.failed`', 'Une échéance a été payée (avec le reste à payer) ou la demande Mobile Money a échoué (avec le code de l’opérateur).'],
        ['`transaction.paid`', 'Toutes les échéances sont payées : pour un prépaiement, vous pouvez livrer (émettre le billet).'],
        ['`transaction.voided`', 'Transaction annulée : plus aucune échéance ne sera demandée.'],
        ['`transaction.refunded` / `transaction.refund_failed`', 'Un remboursement est terminé (montant de ce remboursement et total remboursé) ou a échoué.'],
        ['`payout.paid`', 'Un versement est confirmé : par l’opérateur (Mobile Money) ou sur notre relevé (virement bancaire, avec `bank_reference`).'],
        ['`dispute.opened` / `updated` / `resolved`', 'Vie d’un litige (voir Litiges).'],
        ['`webhook.test`', 'Message de test envoyé depuis le portail.'],
      ]],
      ['p', 'Pas encore envoyés, car les fonctions correspondantes n’existent pas encore : `checkout_link.sent`, `approved` et `declined` (envoi SMS et décision de crédit), `transaction.captured` et `transaction.authorization_expiring`.'],
      ['h2', 'Format'],
      ['code', 'json', `{
  "id": "evt_9638c42b5093145c1ff6d15f",
  "type": "installment.paid",
  "created": "2026-12-01T09:12:44Z",
  "livemode": false,
  "data": { "transaction_id": "5488df7d-…", "order_id": "CMD-2412-0091", "seq": 1, "amount": 14000, "currency": "USD", "remaining": 28000 }
}`],
      ['p', 'Les messages ne contiennent aucune donnée personnelle du client : identifiants, montants (en centimes) et statuts seulement. Relisez la transaction par l’API si vous avez besoin du détail.'],
      ['h2', 'Vérifier la signature'],
      ['p', 'Chaque envoi porte l’en-tête `GP-Signature: t=1764493964,v1=…`. `v1` est un HMAC-SHA256 de `"{t}.{corps brut}"` avec votre secret de webhook. Refusez le message si aucune signature ne correspond ou si `t` date de plus de 5 minutes. Après un renouvellement du secret, l’en-tête porte **deux** `v1` pendant 24 heures (nouveau secret, puis ancien) : acceptez le message si l’un des deux correspond.'],
      ['code', 'javascript', `import crypto from "node:crypto";

function verifier(corpsBrut, entete, secret) {
  const parts = entete.split(",").map(p => p.split("="));
  const t = parts.find(([k]) => k === "t")?.[1];
  const signatures = parts.filter(([k]) => k === "v1").map(([, v]) => v);
  if (!t || Math.abs(Date.now() / 1000 - Number(t)) > 300) return false;
  const attendu = Buffer.from(crypto.createHmac("sha256", secret).update(\`\${t}.\${corpsBrut}\`).digest("hex"));
  return signatures.some(v => v.length === attendu.length && crypto.timingSafeEqual(attendu, Buffer.from(v)));
}`],
      ['p', 'Autres en-têtes : `GP-Event-Id`, `GP-Event-Type`, `GP-Delivery-Attempt` (numéro de l’essai).'],
      ['h2', 'Répondre et rejouer'],
      ['list', [
        'Répondez **2xx en moins de 10 secondes** (valeur proposée), puis traitez le message en arrière-plan. Les redirections (3xx) ne sont pas suivies et comptent comme un échec.',
        'Sans réponse 2xx, nous réessayons pendant **72 heures**, à intervalles croissants (1 min, 5 min, 15 min, 30 min, 1 h, 2 h, 4 h, 8 h, puis toutes les 12 h).',
        'Un même événement peut arriver deux fois : ignorez un `id` déjà traité. L’ordre d’arrivée n’est pas garanti : fiez-vous à `created` et relisez la transaction en cas de doute.',
        'Votre adresse doit être en HTTPS (port 443), avec un nom de domaine public : les adresses IP et les réseaux internes sont refusés. Déclarez-la dans **Paramètres › Webhooks** du portail, une par environnement.',
        'Le secret (`whsec_…`) n’est affiché qu’une fois. Vous pouvez le renouveler, voir l’historique des envois avec chaque essai, renvoyer un événement ou envoyer un test depuis le portail.',
      ]],
    ],
  },

  // ───────────── Référence API
  {
    slug: 'reference', tab: 'Référence API', group: 'Généralités', title: 'Référence de l’API',
    lead: 'Conventions communes à tous les points d’accès.',
    blocks: [
      ['table', [
        ['Sujet', 'Règle'],
        ['Adresse', `${SANDBOX}/api/v1 (test), ${LIVE}/api/v1 (production) : domaines à définir`],
        ['Authentification', 'HTTP Basic, clé publique : clé privée'],
        ['Format', 'JSON, en-tête `Content-Type: application/json`'],
        ['Montants', 'Entiers en centimes'],
        ['Devises', 'ISO 4217 : `USD`, `CDF`'],
        ['Pays', 'ISO 3166-1 alpha-2 : `CD`'],
        ['Téléphones', 'Format international E.164 : `+243…`'],
        ['Dates', 'ISO 8601 en UTC, sans millisecondes'],
        ['Idempotence', 'En-tête `Idempotency-Key`, valable 24 h, sur toutes les requêtes POST'],
        ['Pagination', '`limit` (100 max) et `next_page` / `prev_page` dans la réponse'],
      ]],
      ['h2', 'Tous les points d’accès'],
      ['endpoint', 'POST', '/checkouts', 'Créer un paiement côté serveur.'],
      ['endpoint', 'GET', '/checkouts/{id}', 'Lire un paiement.'],
      ['endpoint', 'POST', '/checkouts/{id}/update', 'Modifier un paiement non terminé.'],
      ['endpoint', 'POST', '/checkout-links', 'Créer un lien de paiement (WhatsApp, SMS, e-mail, QR).'],
      ['endpoint', 'POST', '/checkout-links/{id}/resend', 'Renvoyer un lien.'],
      ['endpoint', 'POST', '/transactions', 'Autoriser.'],
      ['endpoint', 'GET', '/transactions', 'Lister (filtres : statut, dates, order_id).'],
      ['endpoint', 'GET', '/transactions/{id}', 'Lire (avec `expand=events`).'],
      ['endpoint', 'POST', '/transactions/{id}', 'Mettre à jour.'],
      ['endpoint', 'POST', '/transactions/{id}/capture', 'Capturer tout ou partie.'],
      ['endpoint', 'POST', '/transactions/{id}/void', 'Annuler tout ou partie du non-capturé.'],
      ['endpoint', 'POST', '/transactions/{id}/refund', 'Rembourser tout ou partie.'],
      ['endpoint', 'GET', '/transactions/events', 'Lister les événements.'],
      ['endpoint', 'GET', '/settlements/events', 'Mouvements de versement.'],
      ['endpoint', 'GET', '/settlements/daily', 'Résumé quotidien.'],
      ['endpoint', 'GET', '/disputes', 'Lister les litiges.'],
      ['endpoint', 'GET', '/disputes/{id}', 'Lire un litige.'],
      ['endpoint', 'POST', '/disputes/{id}/evidence', 'Envoyer des preuves.'],
      ['endpoint', 'POST', '/disputes/{id}/accept', 'Accepter un litige.'],
      ['endpoint', 'POST', '/files', 'Téléverser un PDF.'],
      ['endpoint', 'GET', '/files/{id}', 'Obtenir un lien de téléchargement (15 min).'],
      ['endpoint', 'GET', '/promos', 'Textes « à partir de » et plans pour un montant.'],
    ],
  },
  {
    slug: 'erreurs', tab: 'Référence API', group: 'Généralités', title: 'Erreurs',
    lead: 'Une erreur a toujours le même format, et un code stable que votre code peut tester.',
    blocks: [
      ['code', 'json', `{
  "status_code": 400,
  "type": "invalid_request",
  "code": "capture_greater_than_auth",
  "message": "Le montant à capturer dépasse le montant autorisé restant.",
  "field": "amount"
}`],
      ['table', [
        ['HTTP', 'type', 'Exemples de code'],
        ['400', '`invalid_field`', '`missing_field`, `invalid_phone_number`, `invalid_currency`'],
        ['400', '`invalid_request`', '`already_captured`, `capture_greater_than_auth`, `refund_exceeds_capture`, `refund_forbidden_on_authorized`, `void_forbidden_on_captured`, `authorization_expired`'],
        ['401', '`unauthorized`', '`api-key-invalid`, `api-key-wrong-environment`'],
        ['403', '`forbidden`', '`transaction_disputed`, `idempotency_key_reused`'],
        ['404', '`not_found`', '`transaction_not_found`, `checkout_not_found`'],
        ['409', '`conflict`', '`request_in_progress` (même clé d’idempotence en cours)'],
        ['429', '`rate_limited`', 'Trop de requêtes : réessayez après `Retry-After` secondes.'],
        ['500', '`server_error`', 'Réessayez avec la même clé d’idempotence.'],
      ]],
    ],
  },
  {
    slug: 'ref-promos', tab: 'Référence API', group: 'Points d’accès', title: 'GET /promos',
    lead: 'Pour afficher vous-même les textes et les plans, sans le script (application, e-mail).',
    blocks: [
      ['code', 'bash', `curl "${SANDBOX}/api/v1/promos?amount=42000&page_type=product&currency=USD" -u "CLE_PUBLIQUE:"`],
      ['code', 'json', `{
  "promo": {
    "as_low_as": "À partir de 38 $/mois avec Goblaire Pay",
    "headline": "Payez en 4 fois ou en mensualités",
    "disclosure": "Sous réserve d’approbation. Un acompte peut être demandé.",
    "learn_more_url": "https://goblaire-pay.com/comment-ca-marche"
  },
  "plans": [
    { "type": "pay_in_4", "installments": 4, "installment_amount": 10500, "apr": 0, "total": 42000 },
    { "type": "monthly", "installments": 12, "installment_amount": 3791, "apr": 15, "total": 45492 }
  ],
  "min_amount": 5000,
  "max_amount": 1000000
}`],
      ['note', 'warn', 'Si vous affichez `as_low_as`, affichez aussi un lien visible vers `learn_more_url`.'],
    ],
  },
]

export const pageBySlug = (slug?: string) => pages.find((p) => p.slug === (slug ?? 'introduction'))
export const anchor = (s: string) => s.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/[^a-z0-9]+/g, '-').replace(/(^-|-$)/g, '')
export const searchDev = (q: string) => {
  const t = anchor(q)
  if (t.length < 2) return []
  return pages.filter((p) => anchor(p.title + ' ' + p.lead + ' ' + JSON.stringify(p.blocks)).includes(t)).slice(0, 8)
}

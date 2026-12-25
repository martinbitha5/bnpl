# Étude de la documentation développeur d'Affirm

Relevé le 30/11/2026 sur docs.affirm.com (projets *developers* et *payments* : **152 pages**, 1,2 Mo de texte).
**Les 152 pages lues en entier** (guides, recettes, référence API, pages annexes), plus l'onglet *PSP et plateformes e-commerce* (119 pages) : pages génériques, WooCommerce, Stripe, Adyen en boutique, UATP (aérien) et gestion des transactions lues en entier ; les autres (réglages propres à Magento, Salesforce, Shopify, BigCommerce… et fiches partenaires d'une ligne) relevées par titre et résumé, car elles décrivent les écrans de ces logiciels tiers.
Synthèse écrite par nous. **→ GP** = ce qu'on en fait pour Goblaire Pay.

---

## 1. Présentation du site de documentation

- Onglets en haut : *Intro · Getting Started · Affirm Integrations · PSP · eCommerce · Developer Reference · Business Hub*.
- Colonne gauche : arborescence repliable par rubrique. Colonne droite : sommaire « Sur cette page ».
- En haut de chaque page : « Copier la page », menu « Ask AI », recherche ; bouton flottant **Get help**.
- Chaque page existe aussi en **Markdown** (`…/page.md`) et un index **`llms.txt`** liste toutes les pages : pensé pour les IA et les outils.
- Blocs de code multi-langages (cURL, PHP, C#, JavaScript), encadrés d'avertissement (📘 info, 🚧 attention, ❗️ critique), « Recipes » pas-à-pas avec code annoté.

**→ GP** : notre portail développeur reprend cette structure (fait : `/developpeurs`).

## 2. Les vidéos

| Vidéo | Page | Sujet |
|---|---|---|
| « Adding Affirm.js » (1 min 31) | API directe › étape 1 | Ajouter le script au `<head>` du site |
| « Adding Promotional Messaging » | API directe › étape 2 | Afficher « à partir de X $/mois » |
| « Rendering Affirm Checkout (Part I) » | API directe › étape 3 | Construire l'objet checkout et ouvrir le paiement |
| « Rendering Affirm Checkout (Part II) » | API directe › étape 4 | Récupérer le jeton et autoriser la transaction |
| Présentation carte virtuelle | Carte virtuelle › aperçu | Parcours carte virtuelle |
| Présentation Affirm Lite | Affirm Lite › aperçu | Fenêtre de paiement avec remplissage auto |

Liens : `https://player.vimeo.com/video/{941391122, 941391097, 941391078, 941391054, 1119658771, 1013688056}` (pas de titre public, identifiés via la page).
**→ GP** : tourner nos 4 vidéos courtes (1 à 2 min) sur les mêmes étapes, en français.

## 3. Les modes d'intégration

| Mode | Principe | Pour qui |
|---|---|---|
| **API directe** | Script JS sur le site + objet checkout → fenêtre (modal) ou redirection → jeton → autorisation côté serveur | Sites sur mesure |
| **Plugins** | Extension prête (Shopify, WooCommerce, Magento…), sans code | E-commerce standard |
| **Carte virtuelle (VCN)** | Le client est approuvé, on remet au marchand une carte Visa à usage unique (valable 24 h) qu'il encaisse comme une carte | Marchand qui ne peut pas modifier son back-office, places de marché |
| **Affirm Lite** | Bouton + fenêtre ; la carte virtuelle remplit automatiquement les champs carte du site ; page de secours sinon | Intégration ultra légère |
| **Landing page (boutique)** | QR code ou SMS → page mobile → carte virtuelle utilisée à la caisse ; aucune intégration caisse | Boutiques physiques |
| **En boutique (caisse)** | La caisse appelle l'API *Store* → le client reçoit un lien SMS/e-mail → webhook de confirmation → autorisation | Boutiques avec logiciel de caisse |
| **Télévente** | L'agent envoie le lien de paiement ; webhooks *Sent → Opened → Approved/Not_approved → Confirmed* suivis en direct | Ventes par téléphone |
| **SDK mobiles** | iOS / Android, interface fournie | Applications |
| **Express Checkout** | Lancé depuis la fiche produit ; Affirm collecte adresse, livraison et total (US seulement) | Plus tard |
| **Comptes connectés** | OAuth 2.0 + PKCE : client reconnu, sans téléphone ni code (refresh token 180 j, access token 15 min, code de session 60 s) | Plus tard |

**→ GP, ordre de priorité** : 1) **lien de paiement** (WhatsApp / SMS, équivalent API *Store*) ; 2) **API directe** + script JS ; 3) **QR boutique** (équivalent landing page) ; 4) plugin WooCommerce ; plus tard SDK mobile. La carte virtuelle Visa n'a pas d'équivalent simple en RDC : on la remplace par un **code de paiement** à présenter en caisse.

## 4. Le parcours technique (API directe)

1. **Script** chargé dans le `<head>` avec la clé publique, la langue (`locale`) et le pays (`country_code`, alpha-3). URL différente en sandbox et en production.
2. **Messages promotionnels** : élément `affirm-as-low-as` avec `data-amount` (centimes) et `data-page-type` (`homepage`, `category`, `product`, `cart`, `payment`, `banner`…), options logo et couleur ; `affirm.ui.refresh()` quand le prix change. La **préqualification** s'ouvre au clic (montant valable pour le prochain achat ; +30 % de panier selon eux).
3. **Objet checkout** (`affirm.checkout({...})`) :
   - `merchant` : `user_confirmation_url`, `user_cancel_url`, `user_confirmation_url_action` (GET/POST), `public_api_key`, `name` (nom affiché), `use_vcn` ;
   - `shipping` / `billing` : nom, adresse, téléphone, e-mail (les fournir **augmente l'approbation** : demandes de vérification supplémentaire 8 % sans adresse contre 4 % avec) ;
   - `items[]` : `display_name`, `sku`, `unit_price` (centimes), `qty`, `item_url`, `item_image_url`, `categories` ;
   - `discounts`, `metadata` (`mode: modal|redirect`, `platform_type`, `webhook_session_id`, `itinerary`…), `order_id`, `currency`, `financing_program`, `shipping_amount`, `tax_amount`, **`total`** (centimes), `checkout_expiration`.
4. **Ouverture** : `affirm.checkout.open({ onSuccess, onFail, onOpen, onValidationError })`. En mode modal, `onSuccess` reçoit le **checkout_token** ; en redirection, il est envoyé à `user_confirmation_url`.
5. **Autorisation côté serveur** : `POST /api/v1/transactions` avec `transaction_id = checkout_token` et `order_id`. À faire **immédiatement** : sans autorisation, le prêt n'existe pas. Ensuite : vérifier que le montant autorisé = total de la commande, stocker l'`id`, marquer la commande « paiement en attente ».
6. **Gestion** (voir §5), depuis le back-office du marchand ou le portail.

Variante serveur : `POST /api/v2/checkout/direct` renvoie `checkout_id` + `redirect_url` ; on ouvre ensuite la fenêtre avec ce `checkout_id`.

## 5. Transactions : états et actions

| État | Signification | Actions possibles |
|---|---|---|
| `authorized` | Prêt créé, fonds réservés ; expire après **30 jours** | capture, void, read, update |
| `captured` | Commande livrée ; marchand payé sous 2-3 jours ; 1re échéance client à 30 jours (2 semaines en paiement en 4) | refund, read, update |
| `partially_refunded` | Remboursement partiel, solde positif | refund, read, update |
| `refunded` | Entièrement remboursé, irréversible | read |
| `voided` | Annulé ou autorisation expirée | read |
| `disputed` / `dispute_refunded` | Litige ouvert / tranché pour le client | aucune |

- **Capture partielle et captures fractionnées** : plusieurs `capture` avec `amount` dans la fenêtre d'autorisation (ex. livrer un canapé puis un bureau 26 jours plus tard). Sans `amount`, tout est capturé. Le reste non capturé peut être annulé (`void` avec `amount`).
- **Remboursement** : total ou partiel, plusieurs fois, tant qu'il reste un solde ; impossible sur un prêt seulement autorisé (il faut annuler).
- **Mise à jour** : `order_id`, transporteur, n° de suivi, adresse.
- **Idempotence** : en-tête `Idempotency-Key` sur capture, void, refund, litiges (clé valable 24 h ; 409 si une requête identique est en cours).
- Objet transaction : `id`, `checkout_id`, `order_id`, `status`, `amount`, `amount_refunded`, `currency`, `authorization_expiration`, `created`, `provider_id` (prêteur), `events[]`.
- Événement : `id`, `type`, `amount`, `fee`, `fee_refunded`, `reference_id`, `metadata`, `created`.

## 6. Référence API (26 points d'accès)

Base : `https://sandbox.affirm.com` (test) / `https://api.affirm.com` (production). Authentification **Basic** `clé_publique:clé_privée`, HTTPS + TLS 1.2 obligatoires.

| Groupe | Points d'accès |
|---|---|
| Checkout v2 | `POST /checkout/direct`, `POST /checkout/store` (lien SMS/e-mail), `GET /checkout/{id}`, `POST /checkout/{id}/update`, `POST /checkout/resend` |
| Transactions v1 | `POST /transactions` (autoriser), `GET /transactions`, `GET /transactions/{id}`, `POST /transactions/{id}` (update), `/capture`, `/void`, `/refund`, `GET /transactions/events` |
| Règlements v1 | `GET /settlements/events`, `GET /settlements/daily` (pagination par curseur date + UUID) |
| Cartes v2 | `GET /cards/{checkout_id}`, `POST /cards/{id}/finalize`, `POST /cards/{id}/cancel` |
| Litiges v3 | `GET /disputes`, `GET /disputes/{id}`, `POST /disputes/{id}/submit_evidence`, `POST /disputes/{id}/close` |
| Fichiers | `POST /files/upload` (preuves PDF ≤ 11 Mo, nom ≤ 25 caractères), `GET /files/{id}` (lien valable 15 min) |

**Événement de règlement** : `id`, `date` (versement), `effective_date`, `order_id`, `transaction_id`, `event_type`, `sales`, `refunds`, `fees`, `transaction_fees`, `total_settled`, `mdr`, `deposit_id`, `currency`, `attribute` (`CORRECTION`).

**Litiges v3** : webhooks `purchase_dispute_opened` / `_updated` / `_resolved` ; statuts `action_required_merchant`, `no_merchant_action_needed`, `closed_customer_favor`, `closed_merchant_favor`, `closed_customer_partial_favor` ; motifs `product_not_received`, `product_unacceptable`, `incorrect_amount`, `cancellation_not_processed`, `return_not_processed`… ; champs `response_due_by`, `dispute_amount`, `customer_won_amount`.

**Erreurs** : JSON `{status_code, type, code, message, field}` ; types `invalid_field`, `invalid_request`, `unauthorized` ; codes `already_captured`, `api-key-pair-invalid`, `api-key-pair-wrong-environment`, `authorize_period_expired`, `capture_greater_than_auth`, `refund_exceeds_charge`, `refund_forbidden_on_authorized`, `void_forbidden_on_captured`… ; 403 si litige en cours ou clé d'idempotence déjà utilisée.

**Types de données** : montants **entiers en centimes** ; dates ISO 8601 UTC sans millisecondes ; devise ISO 4217 ; pays ISO 3166-1 alpha-2 (le pays de facturation doit correspondre au marché du marchand).

## 7. Voyage (directement utile pour Goblaire Airlines)

- Un marchand de voyage **doit** envoyer `metadata.itinerary[]` : `type` (`flight`, `hotel`, `cruise`, `vacation_rental`, `rental_car`, `event`), `sku` (n° de réservation), `display_name`, options payantes (`add-ons` : assurance, siège…).
- Vol : `flight_number` (code IATA + n°), `origin`, `destination`, `date_start`/`date_end` (UTC) et versions locales, `fare_type`, `num_travelers`, `travelers[]`.
- Ces signaux servent à la **lutte contre la fraude** (achats répétés du même billet, client invité, identité non vérifiée…) et améliorent l'approbation.
- Pas d'adresse de livraison pour un billet : le compte marchand est configuré en conséquence.

## 8. Sécurité et exigences

- Clés : 2 paires (sandbox, production), **seuls les administrateurs** les gèrent ; la publique peut être dans le JS, la privée **jamais** hors du serveur.
- TLS 1.2+, déconseillent l'épinglage de certificat (sinon racines seulement).
- Marchand : chiffrement AES-256 au repos, pas de données personnelles sur appareils mobiles non chiffrés, MFA sur le portail, comptes nominatifs, retrait des accès au départ des employés, secrets dans un coffre (KMS), pas de tests de charge.
- Prévenir à l'avance d'un pic de volume (capacité).

## 9. Tests et mise en production

- Sandbox : faux clients ; **code de vérification `123456`** (ou `1234`), numéro de sécurité sociale fictif `5678`, plus de 18 ans.
- Plan de test : afficher l'option, payer de bout en bout, abandonner (retour à `user_cancel_url`), autoriser, capturer, annuler, rembourser total et partiel, vérifier les messages promotionnels page par page, vérifier `order_id` dans les rapports, désactiver puis vérifier que tout disparaît.
- Bandeau rouge « Vous utilisez la sandbox » tant qu'on est en test.
- Validation finale par l'équipe d'Affirm sur le site de test, puis en production (on ouvre la fenêtre sans finaliser de vrai prêt).
- **Console d'administration** attendue chez les partenaires : activer/désactiver, sandbox/production, clés, *autorisation seule* ou *autorisation + capture*, modal/redirection, montant minimum, messages par page (produit, panier, catégorie, mini-panier), style et couleur du logo.

## 10. Compléments de la lecture complète

**Signature des appels serveur à serveur (Express Checkout)** : en-tête `X-Affirm-Signature: t={horodatage},v0={HMAC-SHA512("{t}.{corps}", clé privée)}` ; rejeter si la signature diffère (401) ou si `t` a plus de 5 minutes ; pendant une rotation de clés, deux empreintes. Le nom d'hôte de l'URL de rappel est vérifié contre une liste blanche par environnement ; le marchand doit autoriser les IP sortantes d'Affirm dans son pare-feu ; réponse exigée en **moins de 5 s** ; erreurs en 422 `{errors:[{error_code, message, fields}]}` (`UNSUPPORTED_SHIPPING_ZONE`, `INVALID_SHIPPING_ADDRESS`, `ORDER_NOT_FOUND`, `CURRENCY_MISMATCH`, `INVENTORY_UNAVAILABLE`, `SHIPPING_METHOD_UNAVAILABLE`, `INTERNAL_SERVER_ERROR`). Le message est affiché tel quel au client. Le total autorisé doit être **exactement** égal au total recalculé, sinon on ne livre pas.

**Carte virtuelle, détails** : `use_vcn: true` + `affirm.checkout.open_vcn({success, error, onValidationError})`, mode modal seulement. Carte à usage unique, valable 24 h, utilisable seulement chez ce marchand. Le marchand peut ne recevoir que le jeton et lire la carte côté serveur (PCI). Fenêtre d'autorisation de 45 jours par défaut. **Finalize** au moins 7 jours après la dernière capture pour libérer le reste au client ; **Cancel** prévu pour les métiers où le prix change souvent (**vols**, enchères) ou les commandes échouent, à ne jamais utiliser après livraison. Pas de vraie carte en sandbox. Erreur fréquente : appeler `open_vcn` avant le chargement du script → envelopper dans `affirm.ui.ready()`.

**En boutique, règles pour les vendeurs** : ne jamais remplir la demande à la place du client, ne jamais promettre l'approbation, proposer l'option à tous sans discrimination, ne pas « préqualifier » en posant des questions sur l'âge ou le crédit, vérifier la pièce d'identité. Le refus n'est **jamais communiqué au marchand** (vie privée), seulement au client. Code PIN à 6 chiffres envoyé au client ; acompte possible, payé directement au prêteur. Autre variante vue chez les PSP : **QR code affiché sur le terminal**, scanné par le client qui finit sur son téléphone, ou **lien de paiement** envoyé par SMS/e-mail/QR.

**Captures fractionnées** : clé d'idempotence **obligatoire** (gardée 30 jours ; même clé → même réponse). E-mail au marchand 7 jours avant expiration de l'autorisation. Un montant remboursé ne peut plus être capturé. Pour annuler une commande partiellement capturée : d'abord `void` du non-capturé, puis `refund` du capturé. Sur WooCommerce, remboursement possible jusqu'à **120 jours** après capture.

**API Promos (serveur)** : `GET /api/promos/v2/{clé_publique}?amount=…&field=ala|modal&page_type=…&use_best_terms=true&show_cta=true` → `promo.ala`, `html_ala`, `headline`, `tagline`, `button`, `html_footer` (mentions légales) et `offer.terms[]` (`installment_count`, `installment_amount`, `apr`, `interest_amount`, `billing_frequency`, `loan_type`, `downpayment_amount`) + montants min/max. Obligation légale : le message « à partir de X $/mois » doit toujours avoir un lien visible vers une page d'explication (URL parallèle de préqualification). Hors fourchette : « Payez avec … sur les commandes de plus de 50 $ ».

**Composants JS** : `affirm.ui.components.create('promo', {amount, pageType, affirmLogoType, affirmLogoColor, category, brand, sku, promoId, learnMoreShow})`, puis `.render('#selecteur')` et `.update()` : créés pendant le chargement, affichés ensuite (moins de latence). **Bouton de paiement** prêt à l'emploi : `div.affirm-checkout-button-container` avec `data-page-type`, `data-size` (small/medium/large), `data-full-width`, `data-theme` (dark/light), `data-shape` (sharp/pill/rounded), `data-button-text` (buy-now/checkout/logo-only), puis `affirm.ui.checkoutButton.render()`.

**Suivi de conversion** : `affirm.analytics.trackOrderConfirmed({orderId, total, paymentMethod}, [{productId, quantity}])` sur la page de confirmation (sert aux tests A/B).

**SDK mobiles** : iOS (CocoaPods/Carthage), Android (Gradle/Maven), configurés avec la clé publique + environnement ; bouton promo natif qui ouvre la préqualification ; délégués succès/annulation/erreur. Attention : les SDK prennent des montants décimaux et les arrondissent en centimes, risque d'écart d'1 centime avec le serveur.

**Comptes connectés, détails** : webhook `linking_status_changed` (HTTPS, réponse 2xx en 30 s, **nouvelles tentatives pendant 72 h** avec délai croissant, secret de signature) ou API de lecture du jeton ; jeton de rafraîchissement chiffré côté serveur, **remplacé à chaque échange** ; principe **« fail-open »** : si l'accélération échoue, on bascule sur le parcours normal sans jamais bloquer le client.

**Litiges v3, détails** : preuves structurées `extra_evidence[]` (`shipping_info` : transporteur, n° de suivi, date de livraison ; `communication_info` ; `return_info`), historique `transition_logs[]` (`type`, `created`), liste filtrable par statut, motif, dates de création/résolution, pagination ; envoi de preuves = `file_ids[]` + `comment` obligatoire.

**Programmes de financement multiples, règles de priorité** : produit inclusif > produit exclusif > catégorie inclusive > catégorie exclusive > taille du panier > période (dates) > programme par défaut. Un programme « exclusif » ne s'applique que si le produit est seul dans le panier ; deux programmes différents de même priorité → aucun (programme par défaut). Le nom du programme figure dans les rapports de règlement. Ils doivent respecter les règles de prêt équitable et de transparence.

**Plugin e-commerce (modèle WooCommerce)**, réglages à copier pour notre extension : activer, titre et description affichés, sandbox, région, clés, langue, mode *autorisation* ou *autorisation + capture*, capture partielle, modal ou redirection, messages dans le paiement, page de retour en cas d'abandon (panier, paiement, URL), messages par page (catégorie, produit, panier), couleur du logo, lien « En savoir plus », minimum (50 $) et maximum de panier, mode débogage, affichage des frais.

**Aérien (UATP)** : la compagnie garde son back-office ; une couche d'orchestration affiche le bouton, le client signe son prêt dans le widget, puis le marchand reçoit un jeton pour finaliser la réservation.

**Marketing** : e-mails promotionnels soumis à validation (5 à 10 jours ouvrables) sauf modèles fournis ; règles anti-spam (identifier la publicité, adresse, désinscription). **Outils conseillés** : webhook.site, Postman, formateur JSON, CodePen.

**→ GP** :
- signer nos webhooks : `X-GP-Signature: t=…,v1=HMAC-SHA256`, avec une fenêtre de 5 minutes et les nouvelles tentatives pendant 72 h ;
- annulation rapide d'un paiement quand le prix d'un billet change ;
- refus jamais communiqué au marchand ;
- bouton et messages prêts à l'emploi ;
- lien visible vers les conditions à côté de chaque « à partir de » ;
- règles de priorité des programmes ;
- règles pour les vendeurs en boutique.

## 11. Ce qu'on en tire pour l'API Goblaire Pay (proposition)

- Même découpage : `checkout` (créer, lien de paiement), `transactions` (autoriser, capturer, annuler, rembourser, mettre à jour, lister, événements), `settlements`, `disputes`, `files`, plus **`webhooks`** (paiement confirmé, échéance payée, litige).
- Montants en **centimes**, devises **USD** et **CDF**, pays **CD**, téléphone **+243** obligatoire (pas d'adresse de livraison obligatoire).
- **Mobile Money** comme moyen de paiement des échéances (M-Pesa, Orange, Airtel) ; pas de carte virtuelle au départ.
- Idempotence, sandbox séparée avec numéros et codes de test, erreurs au même format.
- Itinéraire de vol obligatoire pour les agences de voyage (Goblaire Airlines en premier).
- Doc publique : `/developpeurs` sur le site (fait le 30/11/2026), avec la même navigation.

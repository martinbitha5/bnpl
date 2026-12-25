# Plan de construction du système Goblaire Pay

Version 1 du 30/11/2026. **C'est le plan à suivre, dans l'ordre.** Toute modification passe par une mise à jour de ce fichier.

**Règles de travail**
- **On n'invente rien.**
  - Ce qui n'est pas décidé est marqué **BLOQUANT** (à fournir par le porteur du projet ou un partenaire) ou **à définir**.
  - Le système le garde en **paramètre**, jamais en dur dans le code.
- **Sécurité** : chaque étape respecte `cahier-securite.md` et se termine par le contrôle des alertes Supabase (sécurité et performances).
- **Modèle** : `cahier-modele-partenaires.md`. Goblaire Pay ne prête pas ; les crédits sont accordés par les prêteurs partenaires.
- **Étape terminée** = tous ses critères sont cochés et vérifiés.

---

## 1. Point de départ constaté

- **Projet Supabase `bnpl`** (réf. `pndadmwzujhbaqhfvdmf`, région eu-central-1, Postgres 17) : vide le 30/11/2026. Extensions déjà installées : pgcrypto, uuid-ossp, pg_stat_statements, supabase_vault.
- **Site Goblaire Pay** : pages publiques, centres d'aide et doc développeur, sans aucune partie fonctionnelle.
- **Projet `agence`** (Goblaire Airlines) : déjà connecté à son propre Supabase.
  - Il propose « Paiement en 2, 3 ou 4 fois » **sans frais**.
  - La première échéance est payée tout de suite par Mobile Money ou carte.
  - La dernière échéance tombe **7 jours avant le départ**.
  - Le **billet est émis quand tout est payé**.
  - Paiement possible en **USD ou CDF**.
  - Mobile Money acceptés : M-Pesa, Orange Money, Airtel Money, Afrimoney.

## 2. Réalité du Congo prise en compte

| Réalité | Conséquence dans le système |
|---|---|
| Deux devises courantes : **USD et CDF** | Chaque montant stocké avec sa devise, en unités mineures (entiers). Aucune conversion automatique tant que la source du taux n'est pas choisie (**à définir**). |
| Le **Mobile Money** est le moyen de paiement principal, avec plusieurs opérateurs | Une couche « fournisseur de paiement » unique, un connecteur par opérateur ou agrégateur. Le client choisit son opérateur ; on ne le devine pas d'après le numéro. |
| Connexion Internet **instable**, coupures | Tout appel est rejouable sans doublon (idempotence), files d'attente avec nouvelles tentatives, statut relu chez l'opérateur avant de conclure, pages et réponses légères. |
| Téléphones Android d'entrée de gamme, partage de téléphone | Interfaces légères. Connexion par numéro + code SMS. Vérification renforcée si l'appareil change. |
| WhatsApp très utilisé pour vendre | Lien de paiement partageable (WhatsApp, SMS) dès les premières étapes. |
| Vente en agence et paiement en **espèces** chez certains marchands | Le portail permet d'encaisser par QR code. Les espèces restent hors système, chez le marchand. |
| Pièces d'identité courantes : carte d'électeur, passeport, permis de conduire | Liste des pièces acceptées en **paramètre**, validée avec les prêteurs (**à définir**). |
| Entreprises identifiées par **RCCM, Id. Nat., NIF** | Champs du dossier marchand. |
| Deux fuseaux horaires (Kinshasa UTC+1, Lubumbashi UTC+2) | Dates stockées en UTC. Les échéances sont calculées dans le fuseau du client. |
| Crédit encadré, centrale des risques | Décision prise pour le compte du prêteur, consentement tracé (étapes 7 et 8). |

## 3. Architecture

- **Base de données Supabase (Postgres)**
  - Schéma `public` : uniquement ce que le portail marchand et l'espace client lisent, avec la **sécurité par ligne (RLS)** activée partout.
  - Schéma privé `core` : jamais exposé à l'API. Il contient le grand livre, les clés API hachées, l'idempotence, l'audit, les données des prêteurs et de la centrale des risques.
  - **Aucune écriture d'argent depuis un navigateur** : seulement par des fonctions serveur.
- **API marchande** (`/api/v1`, voir la doc développeur) : des **Edge Functions** Supabase (Deno).
  - Authentification Basic par clé publique + clé privée.
  - Limites de débit et idempotence.
- **Tâches planifiées** (`pg_cron`) : expiration des autorisations, rappels d'échéances, rapprochement quotidien.
- **Files d'attente** (`pgmq`) : envoi des webhooks, traitement des retours Mobile Money.
- **Secrets** : Supabase Vault et secrets des Edge Functions, jamais dans le code.
- **Comptes** : Supabase Auth.
  - Marchands : e-mail + mot de passe + **double authentification (TOTP)** obligatoire.
  - Clients : téléphone + code SMS. Le fournisseur SMS qui livre bien en RDC est **à choisir et tester**.
- **Interfaces** : le site actuel (React), auquel on ajoute le portail marchand et l'espace client.
- **Deux environnements** : sandbox et production, avec des données et des clés séparées. Un projet Supabase distinct pour la production (**à créer** au moment de l'étape 12).

## 4. Les deux types de plans

| | Prépaiement (cas Goblaire Airlines) | Crédit (prêteur partenaire) |
|---|---|---|
| Le client reçoit le produit | Quand tout est payé | Tout de suite |
| Qui avance l'argent | Personne | Le prêteur partenaire |
| Prêteur, centrale des risques | Non | Oui |
| Si une échéance manque | Règle du marchand (annulation, remboursement) : **à définir avec Goblaire Airlines** | Règles du prêteur : **à définir** |
| Disponible | Dès l'étape 5 | Après l'étape 8 (bloquant : partenaires) |

## 5. Étapes

### Étape 1 : Fondations de la base (sans dépendance externe)
- [x] Schéma privé `core`, droits retirés aux rôles publics.
- [x] Types communs : devises USD/CDF, environnements sandbox/live.
- [x] Journal d'audit en **ajout seul** (modification et suppression interdites).
- [x] Marchands (RCCM, Id. Nat., NIF, statut) et membres avec rôles : propriétaire, administrateur, comptable, vendeur, développeur.
- [x] Clés API stockées **hachées**, par environnement, révocables.
- [x] Table d'idempotence.
- [x] **Grand livre en double écriture** : comptes, écritures équilibrées obligatoires, ajout seul.
- [x] RLS activée partout ; un membre ne voit que son marchand.
- [x] Alertes Supabase de sécurité et de performance sans erreur.

### Étape 2 : Comptes marchands et clés API
- [x] Inscription marchand (`create_merchant`), **double authentification exigée** pour toute action et toute lecture du portail, invitation de membres par jeton à usage unique (adresse confirmée et identique exigée), retrait de membres, rôles respectés (un administrateur ne touche pas un autre administrateur ni le propriétaire).
- [x] Dossier : pièces dans un stockage **privé** (PDF/JPEG/PNG, 10 Mo), comptes de versement Mobile Money (+243) ou bancaire, validation par l'équipe avec **double validation** (2 personnes différentes, sans conflit d'intérêts, dossier complet vérifié avant toute validation).
- [x] Création et révocation des clés : clé privée affichée une seule fois, stockée hachée (SHA-256), clés de production réservées aux marchands actifs.
- [x] Edge Function `api-v1` : authentification Basic, limites de débit (par clé et par adresse IP), audit des échecs, erreurs au format de la doc développeur, pas de CORS. Route de test `GET /v1/ping`.
- Remarques :
  - adresse actuelle de l'API : `https://pndadmwzujhbaqhfvdmf.supabase.co/functions/v1/api-v1`. Le domaine propre est **à définir**.
  - l'e-mail d'invitation n'est pas encore envoyé : la fonction renvoie le jeton. Le fournisseur d'e-mails est **à choisir**, et l'envoi est prévu avec le portail (étape 11).
  - alerte Supabase « fonction SECURITY DEFINER appelable par un utilisateur connecté » (12) : **voulu**. Ce sont les actions du portail, et chacune vérifie elle-même la double authentification, le rôle et les limites (tests ci-dessous).
  - tests : 11 scénarios en base et 5 appels HTTP réels (dont une clé révoquée refusée aussitôt), données de test supprimées.

### Étape 3 : Clients et identité
- [ ] Connexion par téléphone + code SMS : **BLOQUANT**, fournisseur SMS à choisir (Supabase Auth l'utilise pour envoyer les codes).
- [x] Fiche client : téléphone +243 confirmé obligatoire. Âge minimal en réglage (**à définir**). Fiche verrouillée après vérification.
- [x] Pièces acceptées (décision du 30/11/2026) : **passeport et permis de conduire**.
  - Fichiers dans un stockage privé, dans le dossier du client.
  - Numéro jamais stocké en clair : il est haché avec un secret gardé dans le coffre Supabase.
  - **Une même pièce ne peut pas servir à deux clients.** Pièce expirée refusée.
  - Validation par l'équipe, à deux personnes.
- [x] Consentements tracés (texte, version, date, adresse IP), en ajout seul. Les textes sont **à rédiger par le juriste**.
- [x] Détection d'un nouvel appareil. La vérification supplémentaire à exiger est **à définir**.
- Tests : 9 scénarios réussis, données supprimées. Migration `…009`.

### Étape 4 : Paiements (checkout) et liens de paiement
- [x] Création d'un paiement par l'API (`POST /v1/checkouts`, `POST /v1/checkout-links`) et lecture (`GET /v1/checkouts/{id}`).
  - Validation stricte : montant entier, total égal à la somme des articles, téléphone +243, USD/CDF, adresses de retour en https.
  - **Idempotence** : rejeu identique, clé réutilisée refusée, requête en cours = 409.
- [x] Liens de paiement :
  - lien sécurisé (jeton de 144 bits jamais stocké en clair), valable 48 h par défaut ;
  - **WhatsApp** : l'API renvoie un lien `wa.me` prêt à envoyer par le marchand ;
  - **QR** : l'API renvoie l'adresse, à afficher en QR.
  - **SMS et e-mail : BLOQUANTS** (fournisseurs non choisis) ; l'API répond clairement `channel_unavailable`.
- [x] Échéancier calculé **côté serveur** :
  - règle de prépaiement d'`agence` reprise telle quelle ;
  - **6 cas comparés au centime et au jour près** avec le code d'agence, tous identiques ;
  - offres en réglage par marchand : nombre d'échéances, jours avant le service, minimum et maximum.
- [x] Page publique du lien (fonction `pay-v1`) :
  - montre seulement la boutique, les articles, le total, les plans et le téléphone masqué ;
  - limite par adresse IP ; seule l'origine du site est autorisée.
- [x] Confirmation par le client connecté (`confirm_checkout`) :
  - le téléphone doit être celui donné par le marchand ;
  - une seule confirmation possible ;
  - le jeton de paiement est rendu une seule fois, pour l'autorisation à l'étape 5 ;
  - historique `created → opened → confirmed` en ajout seul ;
  - expiration automatique toutes les 10 minutes.
- [ ] **Écrans du client** (choix du plan, récapitulatif, confirmation) dans le site : à faire. La confirmation exige la connexion par SMS, **bloquante**.
- **À décider par Goblaire Airlines** (constaté en comparant les calculs) :
  - avec la règle actuelle, si le départ est très proche (ex. demain), la dernière échéance tombe **après** le départ ;
  - identité vérifiée exigée ou non pour un prépaiement (réglage `prepayment_requires_verified_identity`, faux pour l'instant).
- Tests : 10 refus de données invalides, idempotence, page publique (faux jeton, injection, méthode, CORS), 6 contrôles de confirmation. Données de test supprimées. Migrations `…010`, `…011`, API v3.

### Étape 5 : Transactions et encaissement Mobile Money
Fournisseur choisi le 30/11/2026 : **pawaPay**, déjà utilisé par le projet `meet`.
- Jeton **sandbox** copié depuis `meet/api.md` :
  - dans le coffre chiffré Supabase (`pawapay_sandbox_token`) ;
  - dans `.secrets/` (exclu du versionnement).
- Faits lus dans docs.pawapay.io :
  - en RDC : `VODACOM_MPESA_COD`, `AIRTEL_COD`, `ORANGE_COD`, en CDF et en USD ;
  - Vodacom n'accepte aucune décimale en CDF ;
  - **Afrimoney n'est pas proposé par pawaPay**.

- [x] Autorisation `POST /v1/transactions` (avec `checkout_token`) : la transaction et ses échéances sont créées ; idempotente.
- [x] Demande de paiement `POST /v1/transactions/{id}/collect` (`provider`) : dépôt pawaPay sur le téléphone du client, qui valide avec son code Mobile Money.
  - **Une seule demande en cours par transaction**, échéances payées dans l'ordre (faille trouvée en test et corrigée).
- [x] Seule porte du crédit : **relecture chez pawaPay** (`GET /v2/deposits/{id}`) avec statut COMPLETED, montant et devise identiques.
  - Règlement atomique, sans double crédit.
  - Écriture au grand livre : argent chez pawaPay / dû au marchand.
  - Frais pawaPay : **à définir**.
- [x] Tests réels sur le **sandbox pawaPay** avec les numéros officiels :
  - `243813456789` payé, en M-Pesa, Airtel et Orange ;
  - `243813456049` refusé (`INSUFFICIENT_BALANCE`), rien crédité ;
  - double clic refusé ;
  - grand livre équilibré au centime (20,00 $ encaissés = 20,00 $ dus = 20,00 $ payés).
- [x] **Rappel pawaPay** : fonction `pawapay-callback`, qui ne crédite jamais rien et relit chez pawaPay. S'y ajoute une **relecture automatique chaque minute** des demandes sans nouvelle depuis 2 minutes (pg_cron + pg_net).
- [x] **Compte pawaPay** : décision du 30/11/2026, on utilise **le même compte que `meet`**, car c'est la même entreprise qui encaisse.
  - Le jeton sandbox de `meet` reste dans le coffre Supabase (`pawapay_sandbox_token`).
  - Conséquence : pawaPay n'envoie ses rappels qu'à **une seule adresse**, celle de `meet`. Goblaire Pay ne compte donc **pas** sur les rappels : la **relecture automatique chaque minute** règle nos paiements.
  - **Vérifié le 30/11/2026** : un vrai dépôt sandbox M-Pesa, jamais consulté, a été réglé tout seul par la relecture automatique en 2 min 34 s (demande 09:52:29, réglé 09:55:03 UTC), avec ses écritures au grand livre. Les faux rappels (faux statut « COMPLETED », corps illisible) sont restés sans effet.
  - La fonction `pawapay-callback` reste prête. Option possible plus tard, à décider : que `meet` transfère vers elle les rappels qui ne le concernent pas.
  - Le rapprochement devra séparer les paiements Zola (`meet`) et Goblaire Pay sur le même compte pawaPay. Chaque demande Goblaire Pay porte son `clientReferenceId` (« n° de commande:échéance »).
- [x] **Annuler** `POST /v1/transactions/{id}/void` :
  - les échéances non payées sont annulées et plus aucune demande de paiement n'est possible ;
  - ce qui est déjà encaissé n'est **pas** remboursé automatiquement : le montant est décidé par le marchand.
- [x] **Rembourser** `POST /v1/transactions/{id}/refund` (`amount` en centimes, ou rien pour tout le reste), via `POST /v2/refunds` de pawaPay :
  - montant réparti sur les dépôts payés ;
  - un seul remboursement en cours à la fois ;
  - jamais plus que ce qui a été encaissé ;
  - Vodacom sans décimale en CDF ;
  - relecture chez pawaPay avant toute écriture (à la lecture et chaque minute) ;
  - écriture inverse au grand livre.
- [x] **Échéances en retard** : la lecture d'une transaction indique `overdue` (date passée dans le fuseau du marchand, non payée). Aucune pénalité automatique : règles **à définir** avec Goblaire Airlines.
- Test réel sandbox pawaPay (30/11/2026) :
  - 3 × 5 $, échéance 1 payée par Orange ;
  - remboursement avant paiement refusé, remboursement supérieur à l'encaissé refusé, montant à virgule refusé ;
  - remboursement de 2 $ terminé, deuxième remboursement simultané refusé ;
  - annulation de la commande, puis demande de paiement refusée ;
  - remboursement du reste (3 $) : transaction « refunded » ;
  - grand livre à **0 $** des deux côtés.
- [ ] **« Capturer »** : pour un prépaiement, le sens de ce geste reste à définir avec Goblaire Airlines (émission du billet ? versement au marchand ?). Il est volontairement non créé tant que ce n'est pas décidé.
- [ ] Rappels d'échéance au client et gestion des retards : **BLOQUANT**, l'envoi de SMS n'a pas de fournisseur. Les règles de retard sont **à définir** avec Goblaire Airlines.
- [ ] Production : jeton pawaPay **live** non fourni ; la production refuse proprement sans jeton.
- [ ] Paiement lancé par le client lui-même depuis son espace : avec les écrans (étape 11).
- Migrations `…012` à `…015`, API v5, fonction `pawapay-callback` v2.

### Étape 6 : Webhooks sortants
- [x] **Événements** créés dans la même transaction SQL que le changement d'état (rien de perdu si l'envoi échoue, rien envoyé si l'opération est annulée) :
  - `checkout_link.opened`, `checkout_link.confirmed` (avec le `checkout_token`, inutile sans la clé privée du marchand), `checkout_link.expired` ;
  - `transaction.authorized`, `transaction.paid` (tout est payé : le marchand peut livrer), `transaction.voided` ;
  - `installment.paid` (avec le reste à payer), `installment.failed` (avec le code de l'opérateur) ;
  - `transaction.refunded`, `transaction.refund_failed` ;
  - `webhook.test` depuis le portail.
  - Les événements `installment.*`, `transaction.paid` et `refund_failed` sont **ajoutés** à la doc développeur : sans eux, le marchand d'un prépaiement ne saurait pas quand livrer.
  - Pas encore émis, faute de fonction : `checkout_link.sent/approved/declined`, `transaction.captured`, `authorization_expiring`, `dispute.*`, `payout.paid`.
  - Aucune donnée personnelle dans les messages : identifiants, montants, statuts.
- [x] **Signature** HMAC-SHA256 horodatée, en-tête `GP-Signature: t=…,v1=…` sur `"{t}.{corps brut}"`, comme la doc développeur.
  - Secret `whsec_…` propre à chaque adresse, dans le **coffre Supabase**, affiché une seule fois.
  - **Renouvelable sans coupure** : pendant 24 h (réglage), le nouveau et l'ancien secret signent tous les deux (deux `v1`). La doc développeur et son code de vérification sont mis à jour.
- [x] **File pgmq** `webhooks` avec nouvelles tentatives : 1 min, 5 min, 15 min, 30 min, 1 h, 2 h, 4 h, 8 h, puis 12 h, pendant **72 h** au plus (réglages). Échec définitif tracé au journal d'audit.
  - Fonction `webhooks-dispatch`, réveillée toutes les 10 s par pg_cron **seulement** s'il y a un envoi à faire ; protégée par un jeton interne du coffre, vérifié en base.
  - Délai de réponse du marchand : 10 s (valeur proposée, la doc disait « à définir »).
- [x] **Sécurité réseau (SSRF)** : adresse en HTTPS, port 443, nom de domaine public (ni IP, ni `localhost`, ni nom interne, ni nos propres fonctions), contrôlée à l'enregistrement ; puis **résolution DNS à chaque envoi**, toute adresse privée, locale ou réservée refusée ; redirections jamais suivies ; réponse du marchand jamais lue.
- [x] **Historique et gestion pour le portail** (fonctions prêtes, écrans à l'étape 11) : créer, modifier, désactiver une adresse (secrets effacés, envois en attente annulés), renouveler le secret, historique des événements avec chaque essai, renvoyer un événement, envoyer un test (30 par heure).
  - Une adresse par marchand et par environnement. Production : propriétaire ou administrateur d'un marchand actif. Sandbox : aussi le développeur. Double authentification exigée.
  - Conservation : 90 jours (réglage), nettoyage automatique.
- Remarques :
  - **Liste blanche de domaines déclarés** (cahier-securite §3) : aujourd'hui, le domaine déclaré est celui de l'adresse du webhook. La **preuve que le marchand possède ce domaine** est **à définir**.
  - Risque résiduel connu : un domaine qui change d'adresse IP entre notre vérification DNS et l'envoi (« DNS rebinding »). L'environnement Edge Functions ne permet pas d'imposer l'IP vérifiée. À traiter avant la production (proxy de sortie dédié, à décider).
  - Pas de désactivation automatique d'une adresse qui échoue toujours : règle **à définir**.
- Tests (30/11/2026), données de test supprimées :
  - 16 adresses contrôlées (IP, `localhost`, port, identifiants, nos fonctions, fragment…) : toutes bien classées ;
  - droits : sans double authentification, vendeur, production d'un marchand non actif, deuxième adresse, `anon` et `authenticated` sur la file et sur les fonctions d'envoi, faux jeton interne : **tous refusés** ;
  - envoi réel vers un récepteur de test (webhook.site) : signature vérifiée à part avec Node ; mauvais secret et corps modifié refusés ; après renouvellement, les deux secrets valides ;
  - `127.0.0.1.nip.io` bloqué après DNS ; réponse 500 → nouvelles tentatives à 1 puis 5 min ; 302 refusé ; arrêt après 72 h, message archivé et audit écrit ; renvoi du même `id` reçu ; désactivation : envois annulés, secrets effacés du coffre ;
  - parcours complet avec les vraies fonctions (lien ouvert, confirmé, autorisé, échéance payée, échéance échouée, annulation, remboursement réussi et refusé ; puis plan en 2 fois entièrement payé) : **les 13 événements attendus, sans doublon même en rejouant un règlement**. Ce parcours a été annulé en fin de test (rien au grand livre).
- Migrations `…016`, `…017`, fonction `webhooks-dispatch` v1. Alertes Supabase : aucune erreur ; les 8 nouvelles fonctions du portail apparaissent dans l'alerte « SECURITY DEFINER appelable » (voulu, comme à l'étape 2).

### Étape 7 : Prêteurs partenaires
- **BLOQUANT** : identité des partenaires, contrats, grilles, échanges techniques.
- Décision du 30/11/2026 : construire un **squelette neutre**, sans aucun partenaire, aucune valeur de grille, aucune règle de choix du prêteur et aucun rapport inventés. Aucun prêteur n'est enregistré en base.
- [x] **Fiche prêteur** : raison sociale, type (banque ou institution de microfinance), **numéro d'agrément**, RCCM, Id. Nat., NIF.
  - Créée par un administrateur de l'équipe, puis activée par **2 validations** de 2 autres membres de l'équipe (l'auteur ne peut pas valider).
  - Activation **refusée sans numéro d'agrément**.
  - Fiche modifiable seulement avant l'activation, jamais pendant un examen.
  - **Suspension** immédiate par un seul administrateur, car arrêter est toujours sûr. La réactivation exige une nouvelle double validation.
- [x] **Grille d'octroi versionnée** : versions 1, 2, 3…, chacune validée par 2 personnes.
  - Contenu **figé** une fois proposé : ni modification ni suppression, il faut proposer une nouvelle version.
  - Une seule version en vigueur ; l'ancienne est retirée et gardée.
  - Chaque version renvoie au document signé du prêteur (obligatoire).
  - Le **format du contenu est à définir** avec chaque prêteur : il est gardé tel quel et sera interprété à l'étape 8.
- [x] **Enveloppe** : montant maximal par environnement et par devise, versionnée, validée par 2 personnes, figée.
- [x] **Prêteur de chaque transaction** (`lender_id`) : obligatoire pour un crédit, interdit pour un prépaiement (contrainte en base). Cette colonne reste cachée au portail et à l'espace client tant que son affichage n'est pas décidé.
- [x] Fonction serveur `lender_terms` pour l'étape 8 : renvoie la grille et l'enveloppe en vigueur d'un prêteur **actif**, rien sinon.
- [ ] **Affectation des crédits** (quel prêteur pour quelle demande) : règle **à définir** (montant, type de plan, capacité, rotation : cahier-modele-partenaires §3). Elle se branche à l'étape 8.
- [ ] **Consommation de l'enveloppe** (ce qui compte comme « encours ») : **à définir** dans le contrat.
- [ ] **Rapports aux prêteurs** (production, encours, retards, défauts, remboursements) : **bloqués**. Il n'existe encore aucun crédit, et le format d'échange (API ou fichiers) n'est pas connu.
- [ ] **Échange technique** avec chaque prêteur : **BLOQUANT**.
- Tests (30/11/2026), 24 contrôles réussis dans une transaction annulée, rien laissé en base :
  - relecteur qui crée, session sans double authentification, auteur qui valide, même personne deux fois, activation sans agrément, modification pendant l'examen : **refusés** ;
  - rejet puis correction et nouvelle série : activé ;
  - grille vide ou sans document refusée, deuxième proposition simultanée refusée, contenu modifié ou supprimé refusé, version 2 qui retire la version 1 ;
  - conditions en vigueur absentes sans enveloppe, dans une autre devise et pendant une suspension ;
  - lecture directe des tables, accès `anon`, accès d'un non-membre de l'équipe, colonne `lender_id` lue depuis le portail, suppression des validations : **refusés**.
- Migration `…018`. Alertes Supabase : aucune erreur. Les 7 nouvelles fonctions de l'équipe apparaissent dans l'alerte « SECURITY DEFINER appelable » (voulu : chacune vérifie elle-même la double authentification et le rôle).

### Étape 8 : Décision et centrale des risques
- [ ] Consentement, appel à la centrale (connecteur), application de la grille, motif de refus donné au client seulement.
- **BLOQUANT** : accès à la centrale des risques et cadre juridique.

### Étape 9 : Versements et rapprochement
Décisions du 30/11/2026 :
- **prépaiement** : l'argent d'une transaction devient versable quand elle est **payée en entier** ;
- **frais** : réglage **par marchand et par devise** (taux + montant fixe par versement), fixé par l'équipe avec double validation. Sans réglage validé, les versements du marchand sont bloqués ;
- **déclenchement** : un membre de l'équipe prépare le versement, un **second** le valide.

Faits pawaPay lus (docs.pawapay.io/v2, 30/11/2026) :
- `POST /v2/payouts` avec un `payoutId` (UUID) qui rend l'appel rejouable sans doublon ;
- statut relu par `GET /v2/payouts/{id}` ;
- numéros de test RDC pour les versements ;
- montant sans zéro final après la virgule ; Vodacom sans décimale en CDF.

- [x] **Calcul des versements** côté serveur, transaction par transaction : ce qui est dû (encaissé − remboursé) moins ce qui a déjà été versé.
  - Une transaction pas encore payée en entier reste retenue.
  - Un remboursement fait **après** un versement devient une **retenue** sur le versement suivant.
  - Une transaction avec un paiement ou un remboursement en cours est laissée de côté.
  - Vodacom en CDF : le reste en centimes attend le versement suivant.
- [x] **Versement** :
  - préparé par un administrateur de l'équipe, validé par une autre personne (jamais l'auteur ni un membre du marchand) ;
  - tout est **revérifié à la validation** : si le solde a changé, le versement est annulé ;
  - envoyé chaque minute par la fonction `payouts-v1` vers le compte Mobile Money actif du marchand ;
  - **réglé seulement après relecture** chez pawaPay (COMPLETED, montant et devise identiques) : écritures au grand livre (dû au marchand / argent chez pawaPay / frais Goblaire Pay) et webhook `payout.paid` ;
  - en cas d'échec, l'argent redevient versable ;
  - montants, compte et destinataire **figés** dès la préparation ; un versement terminé ne change plus.
- [x] **Blocages** : marchand non actif (en production), compte de versement absent ou trop récent (**48 h**, valeur proposée : délai de sécurité du cahier §5), banque ou Afrimoney, frais non fixés, incident de rapprochement ouvert, aucun rapprochement complet depuis 36 h (valeur proposée).
- [x] **Rapprochement automatique** chaque jour à 02:30, heure de Kinshasa (heure proposée), avec trois contrôles :
  1. chaque encaissement, remboursement et versement terminé des 3 derniers jours est **relu chez pawaPay** ;
  2. chaque opération terminée a exactement une écriture, et aucune écriture n'existe sans opération réelle ;
  3. le solde de chaque marchand et l'argent chez pawaPay selon nos livres sont recalculés au centime à partir des opérations.
  - Tout écart ouvre un **incident qui bloque les versements** concernés : ceux du marchand, ou tous ceux de la devise si l'argent chez pawaPay ne correspond pas.
  - Un incident se résout **à deux** : une personne propose une explication, une autre la confirme.
- [x] **Rapports** :
  - API `GET /v1/settlements/events` (chaque mouvement, paginé) et `GET /v1/settlements/daily` (résumé par jour, fuseau du marchand), comme dans la doc développeur ;
  - portail : `merchant_balances` (solde, versable maintenant, frais, blocage) et `merchant_payouts` (versements et leurs lignes), pour le propriétaire, l'administrateur et le comptable.
- [x] **Compte bancaire** comme compte de versement (demande du 30/11/2026 : « fais-le déjà, on branchera plus tard ») :
  - **16 banques agréées**, prises du registre de la Banque Centrale du Congo (bcc.cd, « Banques agréées », lu le 30/11/2026) avec leur référence d'autorisation ;
  - codes SWIFT et format du RIB **non publiés par la BCC : à définir**. Le contrôle est large (8 à 34 lettres ou chiffres, espaces et tirets retirés) et réglable par banque ;
  - mode **manuel contrôlé**, faute d'API bancaire :
    1. préparé et validé comme un versement Mobile Money ;
    2. un administrateur obtient l'ordre de virement (référence `GP-…`) et enregistre la référence de la banque ;
    3. une **autre personne** confirme après l'avoir vu sur le relevé ; alors seulement le grand livre est écrit (compte bancaire de Goblaire Pay) et `payout.paid` est envoyé ;
  - échec (virement refusé ou retourné) : l'argent redevient versable ;
  - les virements ne passent jamais par pawaPay. Le rapprochement contrôle séparément le compte bancaire dans nos livres ;
  - quand une banque fournira une API, son connecteur remplacera les étapes 2 et 3 (réglage `bank_payout_mode`) ;
  - **à définir** : la banque et le compte de Goblaire Pay d'où partent les virements, et comment l'argent passe de pawaPay à ce compte ;
  - test du 30/11/2026, 21 contrôles dans une transaction annulée : banque inventée, numéro invalide, téléphone invalide, relecteur qui lit l'ordre, confirmation avant exécution, même personne qui exécute et confirme, référence modifiée, envoi à pawaPay ⇒ tous refusés ; versement de 49,50 $ vers Rawbank terminé, grand livre et rapprochement sans écart. Corrigé en test : la personne qui avait validé le versement ne pouvait pas confirmer le relevé (`…023`).
  - Migrations `…022`, `…023`.
- [ ] **Rythme automatique** des versements : **à définir**. Aujourd'hui, l'équipe les déclenche.
- [ ] **Rapprochement avec le solde du compte pawaPay** (relevés `POST /v2/statements`, soldes `GET /v2/wallet-balances`) : impossible tant que le compte est **partagé avec `meet`** et que les **frais pawaPay** ne sont pas connus. Nos opérations sont relues une par une à la place.
- [ ] **Rapprochement avec les prêteurs** : bloqué avec l'étape 7.
- [ ] **Alerte de l'équipe** en cas d'incident : aujourd'hui, seulement le journal d'audit et la liste `staff_list_reconciliation`. L'envoi d'un e-mail ou d'un SMS attend un fournisseur (**BLOQUANT**).
- [ ] **À définir** :
  - les frais déjà prélevés sont-ils rendus au marchand quand une transaction versée est ensuite remboursée ? Aujourd'hui, non ;
  - que devient l'argent d'une transaction **annulée** après un paiement partiel, une fois le remboursement décidé par le marchand ? Aujourd'hui, il reste retenu.
- Tests réels sur le **sandbox pawaPay** (30/11/2026), données supprimées ensuite :
  - 6 encaissements M-Pesa, Airtel et Orange, puis un remboursement de 5 $ ;
  - **versement 1 : 19,20 $** (20 $ − 1,5 % − 0,50 $ de frais de test, transaction B à moitié payée retenue), confirmé par pawaPay ;
  - remboursement de 5 $ après versement, puis **versement 2 : 14,20 $** (B 20 $ − retenue de 5 $ − frais), confirmé ;
  - **versement 3** vers le numéro sandbox en échec : `UNSPECIFIED_FAILURE` relu, rien au grand livre, argent de nouveau versable ;
  - refusés : relecteur ou marchand qui prépare, vendeur qui lit les soldes, deuxième versement en même temps, auteur qui valide, modification des lignes, du montant ou du téléphone, versement terminé relancé, suppression, appels sans le jeton interne (HTTP 401), appels `anon` et `authenticated` aux fonctions internes ;
  - à la validation : incident ouvert → refus ; solde changé → versement annulé ;
  - API des rapports : 7 mouvements sur 2 pages, dates, curseur et `limit` invalides refusés ;
  - **falsification simulée** (1 $ ajouté au grand livre sans dépôt) : 3 incidents ouverts, versements bloqués ; correction par écriture inverse, résolution à deux, puis rapprochement propre (10 opérations relues, 0 incident).
- Corrections trouvées en test :
  - un versement préparé pouvait encore voir ses montants modifiés en base : désormais figé (`…020`) ;
  - le contrôle des écritures orphelines a été ajouté (`…021`).
- Migrations `…019` à `…021`, fonction `payouts-v1` v1, API v6. Alertes Supabase : aucune erreur.

### Étape 10 : Litiges et fichiers
Règles reprises **telles quelles** de ce qui était déjà publié : doc développeur « Litiges » (statuts, motifs, PDF de 11 Mo, liens de 15 min, 403 `transaction_disputed`) et centre d'aide « Ouvrir un litige » (60 jours, 15 jours pour le marchand, échéances suspendues). Les délais sont des réglages, **à confirmer avec le juriste**.
- [x] **Ouverture** par le client, depuis son espace :
  - seulement sur sa propre transaction, dans les 60 jours, s'il a déjà payé quelque chose ;
  - un seul litige ouvert à la fois ; description obligatoire ; 5 par jour au plus ;
  - le client peut ajouter des commentaires.
- [x] **Argent gelé** pendant un litige ouvert :
  - plus d'encaissement (échéances suspendues) ;
  - plus de remboursement par le marchand (403 `transaction_disputed`) ;
  - aucun versement de cet argent au marchand.
- [x] **Preuves en PDF** (API `POST /v1/files`) :
  - contenu vérifié (vrai PDF, fin de fichier) ; PDF avec JavaScript, actions automatiques, fichiers joints, médias ou XFA refusés ;
  - 11 Mo au plus ; stockage **privé** sous un nom aléatoire, avec l'empreinte SHA-256 ;
  - lien signé de **15 minutes** (`GET /v1/files/{id}`), pour les fichiers du marchand seulement.
- [x] **Réponse du marchand** (API) :
  - liste et détail (description du client, preuves, historique) ;
  - envoi de preuves (`file_ids[]`, commentaire, livraison) ⇒ examen ;
  - ou acceptation ⇒ le client est remboursé.
  - Sans réponse sous 15 jours, le dossier passe seul en examen (contrôle chaque heure).
- [x] **Décision de l'équipe à deux** (un administrateur propose avec une explication, une autre personne confirme), seulement après la réponse du marchand ou la fin de son délai :
  - `won` : le calendrier reprend ;
  - `lost` : remboursement du montant contesté et échéances restantes annulées ;
  - `partially_lost` : remboursement du montant décidé, puis le calendrier reprend (**à confirmer avec le juriste**).
- [x] **Écritures** :
  - le remboursement décidé passe par le chemin habituel : enregistré avant l'envoi, envoyé à pawaPay par `payouts-v1`, réglé seulement après relecture, puis écrit au grand livre ;
  - un remboursement après versement est retenu sur le versement suivant ;
  - historique du litige et preuves en ajout seul ; webhooks `dispute.opened`, `updated` et `resolved`.
- [ ] **Fichiers envoyés par le client** (photos, captures) : avec l'espace client (étape 11), qui attend la connexion par SMS (**BLOQUANT**). Aujourd'hui, le client ne peut envoyer que du texte.
- [ ] **Analyse antivirus** des fichiers : aucun service choisi (**à définir**). En attendant, les PDF à contenu actif sont refusés. Risque résiduel : un contenu caché dans un flux compressé du PDF n'est pas détecté.
- [ ] **Lecture des fichiers par l'équipe** (lien signé) : avec le portail de l'équipe (étape 11).
- [ ] **Remise des frais** au marchand quand il perd un litige sur une transaction déjà versée : **à définir** (aujourd'hui, non).
- Test réel sur le **sandbox pawaPay** (30/11/2026), données supprimées ensuite :
  - 3 encaissements réels, 2 litiges ouverts ; autre client ⇒ refusé ; texte trop court ⇒ refusé ; deuxième litige ⇒ refusé ;
  - remboursement et encaissement pendant le litige ⇒ **403 `transaction_disputed`** ; argent retiré des versements ;
  - PDF valide accepté, téléchargé par le lien de 15 min, identique à l'octet près ; PDF avec JavaScript, HTML déguisé en PDF, mauvais type ⇒ refusés ; fichier ou litige d'un autre ⇒ 404 ;
  - preuves avec fichier inconnu ou champ inconnu ⇒ refusées ; preuves valides ⇒ examen ;
  - litige B accepté par le marchand ⇒ **remboursement réel de 10 $ confirmé par pawaPay**, transaction annulée ;
  - litige A : relecteur qui propose, confirmation sans proposition, montant partiel égal au total, auteur qui confirme ⇒ refusés ; décision partielle confirmée par une 2e personne ⇒ **remboursement réel de 5 $ confirmé par pawaPay**, A redevient versable pour 15 $ ;
  - délai : décision trop tôt refusée, puis passage automatique en examen et décision « gagné » ;
  - rapprochement : 5 opérations relues chez pawaPay, aucun écart.
  - Un PDF de test de 599 octets reste dans le stockage privé `dispute-files` : Supabase interdit de le supprimer par SQL. À effacer depuis le tableau de bord (Storage).
- Migration `…024`, API v7, `payouts-v1` v2. Alertes Supabase : aucune erreur.

### Étape 11 : Portail marchand et espace client
- [ ] Portail : tableau de bord, transactions et actions, versements, litiges, clés, webhooks, membres, paramètres.
- [ ] Espace client : plans, échéances, payer maintenant, historique, données personnelles.

### Étape 12 : Intégration Goblaire Airlines, tests, mise en production
- [ ] `agence` appelle l'API Goblaire Pay pour ses plans en plusieurs fois.
- [ ] Tests automatiques de sécurité (cahier, section 11), plan de test complet de la doc développeur.
- [ ] Projet Supabase de production, sauvegardes testées, test d'intrusion externe, liste avant lancement (cahier, section 12).

## 6. Suivi

| Étape | État | Date |
|---|---|---|
| 1. Fondations | **terminée** : migrations `supabase/migrations/2026113000000{1,2,3}`, 13 tests de protection réussis, alertes Supabase sans erreur | 30/11/2026 |
| 2. Comptes marchands et clés API | **terminée** : migrations `…004` à `…007`, Edge Function `api-v1`, 11 scénarios + 5 appels réels réussis | 30/11/2026 |
| 3. Clients et identité | **faite sauf la connexion par SMS** (bloquant : fournisseur SMS). Sécurité réseau renforcée et testée (cahier-securite §13), migration `…008`, API v2 | 30/11/2026 |
| 4. Paiements et liens de paiement | **faite sauf les écrans du client** (bloquant : connexion par SMS) | 30/11/2026 |
| 5. Transactions et Mobile Money | **faite** pour tout ce qui ne dépend de rien : encaissement, relecture automatique, annulation, remboursements, retards (testés en sandbox pawaPay). Restent : relances SMS (bloquant), sens de « capturer » et règles de retard (à décider), jeton live | 30/11/2026 |
| 6. Webhooks sortants | **terminée** : événements, signature, file avec nouvelles tentatives, historique (écrans à l'étape 11). Restent à décider : preuve de possession du domaine, protection DNS rebinding avant la production, désactivation automatique | 30/11/2026 |
| 7. Prêteurs partenaires | **squelette neutre fait** : fiche, grille versionnée, enveloppe, double validation, prêteur sur chaque transaction. Restent **bloqués** : partenaires, contenu des grilles, règle d'affectation, rapports, échange technique | 30/11/2026 |
| 8. Décision et centrale des risques | bloquante (accès à la centrale, cadre juridique) | |
| 9. Versements et rapprochement | **faite** pour le prépaiement et le Mobile Money : calcul, versement à deux, rapprochement quotidien bloquant, rapports API (testés en sandbox pawaPay). Restent : banque (bloquant), rythme automatique, relevés pawaPay (compte partagé), prêteurs, alertes (fournisseur e-mail/SMS) | 30/11/2026 |
| 9 bis. Versements bancaires | **faite** en mode manuel contrôlé (16 banques BCC), prête pour un connecteur bancaire. À définir : compte bancaire de Goblaire Pay, SWIFT et format RIB | 30/11/2026 |
| 10. Litiges et fichiers | **faite** : ouverture, gel de l'argent, preuves PDF, réponse marchand, décision à deux, remboursements réels (sandbox pawaPay). Restent : fichiers du client (SMS bloquant), antivirus, lecture des fichiers par l'équipe (étape 11) | 30/11/2026 |
| 11 et 12 | à faire | |

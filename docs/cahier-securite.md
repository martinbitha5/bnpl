# Cahier des exigences de sécurité — Goblaire Pay

Version 1 du 30/11/2026, pour la **phase 2** (le système : API, portail marchand, espace client, paiement, versements).

Principe : on manipule de l'argent et des données personnelles. **Chaque fonctionnalité est livrée avec ses protections**, testées. Aucune n'est ajoutée « plus tard ».

Les seuils chiffrés (nombre d'essais, durées) sont des **valeurs proposées**, à ajuster après les premiers tests de charge et avec les partenaires.

Référence de travail : les listes OWASP Top 10 (applications web) et OWASP API Security Top 10.

---

## 1. Ce qu'on protège et contre qui

| À protéger | Pourquoi c'est critique |
|---|---|
| Argent : autorisations, captures, remboursements, versements, échéances Mobile Money | Une erreur = perte réelle, double versement, détournement |
| Comptes clients (téléphone + code SMS) | Prise de compte = prêt contracté au nom d'un autre |
| Comptes marchands et clés API | Faux remboursements, détournement des versements |
| Données personnelles (identité, téléphone, historique, résultat de la centrale des risques) | Vie privée, obligations légales, confiance |
| Décision de crédit | Fraude au crédit, usurpation d'identité |
| Disponibilité | Un marchand qui ne peut plus encaisser perd des ventes |

Attaquants à prévoir : fraudeur qui emprunte au nom d'un autre, marchand malhonnête, robot (bot) qui teste des mots de passe ou des codes, employé ou prestataire avec trop d'accès, attaquant réseau, fournisseur compromis.

## 2. Injections et données reçues

- **Injection SQL / NoSQL** : uniquement des requêtes paramétrées ou un ORM, jamais de texte concaténé dans une requête ; compte de base de données de l'application sans droits d'administration.
- **Injection de commandes** : aucun appel au système d'exploitation avec une donnée venant de l'extérieur.
- **XSS (script injecté dans une page)** :
  - échappement automatique de React, sans `dangerouslySetInnerHTML` sur une donnée externe ;
  - en-tête **Content-Security-Policy** strict (scripts de nos domaines seulement) ;
  - les noms d'articles, notes de marchands et messages sont toujours traités comme du texte.
- **Validation** : chaque requête est validée contre un **schéma** (types, longueurs, formats : téléphone E.164, devise USD/CDF, montant entier positif, plafond). Tout champ inconnu est refusé.
- **Affectation de masse** : le client ne peut jamais fixer lui-même `status`, `merchant_id`, `amount_captured`, frais, taux… Ces champs ne sont jamais lus depuis la requête.
- **Fichiers téléversés** (preuves de litige, pièces d'identité) :
  - type vérifié sur le contenu, pas sur l'extension ;
  - taille maximale, analyse antivirus ;
  - stockage hors du serveur web, sous un nom aléatoire ;
  - liens de téléchargement signés et de courte durée.
- **SSRF** (notre serveur forcé à appeler une adresse interne) : les URL fournies par les marchands (webhooks, retour) passent par une liste blanche de domaines déclarés, en HTTPS, sans adresses internes ou privées.
- **Désérialisation, XML, modèles** : aucun objet sérialisé reçu de l'extérieur, pas de XML avec entités externes.

## 3. Force brute, robots et prise de compte

**Connexion client (téléphone + code SMS)**
- Code à 6 chiffres, valable **5 minutes**, à usage unique, stocké haché.
- **5 essais** au plus par code ; ensuite, code annulé.
- Limites par numéro, par appareil et par adresse IP : 3 codes en 15 minutes, puis attente progressive ; blocage temporaire et alerte au-delà.
- Message identique que le numéro existe ou non (pas d'**énumération** des comptes).
- **Changement de SIM (SIM swap)** : vérifier auprès de l'opérateur quand c'est possible ; si la SIM a changé récemment, demander une vérification supplémentaire avant tout nouveau prêt ou changement de numéro.
- Nouvel appareil ou changement de numéro : notification sur l'ancien canal et délai de sécurité.

**Connexion marchand (portail)**
- **Double authentification obligatoire** : application d'authentification ; SMS en secours seulement.
- Mots de passe hachés avec **Argon2id** (ou bcrypt), refus des mots de passe connus des fuites.
- Verrouillage progressif après échecs, alerte au titulaire, **CAPTCHA** après plusieurs échecs.
- Sessions : cookies `HttpOnly`, `Secure`, `SameSite`, expiration après inactivité, déconnexion de toutes les sessions possible.

**API**
- Limites de débit par clé et par IP (réponse `429` avec `Retry-After`).
- Plafonds par marchand : montant par transaction, volume par jour, nombre de remboursements par heure.
- Alerte si une clé est utilisée depuis un pays ou un réseau inhabituel.

## 4. Contrôle d'accès

- **Chaque requête vérifie que l'objet appartient à l'appelant** : une transaction, un client, un versement, un litige. Un `id` ne suffit jamais (première faille de la liste OWASP API, appelée BOLA ou IDOR).
- Identifiants publics **non devinables** (aléatoires), jamais des numéros qui se suivent.
- Rôles côté marchand : propriétaire, administrateur, comptable (lecture des règlements), vendeur (encaissement en boutique, sans remboursement), développeur (clés de sandbox).
- Côté équipe Goblaire : **moindre privilège**, accès nominatifs, double authentification, accès production sur demande et limité dans le temps, revue des droits chaque trimestre.
- **Double validation (« 4 yeux »)** pour les gestes sensibles : changer le compte de versement d'un marchand, remboursement manuel, modifier une limite, effacer une donnée.

## 5. Intégrité de l'argent

- Montants en **entiers (centimes)**, jamais en nombres à virgule ; devise toujours stockée avec le montant.
- **Tout est recalculé côté serveur** : total, échéances, frais, taux. Le navigateur ne décide de rien.
- **Idempotence** obligatoire sur toute opération qui déplace de l'argent (`Idempotency-Key`) : une requête rejouée ne s'exécute jamais deux fois.
- **Accès simultanés** : verrou ou transaction de base de données sur chaque solde. Deux captures ou deux remboursements simultanés ne peuvent pas dépasser le montant autorisé.
- **Grand livre en double écriture**, en ajout seul : on n'efface ni ne modifie jamais une écriture, on la corrige par une écriture inverse.
- **Rapprochement quotidien automatique** avec les opérateurs Mobile Money, les banques et les prêteurs partenaires ; tout écart bloque les versements concernés et alerte l'équipe.
- Changement du compte de versement d'un marchand : vérification, délai de sécurité et notification à tous les administrateurs du compte.
- Les rappels des opérateurs Mobile Money ne sont crus qu'après **vérification de leur signature et contre-interrogation** de l'opérateur (statut relu par l'API).

## 6. Réseau et communications

- **HTTPS partout** (TLS 1.2 minimum, 1.3 de préférence), **HSTS**, redirection du HTTP.
- En-têtes de sécurité :
  - `Content-Security-Policy` ;
  - `X-Content-Type-Options: nosniff` ;
  - `Referrer-Policy` ;
  - `frame-ancestors` (protection contre le clickjacking, sauf pour la fenêtre de paiement, autorisée seulement chez les marchands déclarés).
- **CORS** fermé : seule la clé publique est utilisable depuis un navigateur, et seulement pour les appels prévus.
- **CSRF** : jetons anti-CSRF et `SameSite` sur le portail.
- **Webhooks sortants** :
  - signés (HMAC-SHA256) et horodatés ; tout message de plus de 5 minutes est refusé ;
  - secret propre à chaque marchand et renouvelable ;
  - nouvelles tentatives limitées.
- **Webhooks entrants** (opérateurs, partenaires) : signature vérifiée, liste blanche d'IP si l'opérateur la fournit, **anti-rejeu**.
- **Déni de service** : protection en amont (pare-feu applicatif ou CDN), limites de débit, délais d'attente courts vers les services externes, file d'attente pour les traitements lourds.
- Base de données et services internes **jamais exposés à Internet** ; réseau privé, accès d'administration par bastion avec double authentification.

## 7. Secrets et clés

- Clés API privées, secrets de webhook, clés des partenaires et des opérateurs : rangés dans un **coffre à secrets** (KMS), jamais dans le code, un dépôt Git ou des journaux.
- Clés API marchandes stockées **hachées** côté Goblaire ; affichées une seule fois à la création.
- **Rotation** des clés possible sans interruption (deux clés valides pendant la transition) ; révocation immédiate en cas de doute.
- Scan automatique des dépôts pour détecter un secret publié par erreur.

## 8. Données personnelles

- Chiffrement **au repos** (base, sauvegardes, fichiers) et **en transit**.
- Chiffrement supplémentaire au niveau du champ pour les données les plus sensibles : numéro de pièce d'identité, résultat de la centrale des risques.
- **Minimisation** : on ne collecte que ce qui sert à la décision et au recouvrement ; durée de conservation définie pour chaque donnée.
- **Consentement** du client avant toute consultation de la centrale des risques, avec trace (date, version du texte accepté).
- Le **motif d'un refus** n'est communiqué qu'au client, jamais au marchand.
- Rien de personnel dans les URL, les journaux, les messages d'erreur ou les outils d'analyse ; masquage dans les journaux (téléphone `+243 •••• 01`).
- Accès aux données par l'équipe **journalisé** et justifié.
- Droits du client (accès, rectification, suppression dans les limites légales) traités par un circuit vérifié.

## 9. Fraude au crédit

- Vérification d'identité à l'inscription (pièce + selfie, ou méthode retenue avec les partenaires).
- Signaux de risque :
  - appareil ou numéro partagé entre plusieurs comptes ;
  - SIM récente ;
  - vitesse anormale ;
  - même billet ou même article acheté plusieurs fois ;
  - voyageur absent de l'itinéraire.
- Plafonds pour un nouveau client, qui augmentent avec un bon historique.
- Surveillance des marchands : taux de remboursement ou de litige anormal, ventes fictives, marchand qui paie lui-même pour ses clients.
- Liste de blocage partagée (numéros, appareils, pièces) mise à jour à chaque fraude avérée.

## 10. Journaux, surveillance et réponse aux incidents

- **Journal d'audit** inviolable (ajout seul) pour chaque action sensible : qui, quoi, quand, depuis où, avant et après.
- Alertes en temps réel sur :
  - échecs de connexion en rafale ;
  - pics de remboursements ;
  - changements de compte de versement ;
  - erreurs de rapprochement ;
  - usage d'une clé depuis un lieu inhabituel.
- **Plan de réponse aux incidents** écrit : qui décide, comment couper une clé ou un marchand, comment prévenir les partenaires, les clients et les autorités si nécessaire.
- Sauvegardes chiffrées, **testées par restauration**, copie hors du site principal ; objectifs de reprise après incident définis.

## 11. Développement et livraison

- Revue de code obligatoire pour tout ce qui touche l'argent, l'authentification ou les données.
- Analyse automatique :
  - dépendances vulnérables (fichier de verrouillage, mises à jour suivies) ;
  - code (SAST) ;
  - secrets.
- **Tests automatiques de sécurité** : injection, accès à l'objet d'un autre marchand, rejeu, double capture simultanée, dépassement de montant, code SMS en force brute.
- Environnements séparés (développement, sandbox, production), **aucune donnée réelle** hors production.
- **Test d'intrusion** par un tiers indépendant avant le lancement, puis chaque année et après chaque changement majeur.
- Si nous traitons un jour des numéros de carte : conformité **PCI DSS**, idéalement en confiant la carte à un prestataire certifié pour ne jamais la voir.

## 12. Liste à cocher avant le lancement

- [ ] Toutes les entrées validées par schéma ; aucune requête construite par concaténation.
- [ ] Limites de débit et verrouillages actifs sur la connexion, le code SMS et l'API.
- [ ] Chaque point d'accès vérifie l'appartenance de l'objet.
- [ ] Idempotence et verrous sur toutes les opérations d'argent ; test de double capture simultanée passé.
- [ ] Rapprochement quotidien automatique en place.
- [ ] Secrets dans le coffre ; scan des dépôts propre.
- [ ] En-têtes de sécurité, HSTS et CSP en place.
- [ ] Webhooks signés dans les deux sens.
- [ ] Journal d'audit et alertes testés.
- [ ] Sauvegarde restaurée avec succès.
- [ ] Test d'intrusion externe passé, failles corrigées.
- [ ] Plan d'incident écrit et connu de l'équipe.

---

## 13. État vérifié (tests du 30/11/2026, projet Supabase `bnpl`)

Attaques réelles lancées depuis Internet contre l'API et la base :

| Attaque | Résultat |
|---|---|
| Fausse adresse IP (en-tête `X-Forwarded-For` falsifié) pour contourner le blocage | **Échoue** : la passerelle Supabase remplace l'en-tête par la vraie adresse |
| Force brute sur les clés API | **Bloquée** au 21e échec en 15 min depuis une même adresse |
| Injection SQL dans la clé ou dans l'adresse | **Bloquée** par le pare-feu réseau de Supabase avant notre code ; notre code n'assemble jamais de SQL à partir des données reçues |
| Méthodes inattendues (PUT, DELETE, OPTIONS depuis un site pirate) | Refusées (405), aucun en-tête CORS |
| Corps non JSON, JSON invalide, tableau au lieu d'objet | Refusés (415 / 400) |
| Corps trop gros (taille déclarée ou envoi par morceaux) | Taille déclarée > 1 Mo refusée avant lecture. Lecture réelle arrêtée à 1 Mo : vérifié **localement** avec la même fonction (1 000 001 octets, 50 Mo, taille déclarée mensongère). En ligne, l'envoi de 1,1 Mo depuis Kinshasa a pris 162 s et la plateforme a coupé la requête (503) avant notre contrôle : un envoi lent ne peut donc pas occuper le serveur plus de ~150 s. |
| Adresse de 3 000 caractères | Refusée (414) |
| Lecture, écriture ou appel de fonction **sans compte** via `/rest/v1` | Tous refusés (401) ; schéma privé invisible |
| Lecture des fichiers du stockage sans droit | Liste vide |
| Dépôt de fichier hors de son dossier, `../`, sous-dossier, plus de 30 fichiers | Refusés |
| Même passeport utilisé par deux clients (même tapé différemment) | Refusé et tracé |

Réponses de l'API : identifiant de requête, en-têtes `Content-Security-Policy`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, `nosniff`, HSTS ; aucun message d'erreur interne transmis.

### Limite connue : l'administrateur de la base
Les tables en ajout seul (audit, grand livre, historiques, consentements) refusent toute modification ou suppression par l'application **et** par le serveur. Un **administrateur de la base** peut cependant désactiver ces protections (mode `session_replication_role`). Cela a été constaté le 30/11/2026, en nettoyant des données de test. La protection doit donc venir de l'extérieur de la base :
- [ ] très peu de personnes avec l'accès administrateur au projet Supabase de production, avec double authentification ;
- [ ] journal des actions d'administration (extension `pgaudit` ou journaux Supabase) conservé hors de la base ;
- [ ] sauvegardes régulières conservées hors de Supabase, pour pouvoir prouver et réparer toute altération ;
- [ ] rapprochement quotidien automatique (§5) : une écriture effacée ou modifiée apparaît comme un écart.

## 14. Réglages du tableau de bord Supabase (fait le 30/11/2026 depuis le navigateur, projet `bnpl`, organisation « Police Bagage », offre **FREE**)

- [x] **Mots de passe** :
  - 12 caractères minimum ;
  - minuscules, majuscules, chiffres et symboles obligatoires ;
  - mot de passe actuel exigé pour le changer ;
  - changement réservé à une connexion récente.
- [x] **Changement d'e-mail sécurisé** (confirmation sur l'ancienne et la nouvelle adresse) : déjà actif.
- [x] **Codes et liens envoyés par e-mail** : validité réduite de 1 h à **10 minutes** (valeur proposée).
- [x] **Confirmation d'e-mail** obligatoire à l'inscription : déjà active. **Connexions anonymes** : désactivées.
- [x] **Double authentification par application (TOTP)** : active.
- [x] **Chiffrement SSL imposé** sur toutes les connexions à la base. Vérifié ensuite : la base et l'API fonctionnent.
- [x] **Adresses de redirection** : liste vide, donc aucune redirection autorisée. L'adresse principale reste `localhost:3000` : à remplacer par le vrai domaine dès qu'il est choisi (**à définir**).
- [x] **Limites d'Auth gardées volontairement** : 30 connexions ou vérifications de code par 5 minutes et par adresse IP. En RDC, les opérateurs mobiles regroupent beaucoup de clients derrière une même adresse : serrer davantage bloquerait des clients honnêtes. La force brute est déjà arrêtée côté base (§13).
- [ ] **Protection contre les mots de passe divulgués** : **refusée par Supabase sur l'offre FREE** (« available on Pro Plans and up »). À activer en passant à l'offre Pro.
- [x] **CAPTCHA Cloudflare Turnstile** : actif sur toutes les connexions et inscriptions Supabase Auth (30/11/2026).
  - Widget « Goblaire Pay » en mode géré, compte Cloudflare du porteur du projet.
  - Clé publique dans `src/config/brand.ts` (`turnstileSiteKey`). La clé secrète a été saisie dans Supabase par le titulaire et ne figure nulle part dans le code.
  - Vérifié par appels réels : sans jeton → `captcha_failed (no captcha_token found)` ; faux jeton → `invalid-input-response` (la clé secrète est donc reconnue par Cloudflare).
  - **À faire** :
    - ajouter le vrai domaine au widget dans Cloudflare (aujourd'hui `localhost` seulement) ;
    - afficher le widget sur les pages de connexion et d'inscription du site. Jusque-là, **aucune inscription ni connexion par e-mail n'est possible**, ce qui est voulu tant que le site n'est pas branché.
- [ ] **Restrictions réseau de la base** (adresses autorisées en connexion directe) : à faire quand les adresses fixes de l'équipe sont connues. Mal réglées, elles couperaient l'accès.
- [ ] **E-mails** : le service d'envoi par défaut de Supabase est limité à **2 e-mails par heure**, ce qui est insuffisant pour de vrais marchands. Un fournisseur SMTP est **à choisir** (étape 11).
- [ ] Ne jamais partager la clé `service_role` ni la mettre dans le site : elle n'est utilisée que par les fonctions serveur.

# Étude du centre d'aide acheteurs d'Affirm Canada

Étude des **58 articles Affirm** (et 15 propres à Shop Pay, survolés) de helpcenter.affirm.ca, de sa structure et de son parcours « Nous joindre », le 30/11/2026.
Rédigé avec nos mots. Index des liens : [`references/index-centre-aide-acheteurs-affirm.md`](references/index-centre-aide-acheteurs-affirm.md).
Côté marchands : [`etude-centre-marchands-affirm.md`](etude-centre-marchands-affirm.md).

> **→ GP** = ce qu'on en retient pour Goblaire Pay. ✅ = déjà présent dans notre centre d'aide (`src/help/content.ts`).

---

## 1. Structure du centre

- **Accueil** : grande recherche avec suggestions, 6 tuiles de sujets, « Comment fonctionne… » (4 articles), « Articles à la une » + « Afficher plus », bloc « Besoin d'aide ? Obtenez de l'aide ». ✅
- **Sujets** : *À propos · Compte et paiements · Litiges et remboursements · Sécurité et confidentialité · Prêts · Shop Pay*. Chaque sujet contient des sections, et chaque section des articles. ✅
- **Article** : fil d'Ariane, étiquette de section, sommaire en tête pour les articles longs, « Cet article a-t-il été utile ? », articles connexes, et un **bouton d'action dans l'article** (« Demander un remboursement », « Contester un achat », « Mettre à jour mon numéro »). Ce bouton ouvre directement le bon formulaire. ✅ partiel
- Les formulaires sont **dans** le centre d'aide (pas de lien vers un e-mail).
- 404 : « Nous l'avons cherché, mais nous n'avons pas pu le trouver ». ✅
- **Assistant IA** de clavardage sur le compte (mentionné), qui vérifie l'identité par code SMS.

**→ GP** : ajouter des **boutons d'action dans les articles**, reliés à nos formulaires (remboursement, litige, changement de numéro, paiement accidentel).

## 2. Parcours « Nous joindre » (arbre complet)

Message d'en-tête : « Pour une meilleure assistance, connectez-vous ». Puis le motif, le sous-motif et une **seule action recommandée** (souvent « Appelez-nous », avec le temps d'attente affiché), plus d'autres options.

| Motif | Sous-motifs |
|---|---|
| **Litiges** | Frais · Rapport de solvabilité · Paiements inexacts · Remboursements |
| **Paiements** | Je dois effectuer un paiement · Préoccupation sur mon prochain paiement · Question générale · Paiement accidentel · Annuler un paiement programmé · Annuler le prélèvement automatique · Mettre à jour un moyen de paiement |
| **Prêts existants** | Prêt radié · Remboursements · Détails du prêt · Annulations de commande · Paiements · Relevés et documents |
| **Commandes et achats** | Frais · Remboursements · Annulations · Demandes · Refus · Autre |
| **Demandes et refus** | Demandes · Refus · Autre |
| **Mon compte** | Paiements · Relevés et documents · Questions juridiques · Accès à la connexion · Mettre à jour mes informations · Autre |
| **Sécurité et fraude** | Demande sur mes données personnelles · Signaler une activité non autorisée · Changer d'e-mail · Changer de numéro |
| **À propos** | Question sur le service · Question sur les plans · Question hors service client · Déposer une plainte · Autre |
| **Rapport de solvabilité** | Impact sur mon dossier · Problème avec mon dossier · Inexactitudes |
| **Autre chose** | Déposer une plainte · Préoccupation sur mon prochain paiement · Problème pendant ma commande |

**→ GP** : notre parcours (`/aide/nous-joindre`) suit déjà ce principe ✅. À compléter : motifs **Plaintes** (obligation réglementaire), **Relevés et documents**, **Données personnelles**, **Prêt radié / recouvrement**.

## 3. Règles du produit, côté client (ce que disent les articles)

### Compte et connexion
- Compte créé **à la caisse**, dans l'**application** ou sur le **site**. **Numéro de mobile local obligatoire** (preuve d'identité).
- Inscription dans l'app : numéro → **code SMS** → nom légal complet + e-mail → date de naissance → créer.
- Connexion : numéro + **code à 6 chiffres** par SMS ; dans l'app, possibilité d'un **code d'accès, de l'empreinte ou de la reconnaissance faciale**.
- **Changer de numéro** : uniquement par formulaire (créer un nouveau compte ne marche pas). Changer d'e-mail : dans les paramètres.
- **Notifications** : rappels automatiques par e-mail et SMS **3 jours avant chaque échéance** ; « STOP » ou « START » par SMS ; les codes de connexion ne peuvent pas être coupés.
- **Fermer le compte** : seulement une fois tout réglé, par demande, sans effet sur le crédit ; ensuite plus d'historique, et **impossible de rouvrir** (il faut recréer un compte).
- Vérification d'identité pour modifier le compte : lien vers un formulaire avec **photos en direct d'une pièce d'identité** (passeport, carte, permis), à renvoyer **sous 3 jours**.
- Dépannage technique : connexion, navigateur pris en charge, mise à jour de l'app, cache, VPN.

### Demande et décision
- Étapes : panier → choisir le BNPL → numéro → (création de compte) → **code SMS à 4 chiffres** → décision.
- **Aucune limite au nombre de plans** en même temps ; la décision tient compte de l'historique de paiement, du crédit utilisé, de l'ancienneté et des comptes récemment ouverts.
- **Préqualification** : estimation du montant possible, sans obligation ni effet sur le crédit. **Pas une garantie** : elle peut changer, par exemple après un paiement manqué.
- **Refus** : message bref, puis explication par e-mail ou courrier.
- **Identité non vérifiée** : si les données ne correspondent pas aux registres publics ; formulaire pour corriger.
- **Acompte** : demandé quand le client n'est pas admissible au montant total ; **imposé, non modifiable, non choisi**. Prélevé à la confirmation ; la première mensualité arrive un mois plus tard. Si la commande échoue, une **retenue temporaire** peut apparaître et disparaît en 7 à 10 jours.
- **Plan « en traitement »** : confirmé, mais il devient définitif **à l'expédition**. Les dates exactes d'échéance ne sont connues qu'à ce moment-là ; messages envoyés sous ~2 jours.
- **Pas de confirmation de commande** = commande probablement non aboutie : vérifier dans le compte et toujours attendre la page de confirmation du marchand.
- Une vérification de crédit **« douce »** à la création du compte (visible, mais sans effet sur la cote).

### Payer
- Moyens : **carte de débit** ou **prélèvement bancaire** ; carte de crédit parfois pour l'acompte. Gérer ses moyens dans *Paramètres › Moyens de paiement* (+ ou X).
- Payer : *Prêts › Payer › montant et date › moyen › vérifier › soumettre* (site) ; *Gérer › achat › montant, date, moyen › Payer maintenant* (app). On peut **programmer** un paiement.
- **Échéances** : la première environ 1 mois après la finalisation, puis **le même jour chaque mois**. Chaque plan a ses propres dates. **Dates non modifiables**, pas de délai supplémentaire. On ne peut **pas regrouper** plusieurs plans en un seul paiement.
- **Paiement anticipé** : toujours gratuit, et il réduit les intérêts restants.
- **Trop-payé** : un paiement supérieur à l'échéance réduit le **capital** (moins d'échéances ou une dernière plus petite) mais ne décale pas la prochaine échéance. Plusieurs paiements dans la même période : l'excédent passe sur le mois suivant. Remboursement possible sur demande ; trop-payé sur le solde total = remboursé automatiquement.
- **Paiement accidentel** : demande d'annulation **sous 3 jours**, remboursement **intégral seulement** (pas partiel), en 3 à 10 jours ouvrables ; attention à l'échéance qui approche.
- Annuler un **paiement programmé** ou un **prélèvement automatique** : **jusqu'à 24 h avant**.
- **Prélèvement automatique** : à activer ou désactiver au moins 24 h avant l'échéance.
- **Retard** : pas de frais de retard. Un paiement partiel laisse la différence due à l'échéance ; on peut appeler pour noter une « promesse de paiement ». Les retards réduisent les chances d'obtenir d'autres plans.
- **Plan radié** : après plusieurs mois sans paiement, l'achat peut être radié ; contacter le service pour connaître les options.
- **Difficultés** (ex. pandémie) : formulaire dédié « je vais manquer un paiement ».
- **Relevé de compte** disponible sur demande par téléphone ; identifiant du plan à la fin de chaque e-mail de rappel et dans *Détails*.

### Commandes, retours, litiges
- Commande, livraison, retours : **toujours le marchand d'abord**.
- **Annulation** avant expédition : plan supprimé comme s'il n'avait jamais existé ; après : remboursement intégral, ~21 jours, jusqu'à 90 jours en cas de retard.
- **Remboursement** : visible comme un **ajustement dans le calendrier du plan** sous 3 à 5 jours après confirmation du marchand (sinon formulaire). Continuer à payer en attendant. Les intérêts payés ne sont pas rendus.
- **Litige** : seulement si le marchand ne règle pas le problème, et **dans les 60 jours** suivant l'achat (le délai peut différer pour une commande jamais reçue). Pas de litige sur un plan « en traitement ». Le client répond à des questions et joint des **preuves** ; le marchand a **15 jours** pour répondre ; décision en ~15 jours ; **paiements suspendus pendant le litige**. Gagné : remboursement intégral moins les intérêts payés. Perdu : l'échéancier reprend et les échéances suspendues sont **dues immédiatement**.

### Sécurité et données
- Fraude sur le compte : **le client n'est pas responsable** des achats non autorisés. Signalement avec des questions, des captures, un **rapport de police** et une pièce d'identité.
- Prélèvement inconnu : un non-client doit voir avec sa banque ; un client vérifie dans *Gérer* (prélèvement automatique ?).
- **Codes** : 6 chiffres pour la connexion ou le service client ; des **codes à 5 chiffres dans les rappels permettent de payer en répondant au SMS** ; on ne demande **jamais** un code par appel, SMS ou e-mail non sollicité.
- **Alerte fraude** et gel de crédit chez les bureaux de crédit : vérification d'identité par SMS ou appel avant toute décision.
- Contrôles renforcés si l'appareil ou le lieu change ; double authentification possible.
- Demande d'accès aux données (loi canadienne sur la vie privée) par bouton dédié.
- Les procédures judiciaires passent par un agent légal à une adresse postale, jamais par e-mail.

### Divers
- L'**app** a un onglet Accueil pour chercher des **magasins partenaires** (fiche magasin + « Magasiner en ligne »).
- Pages **événementielles** (ex. soldes d'un grand marchand) : dates, durées et taux proposés, minimum de panier, produits exclus (cartes-cadeaux…).
- Engagement affiché : **intérêts simples**, le total accepté n'augmente jamais.

## 4. Ce que ça change pour Goblaire Pay

**Contenu à ajouter à notre centre d'aide** (`src/help/content.ts`) — ✅ **fait le 30/11/2026** : les 10 articles ci-dessous ont été ajoutés (53 articles au total), « paiement accidentel », « trop-payé », « signaler un problème » et « plan en traitement » ont été mis à jour, et le parcours « Nous joindre » a reçu 9 nouveaux sous-motifs (litige, plainte, données personnelles, plan radié, relevé, difficulté de paiement, etc.).
1. *Préqualifié mais non approuvé* ; *Plan en traitement jusqu'à l'émission du billet ou la livraison* ✅ partiel.
2. *Trop-payé* (affectation au capital) ✅ partiel ; *Paiement accidentel* : 3 jours, remboursement intégral seulement.
3. *Annuler un paiement programmé ou le prélèvement automatique 24 h avant*.
4. *Je ne peux pas regrouper mes plans* ; *Dates d'échéance non modifiables* ✅.
5. *Litige* : délai de 60 jours, preuves, 15 jours pour le marchand, paiements suspendus, issue.
6. *Plan radié / recouvrement* et *Je vais manquer un paiement* (formulaire « difficulté »).
7. *Rouvrir mon compte* (impossible) ; *Fermer mon compte* ✅.
8. *Codes SMS* : différence entre code de connexion et code de paiement rapide par SMS ✅ partiel.
9. *Retenue temporaire de l'acompte*.
10. *Plaintes* (circuit réglementaire) et *Accès à mes données*.

**Règles produit à fixer pour le système** :
- OTP SMS : 6 chiffres pour la connexion (déjà dans `Auth.tsx`), **code de paiement par réponse SMS** pour les Mobile Money moins connectés.
- Rappels J-3 automatiques (SMS + WhatsApp), STOP et START.
- Première échéance mensuelle à J+30 de la finalisation (capture) ; même jour chaque mois.
- Affectation des paiements : intérêts courus → capital ; excédent → capital ou échéance suivante (règle ci-dessus).
- Litige : fenêtre de 60 jours, suspension des échéances, réponse marchand sous 15 jours.
- Radiation après X mois d'impayés (à définir) ; jamais de frais de retard.
- Vérification d'identité par photo **en direct** de la carte d'électeur ou du passeport, avec délai de 3 jours pour les changements sensibles.

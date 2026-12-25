# Étude du centre d'aide marchands d'Affirm Canada

Étude complète des **117 articles** et de **409 captures d'écran** de businesshub.affirm.ca/hc/fr-ca, le 30/11/2026.
Rédigé avec nos mots : ce sont des constats sur leur fonctionnement, puis ce qu'on en retient pour **Goblaire Pay (RDC)**.
Index de tous les articles avec liens : [`references/index-centre-marchands-affirm.md`](references/index-centre-marchands-affirm.md).

> Légende : **→ GP** = décision ou idée pour Goblaire Pay.

---

## 1. Le modèle économique

- Le marchand paie une **commission en % du montant (« taux d'escompte marchand », MDR) + des frais fixes par transaction**. Le taux dépend du programme choisi, de la taille et du profil de risque du marchand.
- **Aucun** frais d'intégration, mensuel ou annuel. Pas de volume minimum.
- Le client paie **0 à ~32-36 % de TAP** selon son profil et le programme. **Aucuns frais pour le client** : ni retard, ni remboursement anticipé, ni frais annuels, ni ouverture ou fermeture de compte.
- Un programme **0 % TAP** coûte plus cher au marchand (il « achète » le taux à la place du client). Il peut être permanent ou limité dans le temps. Les clients non admissibles au 0 % se voient proposer des plans avec intérêts.
- Le BNPL **porte tout le risque** de non-paiement et de fraude. Le marchand est payé d'avance, en totalité, moins les frais.
- Positionnement : « on ne gagne pas d'argent sur les retards », contrairement aux cartes de crédit.
- Chiffres affichés aux marchands : panier moyen +25 % (+85 % chez les clients qui paient en plusieurs fois), 60 % d'achats répétés. Selon leurs sondages, sans paiement en 4 fois, les clients auraient retardé l'achat (34 %), ne l'auraient pas fait (27 %), auraient acheté moins (18 %) ou moins cher (11 %).

**→ GP** : commission % + frais fixes par vente, 0 frais d'abonnement. Option « 0 % » payée par le marchand (utile pour les agences de voyage et l'électronique). Ne jamais facturer de frais de retard. N'afficher nos propres chiffres de performance qu'une fois mesurés.

## 2. Les produits

| Produit | Principe | Chez Affirm Canada |
|---|---|---|
| **Payez en 4** | 4 versements sans intérêts toutes les 2 semaines | Paniers de 50 $ à ~1 000 $ |
| **Versements mensuels** | 3, 6, 12 mois (jusqu'à 36 ; 60 chez l'ancien PayBright) | Taux fixe, mensualités égales |
| **Paiement adaptatif** | Le client voit 1 à 3 plans parmi les deux produits selon son panier et son profil | Produit phare |
| **Préqualification** | Le client connaît son « pouvoir d'achat » sans engagement et sans impact sur son crédit | Valable 7 jours (vu sur les captures) |
| **Carte virtuelle** (« Affirm Lite ») | Carte Visa à usage unique pour payer chez un marchand non intégré ou en boutique | Valable 24 h |
| **En magasin / télévente** | QR code ou URL du magasin ; ou le vendeur envoie un lien par SMS et e-mail depuis la caisse | Sur dossier |

- **Limites** : panier minimum 50 $ CA. Financement maximum 10 000 $ ; au-delà, un acompte couvre le reste, jusqu'à 15 000 $ de panier. Le marchand peut fixer un plancher plus élevé.
- Pas de limite au nombre de plans simultanés pour un client ; l'historique est pris en compte.

**→ GP** : lancer avec **Payez en 4 + mensuel 3/6/12 mois** et l'affichage adaptatif (1 à 3 plans), plus la **préqualification** (pouvoir d'achat). Fixer minimum et maximum en USD dans `src/config/brand.ts`. Remplacer la « carte virtuelle » par un **code de paiement / QR** adapté à la RDC (Mobile Money, caisse).

## 3. Le parcours du client (vu sur les captures)

**En ligne** (fenêtre par-dessus le site marchand, ou redirection) :
1. Le client choisit le BNPL à la caisse.
2. **Barre de progression en 3 étapes** : *Vérifier → Choisir un plan → Revoir les détails*.
3. Nouveau client : prénom et nom **tels que sur la pièce d'identité**, date de naissance, e-mail, consentements ; « J'ai déjà un compte ».
   Client existant : numéro de mobile puis **code SMS** (4 à 6 chiffres).
4. Décision en ~10 à 15 s, avec un écran d'attente rassurant (squelettes de chargement + message).
5. **Cartes de plans** : mensualité, durée, intérêts, **total des paiements**. Étiquettes possibles : « Offre du magasin — économisez sur les intérêts », « Mensualité la plus basse ». Mention « Nous n'aimons pas les frais, nous n'en facturons aucun ».
6. **Récapitulatif** : plan choisi (bouton « Modifier »), **frise des échéances datées** (« dates estimées »), interrupteur **prélèvement automatique**.
7. Lecture et acceptation du **contrat de prêt** et de l'**autorisation de prélèvement**, puis retour sur la page de confirmation du marchand.
8. Refus : message court à l'écran, explication détaillée par e-mail.

**En boutique (QR)** : affiche avec QR, le client scanne, se connecte, voit une **jauge « Préqualifié pour dépenser X $ »** (offre valable 7 jours), choisit un plan, accepte, puis présente un écran « **Montrez ce code au caissier** » (titulaire, montant, temps restant).

**→ GP** : reproduire ce parcours dans la future caisse Goblaire Pay : 3 étapes, identité (nom sur la carte d'électeur ou le passeport), OTP SMS, cartes de plans avec total, frise d'échéances, prélèvement Mobile Money, contrat clair. En boutique : QR + code de paiement à montrer en caisse.

## 4. Le cycle de vie d'une transaction (« charge »)

```
Autorisé ──capturer──▶ Capturé ──rembourser──▶ Partiellement remboursé ──▶ Remboursé
   ├──annuler──▶ Annulé                   └──litige──▶ Contesté ──▶ (gagné) ou Litige remboursé
   └──30 jours sans capture──▶ Autorisation expirée
```

| Action | Règle |
|---|---|
| **Capturer** | À l'expédition ou à l'émission du billet. Lance le versement au marchand **et** le calendrier de paiement du client. |
| **Annuler** | Seulement si non capturé. **Sans frais** pour le marchand. Irréversible : le client doit refaire une demande. Un acompte éventuel est rendu. |
| **Rembourser** | Seulement si capturé, total ou partiel, plusieurs fois possible, **jusqu'à 400 jours**. Irréversible. Rendu au client sous 3 à 10 jours ouvrables. |
| **Mettre à jour** | Infos de livraison ou n° de commande. |

- **Fenêtre d'autorisation** : 30 jours par défaut, extensible sur demande de l'administrateur (non rétroactif). Option « capture automatique » (supprime la possibilité d'annuler).
- **Remboursement partiel** : imputé sur la **dernière échéance**, puis l'avant-dernière, etc. Les mensualités restantes ne changent pas.
- Les intérêts déjà payés par le client ne sont pas rendus. La **commission et les frais du marchand ne sont jamais rendus** après capture. D'où le conseil : **annuler avant de capturer** plutôt que rembourser.
- Relance d'une autorisation expirée : possible seulement si le produit est déjà livré, sans acompte, et à cause d'un problème technique.
- **Demande d'arrêt d'expédition** : le BNPL peut demander au marchand de ne pas expédier une commande suspecte (fraude). Les frais engagés sont remboursés hors cycle.
- Bonnes pratiques marchand : politique de retour visible, capturer vite, ne jamais saisir une commande à la place du client, ne jamais traiter une commande non autorisée.

**→ GP** : c'est le **cœur du futur système** (table `charges` + journal d'événements). Statuts : `authorized`, `captured`, `voided`, `auth_expired`, `partially_refunded`, `refunded`, `disputed`, `dispute_refunded`. Pour un billet d'avion : capture à l'émission du billet.

## 5. L'argent : règlements (versements au marchand)

- Calcul quotidien automatique : **ventes capturées − remboursements − frais** de la veille.
- **Versement seulement si le solde est positif.** Un solde négatif (remboursements plus élevés que les ventes) est compensé sur les ventes suivantes. Sinon, **prélèvement automatique sur le compte du marchand** (clause du contrat).
- Calendrier chez eux, en UTC : calcul à 03h05, validation à 05h30, virement lancé à 21h30, rapport livré le lendemain avant 03h45, argent sur le compte en 1 à 3 jours ouvrables. Rien le week-end ni les jours fériés : le lundi regroupe vendredi, samedi et dimanche.
- Plusieurs prêteurs partenaires, donc parfois **plusieurs dépôts par jour**, chacun avec un `deposit_id`.
- **Retards possibles** : examen des risques, vérifications manquantes (bannière dans le portail), coordonnées bancaires erronées.
- **Paiements hors cycle** : remboursement au marchand d'un litige mal tranché, frais d'arrêt d'expédition.
- Changement de compte bancaire : par le support uniquement, avec preuve (chèque annulé, relevé) **et** vérification d'identité (date et montant du dernier dépôt, ou 4 derniers caractères de la clé API privée). Délai de 1 à 2 jours.

### Rapport de règlement (CSV résumé + détaillé)

| Colonne | Sens |
|---|---|
| `date`, `charge_created_date` | Date de l'événement, date de création du plan |
| `charge_id` | Identifiant permanent de la transaction |
| `transaction_id` | Identifiant unique de chaque événement (capture, remboursement…) |
| `order_id` | N° de commande fourni par le marchand |
| `event_type` | `loan_captured`, `loan_refunded`, `dispute_opened`, `dispute_resolved`, `merchant_fee`, `fee_adjustment`, `refund_voided`, `split_capture`… |
| `sales`, `refunds`, `fees`, `total_settled` | Montants ; somme de `total_settled` par `deposit_id` = montant reçu en banque |
| `txn_fees`, `merchant_name`, `financing_program`, `entity_name`, `deposit_id`, `dispute_reason` | Options |

- Accès : portail (télécharger), **envoi programmé par e-mail** (quotidien, hebdomadaire, mensuel) ou **SFTP**.
- **Rapprochement** : additionner `total_settled` par `deposit_id`, comparer au relevé bancaire, puis suivre chaque commande par `order_id`.

**→ GP** : versements quotidiens sur **compte bancaire ou Mobile Money marchand**, en USD (et CDF si demandé). Même logique de solde, de compensation et de rapport CSV. Le prélèvement automatique du marchand en cas de solde négatif doit figurer au contrat.

## 6. Le portail marchand (vu sur les captures)

Menu de gauche : **Accueil · Transactions (« Charges ») · Règlements · Journaux API · Clés API · Documentation API · Aide · Paramètres** (Autorisations, Rapports planifiés). Plus tard : **Programme de financement** et **Financement promotionnel** (programmer une promo 0 %).

- **Accueil** : volume, panier moyen, **taux d'approbation**, entonnoir de conversion, répartition par âge, profil de crédit et appareil ; **liste de démarrage** jusqu'au premier versement.
- **Transactions** : tableau paginé, filtre de période (aujourd'hui, 24 h, 7 j, 30 j, 365 j, tout, personnalisé), **recherche** par n° de commande, n° de plan, statut, montant, e-mail, nom ou téléphone du client.
  **Fiche** : nom du client en titre, *« 100,00 $ Montant total »* + **pastille de statut**, boutons **Capturer** et **Annuler** (ou champ montant + **Rembourser**), résumé (date, n° de plan, **date d'expiration de l'autorisation**, solde), lignes du panier, livraison, taxes, adresses, historique des événements.
- **Règlements** : tableau *ID de dépôt · Date · Ventes · Remboursements · Frais · Net versé*, plus « Télécharger le rapport » et « Configurer les rapports par e-mail ».
- **Journaux API** : chaque appel (date UTC, statut HTTP, méthode, point d'accès), recherche par statut, point d'accès, IP, n° de requête, de paiement ou de transaction ; détail requête et réponse.
- **Clés API** : clé publique, clé privée (copier), clé produit financier (rare), URL de l'API, URL du script JS. Une paire **sandbox** et une paire **production**, séparées.
- **Paramètres › Autorisations** : liste des membres (e-mail, statut *Actif*, rôle *Administrateur* ou non), « Ajouter des membres » (plusieurs e-mails + message), « Modifier » le rôle, « Supprimer ». Les nouveaux membres sont non-administrateurs par défaut ; un e-mail ne peut être lié qu'à un seul compte marchand.
- **Sécurité** : connexion par e-mail et mot de passe (8 caractères min.) ou Google ; **double authentification par SMS** (option e-mail), « se souvenir de cet appareil » 30 jours. Les pièces jointes du support ne sont accessibles qu'après connexion.
- Widget d'**aide en bas à droite** du portail (rechercher, ouvrir un ticket).

**→ GP** : notre portail aura exactement ces écrans. Ajouts RDC : versements Mobile Money, liens de paiement WhatsApp, QR boutique, CDF/USD.

## 7. API et intégration

- Deux voies : **plugins de plateformes** (sans code : WooCommerce, Shopify, Magento… une quarantaine) ou **API directe** (développeur).
- Points d'accès : `POST /checkout` (lancer), `POST /charges` (autoriser), `GET /charges/{id}`, `POST /charges/{id}/capture`, `/void`, `/refund` (montant facultatif), `/update`.
- Montants **en centimes** (100,00 $ = `10000`). TLS 1.2 minimum.
- Réglages d'un plugin : sandbox oui/non, clés, mode *autoriser seulement* ou *autoriser + capturer*, affichage **fenêtre (modal)** ou **redirection**, couleur, messagerie promo par page (catégorie, produit, panier), minimum et maximum de commande, journal de débogage.
- **Messagerie promotionnelle** : un script JS + un élément HTML `as-low-as` avec `data-page-type` (product, cart, homepage, banner…) et `data-amount` en centimes, plus une fonction `refresh()` quand le prix change. Elle affiche « À partir de X $/mois » et ouvre une fenêtre « En savoir plus » ou préqualification. Une fenêtre **co-marquée** (logo et image du marchand) est possible.
- Étapes de l'API directe : 1. clés → 2. développement → 3. tests → 4. déploiement. Le BNPL **vérifie le site de test** avant d'activer la production.
- Erreurs fréquentes : clés sandbox en production (ou l'inverse), clé publique et privée inversées, une paire de clés par site, compte pas encore approuvé.
- Page **d'état du service** publique (API, app, sandbox, incidents passés, abonnement aux alertes).

**→ GP** : API REST du même modèle (montants en centimes USD), **sandbox dès le début**, plugin **WooCommerce** en priorité, **lien de paiement** sans code, widget « 4 × X $ » à copier-coller, page d'état du service.

## 8. Devenir marchand (onboarding)

1. Formulaire d'intérêt (8 champs, page Entreprises).
2. Création du compte marchand (e-mail neuf) ; le portail est visible mais **rien ne fonctionne avant validation**.
3. « Configurer votre compte » : infos de l'entreprise, identité du dirigeant, choix d'un **plan tarifaire**.
4. Examen sous **3 à 5 jours ouvrables** (relance après 2 semaines) ; refus possible, nouvelle demande permise.
5. Contrat signé en ligne, activation, puis intégration en sandbox, test et passage en production.
6. Critères : vendre aux consommateurs du pays, compte bancaire local, **site en ligne**, prix en monnaie locale, respect de la **politique des commerces interdits**.
- **Changements d'entité** (nouveau propriétaire, fusion, rachat, nouveau n° fiscal, nouveau nom ou URL) : demande au support avec pièces justificatives (contrat de vente, actionnaire à plus de 25 %, statuts, preuve bancaire), traitée en **7 à 10 jours ouvrables**, avec un avenant au contrat.
- **Fin de partenariat** : demande au support ; régler tout solde négatif (prélèvement) ; lettre de résiliation ; **retirer tous les logos et messages** du site et des réseaux.
- Plusieurs sites ou entités : un compte ou contrat par entité juridique.

**→ GP** : documents RDC = **RCCM, ID nationale, NIF**, pièce d'identité du gérant, preuve de compte (relevé bancaire ou attestation Mobile Money marchand). Accepter les marchands **sans site** (lien WhatsApp ou boutique) : c'est notre avantage local.

## 9. Conformité et marketing

- **Tout support marketing** du marchand qui mentionne le BNPL (bannière, e-mail, réseaux sociaux, promo 0 %) doit être **validé avant publication** (5 à 10 jours). Un support non conforme peut faire suspendre le partenariat.
- Si un taux précis est cité, il faut afficher **toute la fourchette de taux** et un **exemple représentatif** (montant, durée, mensualité, coût total). Citer « 3, 6 ou 12 mois » déclenche aussi cette obligation.
- Mots interdits ou à éviter : « 0 % » seul (dire « TAP de 0 % »), « Achetez maintenant, payez plus tard » (dire « payez au fil du temps », « en plusieurs versements »), « prêt » (dire « plan de paiement »). Le paiement en 4 se dit toujours « **sans intérêt** », jamais « 0 % TAP ».
- **Charte de rédaction** : ton *tranchant mais pas sarcastique, sincère mais pas mièvre, direct mais pas dur, encourageant mais pas irresponsable*. Majuscule seulement en début de phrase, **aucun astérisque ni renvoi** (honnêteté), pas d'émoji en marketing, « toutes les 2 semaines » plutôt que « bihebdomadaire », « pouvoir d'achat » pour la préqualification, « clients » plutôt que « utilisateurs ».
- **Changement de programme** : mettre à jour tous les messages du site sous 30 jours (sinon un client voit « sans intérêt » et reçoit 17 %).
- Kit fourni au marchand : logos et boutons (indigo et blanc, plusieurs tailles), **modèles de page « Payer avec … »** (titre, 3 étapes, 3 promesses *Transparent · Flexible · Équitable*, FAQ, mentions légales), **bannière d'accueil**, **FAQ prête à coller**, affiches PDF et InDesign pour la boutique (chevalet de comptoir, affiches 22×28 et 24×36, vitrine), modèles d'e-mails et de réseaux sociaux, liste de vérification par programme.
- Programme de **parrainage marchand**, témoignages par année, formations en ligne de 25 à 30 min (FR et EN).

**→ GP** : créer notre propre **charte de rédaction**, notre **kit marchand** (logos, affiches A4 et A3, chevalet de comptoir avec QR, textes WhatsApp, page modèle « Payer avec Goblaire Pay », FAQ prête à coller) et un **circuit de validation** des promos. Vérifier les règles de la **BCC** (Banque centrale du Congo) sur la publicité du crédit.

## 10. Support marchands

- Horaires 6h-17h (heure du Pacifique) ; réponse sous 24 à 48 h ouvrables.
- Canaux : widget d'aide (portail et centre d'aide), formulaire de demande avec **catégorie de cas** (ex. *Soutien aux entreprises › Changement d'entité › Nouveau propriétaire*), adresses e-mail dédiées : support marchands, gestion de compte, examen des commandes suspectes, ventes.
- Pour toute demande, joindre : n° de plan, n° marchand, n° de commande, montant, e-mail et téléphone du client, captures d'écran, et préciser s'il s'agit d'une carte virtuelle.

**→ GP** : WhatsApp Business marchands, formulaire avec catégories de cas (déjà fait : `/marchands/aide/demande`), adresse dédiée aux commandes suspectes.

---

## Ce qui est déjà fait dans le site

- Centre « Soutien aux marchands » : catégories, sections, articles avec sommaire, « Suivant », pièce jointe, articles récents, demande avec pièces jointes, bouton Assistance (`src/pages/merchant/`, `src/help/merchant.ts`).
- Connexion marchand par e-mail et code (`/marchands/connexion`).

## À construire (phase système)

1. Base de données : marchands, utilisateurs et rôles, clients, plans, échéances, **charges + événements**, règlements et dépôts, litiges.
2. Moteur de décision (score, limites, 1 à 3 plans proposés).
3. Caisse en 3 étapes + OTP SMS + Mobile Money (M-Pesa, Orange, Airtel) + prélèvement automatique.
4. Portail marchand (écrans de la section 6) + sandbox.
5. API (section 7) + plugin WooCommerce + liens de paiement + QR.
6. Règlements quotidiens + rapports CSV + prélèvement des soldes négatifs.
7. Kit marketing + charte + circuit de validation.

# Modèle économique et cadre : Goblaire Pay et les prêteurs partenaires

Version 1 du 30/11/2026, rédigée à partir de ce que le porteur du projet a décidé. Ce qui n'est pas encore décidé est marqué **à définir** ; ce qui touche au droit est marqué **à valider par un juriste**. Ce document ne donne aucun avis juridique.

---

## 1. Ce qui est décidé

- **Goblaire Pay ne prête pas d'argent et ne fait pas de crédit à la consommation lui-même.**
- Les plans de paiement sont **financés par des prêteurs partenaires** : une **banque** et des **institutions de microfinance**.
- La **décision d'accord** s'appuie sur la **centrale des risques**.
- Goblaire Pay apporte :
  - la technologie (paiement, API, portail marchand, espace client) ;
  - le réseau de marchands (en premier Goblaire Airlines) ;
  - l'expérience client (Mobile Money, WhatsApp).

Ce modèle correspond à celui étudié chez Affirm, dont les prêts sont accordés par des prêteurs partenaires (mention « provided by these lending partners » dans leurs messages promotionnels, voir `etude-doc-developpeur-affirm.md`).

## 2. Qui fait quoi

| Rôle | Goblaire Pay | Prêteur partenaire (banque, IMF) |
|---|---|---|
| Accorde le crédit et porte le prêt dans ses comptes | Non | **Oui** |
| Contrat de crédit avec le client | Présente et fait signer au nom du prêteur | **Partie au contrat** |
| Consultation de la centrale des risques | Transmet la demande, avec le consentement du client (selon l'accès accordé) | **À définir** : en principe l'établissement agréé |
| Règles d'octroi (plafonds, taux, durées) | Propose, applique dans le système | **Valide et décide** |
| Paiement du marchand | **À définir** (Goblaire Pay pour le compte du prêteur, ou le prêteur directement) | **À définir** |
| Collecte des échéances par Mobile Money | **À définir** (Goblaire Pay comme agent de collecte ?) | **À définir** |
| Relances et recouvrement | **À définir** | **À définir** |
| Risque d'impayé | **À définir** dans le contrat de partenariat | **À définir** |
| Rémunération | Commission marchand et/ou part sur les frais : **à définir** | Intérêts, frais : **à définir** |

## 3. Parcours d'une demande (proposition)

1. Le client choisit Goblaire Pay chez un marchand.
2. Il s'identifie : téléphone + code SMS, puis identité au premier achat.
3. Il **donne son consentement** à la consultation de la centrale des risques, avec un texte et une trace (date, version).
4. Le système interroge la centrale des risques (via le prêteur ou directement, **à définir**) et applique la grille d'octroi validée par le prêteur.
5. Le prêteur partenaire est choisi selon des règles à définir : montant, type de plan, capacité de chaque prêteur, rotation.
6. Le client voit le prêteur, le total, le taux et l'échéancier, puis signe le contrat de crédit **du prêteur**.
7. Le marchand est payé ; le client rembourse par Mobile Money ; les flux sont rapprochés chaque jour entre Goblaire Pay, le prêteur et les opérateurs.

## 4. Conséquences sur le système (phase 2)

- Un **module « prêteurs »** :
  - plusieurs partenaires, chacun avec ses règles, plafonds, taux, enveloppe disponible et rapports ;
  - une API ou un échange de fichiers sécurisé avec chacun.
- Chaque transaction enregistre **le prêteur** qui la finance (comme le champ `provider_id` vu chez Affirm).
- Un **module « décision »** :
  - connexion à la centrale des risques, consentement tracé ;
  - grille d'octroi versionnée ;
  - résultat conservé selon les règles de confidentialité ;
  - motif du refus donné au client seulement.
- **Rapports pour les prêteurs** : production, encours, retards, défauts, remboursements.
- **Comptes séparés** : l'argent des prêteurs, des clients et des marchands ne doit pas se mélanger avec celui de Goblaire Pay. Montage à définir avec la banque.
- Sécurité : voir `cahier-securite.md`. Les données de la centrale des risques sont parmi les plus sensibles.

## 5. Conséquences sur le site actuel

Le site disait que le risque d'impayé est pour Goblaire Pay et que Goblaire Pay « accorde » les plans. Les textes ont été corrigés le 30/11/2026 :
- le crédit est accordé par des prêteurs partenaires ;
- le versement au marchand ne dépend pas des paiements du client ;
- la demande peut donner lieu à une consultation de la centrale des risques, avec l'accord du client.

## 6. Ce qui manque encore (à fournir ou à décider)

**Partenaires**
- [ ] Noms de la banque et des institutions de microfinance partenaires, et leur agrément.
- [ ] Contrat de partenariat : qui paie le marchand, qui collecte, qui relance, qui porte le risque d'impayé, partage des revenus.
- [ ] Grille d'octroi : plafonds par client, taux, durées, frais de retard, acompte éventuel.
- [ ] Mode d'échange technique avec chaque prêteur (API, fichiers, fréquence).

**Centrale des risques**
- [ ] Qui a le droit de la consulter (le prêteur seulement ou aussi Goblaire Pay) et par quel canal.
- [ ] Texte de consentement du client et durée de conservation du résultat.
- [ ] Faut-il déclarer les prêts accordés et les retards, et qui le fait ?

**Cadre légal (à valider par un juriste et auprès de la Banque Centrale du Congo)**
- [ ] Statut de Goblaire Pay : simple prestataire technique, intermédiaire, agent du prêteur, établissement de paiement ? Agrément ou déclaration nécessaire ?
- [ ] Règles applicables au crédit (information du client, taux maximum, publicité des offres) et donc mentions obligatoires sur le site.
- [ ] Protection des données personnelles : texte applicable et obligations (déclaration, consentement, hébergement des données).
- [ ] Règles de lutte contre le blanchiment (connaissance du client) et qui les applique.
- [ ] Contrats avec les opérateurs Mobile Money (M-Pesa, Orange Money, Airtel Money) pour la collecte.
- [ ] Conditions d'utilisation, politique de confidentialité et contrat marchand définitifs.

**Produit**
- [ ] Les valeurs de `src/config/brand.ts` (minimums, maximums, durées, taux d'exemple, délai de versement) sont provisoires : à remplacer par celles validées avec les prêteurs.

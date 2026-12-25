# Architecture de données cible KOLLEKT

Version : 1.0 - proposition finale à valider
Date : 18 décembre 2026

Ce document définit une architecture PostgreSQL/Prisma indépendante du diagramme UML initial. Aucun changement n'a été appliqué à `backend/prisma/schema.prisma`, aucune migration n'a été créée et aucune donnée PostgreSQL n'a été modifiée.

## 1. Architecture générale cible

KOLLEKT utilise une base PostgreSQL partagée avec isolation logique par institution.

Cette architecture sépare les concepts suivants :

- **Identité** : `User`.
- **Accès institutionnels** : `InstitutionUser`, `Role`, `Permission`.
- **Profils métier** : `Agent`, `Epargnant`.
- **Authentification** : `AuthenticationCredential`, `Session`, `AuthenticationAttempt`.
- **Tenant** : `Institution`.
- **Activité institutionnelle** : `Agence`, `DemandeInscription`.
- **Domaine financier** : `ProduitEpargne`, `CompteEpargne`, `SoldeCompte`, `Transaction`, `EcritureFinanciere`, `Regularisation`, `Annulation`.
- **Notifications et audit** : `Notification`, `JournalAudit`.

La séparation évite que les secrets ou les capacités métier soient mélangés au profil global.

```text
Institution
  ├── DemandeInscription
  ├── Agence
  │    └── Agent
  ├── InstitutionUser ─── Role ─── Permission
  ├── Epargnant ───────── User
  ├── ProduitEpargne
  ├── CompteEpargne
  │    ├── SoldeCompte
  │    └── EcritureFinanciere
  └── Transaction ─────── EcritureFinanciere

User
  ├── AuthenticationCredential
  ├── Session
  ├── AuthenticationAttempt
  ├── InstitutionUser
  ├── Agent
  ├── Epargnant
  ├── Notification
  └── JournalAudit
```

### 1.1 Isolation multi-tenant

Une donnée métier porte l'identifiant de son institution.

Les contraintes renforcées sont :

- unicités composites tenant-locales ;
- clés étrangères composites tenant-institution ;
- relations tenant cohérentes ;
- transactions Prisma atomiques ;
- dérivation du tenant depuis la session ou le contexte authentifié ;
- aucune donnée métier accessible sans institution vérifiée.

Les clés étrangères composites empêchent notamment :

- un agent d'une institution d'être affecté à une agence d'une autre institution ;
- un compte d'utiliser un épargnant ou un produit d'une autre institution ;
- un membre d'avoir un rôle appartenant à une autre institution ;
- une transaction d'utiliser un compte ou un agent d'une autre institution.

Les contrôles applicatifs restent nécessaires pour les permissions et les règles métier. Ils ne remplacent pas les contraintes de base de données.

Règle générale : une clé étrangère tenant-consistante doit utiliser au moins l'identifiant de l'institution dans les deux relations.
Les relations qui ne sont pas naturellement tenant-sensibles, comme `User -> Session` ou une action purement plateforme, peuvent rester globales, mais toute entité institutionnelle doit faire référence à une entité du même tenant.

### 1.2 Sessions HTTP

La plateforme utilise des sessions HTTP sécurisées et révocables :

- cookies `HttpOnly` ;
- cookie `Secure` en production ;
- `SameSite=Lax` ou `Strict` selon la stratégie de domaines ;
- CSRF pour les opérations mutantes si les cookies peuvent être soumis depuis un navigateur ;
- jeton de session aléatoire stocké sous forme de hash SHA-256 ;
- expiration obligatoire ;
- révocation individuelle ;
- révocation globale lorsqu'un utilisateur doit être déconnecté.

Le secret de session n'est jamais conservé en clair.

## 2. Liste définitive des modèles

| Modèle | Rôle |
|---|---|
| `User` | Identité technique centrale |
| `AuthenticationCredential` | Moyen d'identification et secret associé |
| `AuthenticationAttempt` | Tentatives et limites d'authentification |
| `Session` | Session HTTP révocable |
| `PlatformRole` | Enum, rôle global |
| `Institution` | Tenant institutionnel |
| `DemandeInscription` | Demande d'inscription |
| `InstitutionUser` | Membre institutionnel |
| `Role` | Rôle institutionnel |
| `Permission` | Permission technique stable |
| `RolePermission` | Attribution permission-rôle |
| `Agence` | Agence opérationnelle |
| `Agent` | Profil métier collecteur |
| `Epargnant` | Profil métier client |
| `ProduitEpargne` | Produit d'épargne |
| `CompteEpargne` | Compte épargne |
| `SoldeCompte` | Solde courant et version concurrentielle |
| `Transaction` | Opération métier d'épargne reçue, confirmée, rejetée ou annulée |
| `EcritureFinanciere` | Mouvement financier immuable |
| `Regularisation` | Demande et confirmation d'une correction |
| `Annulation` | Décision d'annulation traçable |
| `Notification` | Message destiné à un utilisateur |
| `JournalAudit` | Trace des décisions métier |

Les modèles `Tournée`, `SyncBatch` et `SyncOperation` sont différés hors périmètre MVP.

## 3. Rôle et champs essentiels

### 3.1 `User`

Identité technique centrale commune aux super administrateurs, support, membres IMF, agents et épargnants.

Champs essentiels :

- `id` ;
- `email` optionnel ;
- `phone` optionnel ;
- `firstName` ;
- `lastName` ;
- `platformRole` optionnel ;
- `status` ;
- `createdAt`, `updatedAt`.

Les mots de passe et PIN ne sont pas stockés dans `User`.

Un épargnant disposant d'un accès numérique possède `Epargnant.userId` vers son `User`.
La relation n'est pas globale un-à-un : un même `User` peut posséder plusieurs profils `Epargnant`, un par institution.
Le profil est donc lié par la paire `(institutionId, userId)`, et les données du profil restent isolées par `institutionId`.

### 3.2 `AuthenticationCredential`

Stocke les moyens d'accès séparément du profil métier.

Champs essentiels :

- `id` ;
- `institutionId` optionnel uniquement pour les credentials de plateforme ;
- `userId` ;
- `type` ;
- `identifier` ;
- `secretHash` optionnel ;
- `status` ;
- `failedAttempts` ;
- `lockedUntil` ;
- `lastUsedAt` ;
- `expiresAt` ;
- `revokedAt` ;
- `createdAt`, `updatedAt`.

Les identifiants sont normalisés avant stockage :

- référence client : espaces supprimés, casse normalisée ;
- téléphone : format international normalisé ;
- email : minuscules et espaces supprimés.

Les secrets utilisent Argon2id.

Un credential de type `SAVER_PIN` contient :

- institution ;
- identifiant égal à la référence client ;
- hash du PIN.

Un credential de type `SAVER_PASSWORD` contient :

- institution ;
- identifiant égal au téléphone normalisé ;
- hash du mot de passe.

Les deux credentials peuvent pointer vers le même `User`.

Règles tenant obligatoires :

- les credentials `SAVER_PIN` et `SAVER_PASSWORD` doivent avoir un `institutionId` ;
- les credentials institutionnels ne peuvent pas référencer un utilisateur ayant un profil épargnant dans une autre institution ;
- une tentative d'authentification doit vérifier que son credential appartient à la même institution ;
- une session doit rester liée à l'institution utilisée pour créer cette session ;
- les credentials de plateforme restent optionnels en tenant.

### 3.3 `AuthenticationAttempt`

Trace les tentatives sans conserver les secrets saisis.

Champs essentiels :

- `institutionId` optionnel ;
- `credentialId` optionnel ;
- `userId` optionnel ;
- `identifierFingerprint` ;
- `method` ;
- `success` ;
- `ipAddress` ;
- `userAgent` ;
- `createdAt`.

Les tentatives sont utilisées pour limiter les abus.

### 3.4 `Session`

Une session HTTP durable et révocable.

Champs essentiels :

- `id` ;
- `userId` ;
- `institutionId` optionnel ;
- `tokenHash` ;
- `expiresAt` ;
- `revokedAt` ;
- `ipAddress` ;
- `userAgent` ;
- `lastUsedAt`.

`tokenHash` est indexé et unique.

### 3.5 `Institution`

Tenant principal.

- `id` ;
- `demandeInscriptionId` unique ;
- `name` ;
- `slug` unique ;
- `email` unique ;
- `phone`, `address`, `city` ;
- `logoUrl` ;
- `primaryColor` ;
- `status`.

Un changement de statut ne permet pas de modifier les couleurs des statuts financiers.

### 3.6 `DemandeInscription`

- `denomination` ;
- `sigle` ;
- `adresse`, `ville` ;
- `emailContact`, `telephoneContact` ;
- `nomResponsable` ;
- `statut` ;
- `dateDecision` ;
- `motifRejet` ;
- `decidedByUserId`.

Une demande approuvée ne crée pas automatiquement une institution activée. L'approbation prépare la décision et l'activation reste une étape suivante.

### 3.7 `InstitutionUser`

Liaison tenant-safe entre un utilisateur, une institution et un rôle.

- contrainte unique `(userId, institutionId)` ;
- `roleId` doit appartenir à la même institution ;
- `status` ;
- date d'activation ou désactivation.

### 3.8 `Role` et permissions

`Role` reste tenant-scoped :

- `institutionId` ;
- `name` ;
- `code` ;
- `description`.

Chaque rôle possède des permissions via `RolePermission`.

`Permission` contient un code global stable :

- `platform:institution.manage`
- `institution:agency.manage`
- `institution:agent.manage`
- `institution:saver.manage`
- `institution:product.manage`
- `institution:account.view`
- `institution:transaction.create`
- `institution:transaction.confirm`
- `institution:transaction.cancel`
- `institution:regularization.request`
- `institution:regularization.approve`
- `institution:report.view`
- `platform:registration.approve`.

### 3.9 `Agence`

- `institutionId` ;
- `name` ;
- `code` ;
- `address`, `city`, `phone` ;
- `status` ou `isActive`.

Contrainte unique `(institutionId, code)`.

### 3.10 `Agent`

Profil métier d'un collecteur.

- `institutionId` ;
- `userId` ;
- `agenceId` ;
- `matricule` ;
- `status`.

Contraintes :

- `(institutionId, matricule)` unique ;
- `(institutionId, userId)` unique ;
- agence appartenant à la même institution.

### 3.11 `Epargnant`

Profil métier d'un épargnant.

- `institutionId` ;
- `userId` optionnel ;
- `clientCode` ;
- `firstName`, `lastName` ;
- `phone` optionnel ;
- `address`, `city` ;
- `status`.

`User` possède plusieurs profils `Epargnant` mais chaque utilisateur ne possède qu'un seul profil par institution :

- `(institutionId, userId)` est unique ;
- `userId` reste optionnel tant que l'épargnant n'a pas d'accès numérique ;
- les credentials sont toujours associés au couple `(institutionId, userId)` ;
- les comptes et notifications restent attachés au profil institutionnel.

Contraintes :

- `(institutionId, clientCode)` unique ;
- `(institutionId, phone)` unique si le téléphone sert d'identifiant numérique ;
- `userId` unique si un épargnant doit posséder une identité numérique.

Le numéro de téléphone reste principalement lié au credential secondaire. Il peut être dupliqué dans `Epargnant` pour les coordonnées métier, mais doit utiliser une source unique après création.

### 3.12 `ProduitEpargne`

- `institutionId` ;
- `name` ;
- `code` ;
- `category` ;
- `frequency` ;
- `minimumAmount`, `maximumAmount` ;
- `description` ;
- `status`.

L'unicité est `(institutionId, code)`.

Pour XOF, les montants sont stockés comme `Decimal(15,0)` ou `BigInt`. Le dépôt proposé utilise `Decimal(15,0)` pour éviter les flottants tout en maintenant une compatibilité PostgreSQL claire.

### 3.13 `CompteEpargne`

- `institutionId` ;
- `epargnantId` ;
- `produitId` ;
- `accountNumber` ;
- `status` ;
- `openedAt`, `closedAt`.

Contraintes :

- `(institutionId, accountNumber)` unique ;
- épargnant, produit et compte d'une même institution ;
- produit actif avant ouverture ;
- épargnant actif pour les opérations normales.

### 3.14 `SoldeCompte`

Sépare le solde courant performant du grand livre immuable.

- `compteEpargneId` ;
- `institutionId` ;
- `balance` ;
- `version` ;
- `updatedAt`.

La ligne est verrouillée lors de chaque écriture financière.

`balance` utilise `Decimal(15,0)`.

`version` permet une protection optimistic ou une vérification additionnelle après verrouillage.

### 3.15 `Transaction`

Représente l'opération métier demandée.

Champs essentiels :

- `institutionId` ;
- `compteEpargneId` ;
- `agentId` optionnel ;
- `createdByInstitutionUserId` optionnel pour les opérations institutionnelles ;
- `localId` optionnel ;
- `reference` ;
- `idempotencyKey` ;
- `type` ;
- `source` ;
- `amount` ;
- `status` ;
- `description` ;
- `operationDate` ;
- `createdAt`, `syncedAt`, `confirmedAt`, `rejectedAt`, `cancelledAt` ;
- `rejectionReason`.

Les contraintes sont :

- `(institutionId, reference)` unique ;
- `(institutionId, idempotencyKey)` unique ;
- `(institutionId, localId)` unique si renseigné ;
- `(institutionId, source, localId)` peut être utilisé selon la règle retenue.

### 3.16 `EcritureFinanciere`

Historique financier append-only.

Champs essentiels :

- `institutionId` ;
- `compteEpargneId` ;
- `transactionId` optionnel ;
- `regularisationId` optionnel ;
- `annulationId` optionnel ;
- `entryType` ;
- `direction` ;
- `amount` ;
- `balanceBefore` ;
- `balanceAfter` ;
- `operationDate` ;
- `createdAt`.

Règles :

- aucune route applicative ne met à jour une écriture existante ;
- aucune écriture ne doit être supprimée ;
- les annulations créent de nouvelles écritures opposées ;
- `balanceBefore` et `balanceAfter` permettent la justification ;
- une écriture possède exactement une origine valide : `transactionId`, `regularisationId` ou `annulationId`.

Les contraintes PostgreSQL associées sont détaillées dans les sections 6 et 9.

### 3.17 `Regularisation`

Modèle distinct pour les corrections financières.

- `institutionId` ;
- `compteEpargneId` ;
- `requestedByMembershipId` ;
- `approvedByMembershipId` optionnel ;
- `transactionId` unique optionnel ;
- `type` ;
- `amount` ;
- `reason` ;
- `status` ;
- `requestedAt`, `approvedAt`, `rejectedAt`.

Une régularisation approuvée crée une transaction `ADJUSTMENT` et des écritures.

### 3.18 `Annulation`

Modèle d'annulation traçable.

- `institutionId` ;
- `transactionId` ;
- `reversalTransactionId` unique ;
- `requestedByMembershipId` ;
- `approvedByMembershipId` optionnel ;
- `reason` ;
- `status` ;
- `requestedAt`, `approvedAt`, `rejectedAt`.

Une annulation ne supprime ni ne réécrit l'opération initiale. Elle crée une transaction inverse confirmée avec des écritures de contre-passation.

### 3.19 `Notification`

- `institutionId` ;
- `userId` optionnel ;
- `epargnantId` optionnel ;
- `type` ;
- `channel` ;
- `status` ;
- `title`, `message` ;
- `sentAt`, `readAt`.

Une notification ne doit être envoyée qu'après confirmation de la transaction concernée.

### 3.20 `JournalAudit`

- `institutionId` nullable pour les actions purement plateforme ;
- `userId` ;
- `action` ;
- `entity` ;
- `entityId` ;
- `before`, `after` ;
- `ipAddress` ;
- `correlationId` ;
- `createdAt`.

Les secrets ne sont jamais journalisés.

## 4. Relations et cardinalités

```text
Institution 1 ─── 0..n DemandeInscription
Institution 1 ─── 0..n InstitutionUser
Institution 1 ─── 0..n Role
Role 1 ─────────── 0..n RolePermission
Permission 1 ───── 0..n RolePermission
User 1 ─────────── 0..n InstitutionUser
User 1 ─────────── 0..n AuthenticationCredential
User 1 ─────────── 0..n Session
User 1 ─────────── 0..n AuthenticationAttempt
Institution 1 ─── 0..n Agence
Agence 1 ──────── 0..n Agent
Institution 1 ─── 0..n Agent
User 1 ─────────── 0..1 Agent
Institution 1 ─── 0..n Epargnant
User 1 ─────────── 0..n Epargnant
Institution 1 ─── 0..n ProduitEpargne
Institution 1 ─── 0..n CompteEpargne
Epargnant 1 ───── 0..n CompteEpargne
ProduitEpargne 1 ─ 0..n CompteEpargne
CompteEpargne 1 ─ 1 SoldeCompte
CompteEpargne 1 ─ 0..n Transaction
CompteEpargne 1 ─ 0..n EcritureFinanciere
Transaction 1 ─── 0..n EcritureFinanciere
Transaction 1 ─── 0..1 Annulation
CompteEpargne 1 ─ 0..n Regularisation
Regularisation 1 ─ 0..1 Transaction
User 1 ────────── 0..n Notification
Institution 1 ─── 0..n Notification
Institution 0..1 ─ 0..n JournalAudit
User 1 ────────── 0..n JournalAudit
```

Les cardinalités financières garantissent qu'un compte possède un seul solde courant.

## 5. Contraintes d'unicité

### Globales

- `User.email` unique si renseigné ;
- `Institution.slug` unique ;
- `Institution.email` unique ;
- `Permission.code` unique ;
- `Session.tokenHash` unique ;
- `DemandeInscription.institutionId` unique ;
- `SoldeCompte.compteEpargneId` unique.

### Tenant-locales

- `(institutionId, code)` : agence ;
- `(institutionId, code)` : produit ;
- `(institutionId, matricule)` : agent ;
- `(institutionId, userId)` : agent ;
- `(institutionId, clientCode)` : épargnant ;
- `(institutionId, phone)` : épargnant ;
- `(institutionId, accountNumber)` : compte ;
- `(institutionId, code)` : rôle ;
- `(institutionId, reference)` : transaction ;
- `(institutionId, idempotencyKey)` : transaction ;
- `(institutionId, localId)` : transaction synchronisée ;
- `(institutionId, type, identifier)` : credential.

La référence client est donc toujours utilisée avec l'institution.

## 6. Clés étrangères composites PostgreSQL

Prisma doit déclarer les relations tenant cohérentes avec des uniques composites.

Exemples de clés composites attendues :

- `Agent(institutionId, agenceId)` vers `Agence(institutionId, id)` ;
- `InstitutionUser(institutionId, roleId)` vers `Role(institutionId, id)` ;
- `CompteEpargne(institutionId, epargnantId)` vers `Epargnant(institutionId, id)` ;
- `CompteEpargne(institutionId, produitId)` vers `ProduitEpargne(institutionId, id)` ;
- `Transaction(institutionId, compteEpargneId)` vers `CompteEpargne(institutionId, id)` ;
- `Transaction(institutionId, agentId)` vers `Agent(institutionId, id)` ;
- `EcritureFinanciere(institutionId, compteEpargneId)` vers `CompteEpargne(institutionId, id)`.
- `EcritureFinanciere(institutionId, transactionId)` vers `Transaction(institutionId, id)`.
- `EcritureFinanciere(institutionId, regularisationId)` vers `Regularisation(institutionId, id)`.
- `EcritureFinanciere(institutionId, annulationId)` vers `Annulation(institutionId, id)`.
- `Transaction(institutionId, createdByMembershipId)` vers `InstitutionUser(institutionId, id)`.
- `Regularisation(institutionId, compteEpargneId)` vers `CompteEpargne(institutionId, id)`.
- `Annulation(institutionId, transactionId)` vers `Transaction(institutionId, id)`.
- `Annulation(institutionId, reversalTransactionId)` vers `Transaction(institutionId, id)`.
- `Notification(institutionId, epargnantId)` vers `Epargnant(institutionId, id)`.
- `AuthenticationAttempt(institutionId, credentialId)` vers `AuthenticationCredential(institutionId, id)`.

Les relations utilisateur restent globales lorsque `User` représente une identité commune. Lorsqu'elles traversent une institution, elles doivent passer par `InstitutionUser`, `Epargnant(institutionId, userId)` ou `AuthenticationCredential(institutionId, userId)`.

Dans Prisma, les relations composées doivent utiliser des uniques composites sur les entités cibles.

Les contraintes doivent aussi exister dans PostgreSQL. Elles ne peuvent pas être remplacées par une validation frontend.

## 7. Enums

### Conservés

```text
PlatformRole
InstitutionStatus
UserStatus
AgentStatus
SaverStatus
ProductCategory
CollectionFrequency
ProductStatus
AccountStatus
NotificationType
NotificationChannel
NotificationStatus
RegistrationStatus
```

### Nouveaux

```text
CredentialType:
  PLATFORM_PASSWORD
  MEMBER_PASSWORD
  AGENT_PASSWORD
  SAVER_PIN
  SAVER_PASSWORD

CredentialStatus:
  ACTIVE
  LOCKED
  EXPIRED
  REVOKED

AuthenticationMethod:
  PASSWORD
  PIN
  SESSION

MembershipStatus:
  INVITED
  ACTIVE
  INACTIVE
  SUSPENDED

TransactionType:
  DEPOSIT
  WITHDRAWAL
  ADJUSTMENT

TransactionSource:
  WEB
  OFFLINE_AGENT
  ADMIN_REGULARIZATION

TransactionStatus:
  RECEIVED
  CONFIRMED
  REJECTED
  CANCELLED

LedgerEntryType:
  DEPOSIT
  WITHDRAWAL
  OPENING
  ADJUSTMENT_CREDIT
  ADJUSTMENT_DEBIT
  CANCELLATION_REVERSAL

LedgerDirection:
  CREDIT
  DEBIT

RegularizationType:
  CREDIT
  DEBIT

RegularizationStatus:
  PENDING
  APPROVED
  REJECTED
  CANCELLED

CancellationStatus:
  PENDING
  APPROVED
  REJECTED
  CANCELLED
```

Ne pas exposer les enums de synchronisation locale comme statuts confirmés côté serveur.

## 8. Gestion des utilisateurs et authentification

### 8.1 Flux épargnant principal

1. L'épargnant saisit une institution ou utilise un sous-domaine institutionnel.
2. Il saisit sa référence client.
3. Il saisit son PIN.
4. Le serveur vérifie `(institutionId, SAVER_PIN, reference)`.
5. Il vérifie le `secretHash` Argon2id.
6. En cas d'échec, il incrémente `failedAttempts`.
7. Lors du dépassement du seuil, il fixe `lockedUntil`.
8. En cas de succès, il remet les compteurs à zéro.
9. Il crée une `Session` révocable.

La référence client ne doit jamais être recherchée sans tenant.

### 8.2 Flux épargnant secondaire

1. L'épargnant saisit l'institution.
2. Il saisit son téléphone normalisé.
3. Il saisit son mot de passe.
4. Le serveur vérifie `(institutionId, SAVER_PASSWORD, phone)`.
5. Argon2id vérifie `secretHash`.
6. Les tentatives et verrouillages sont appliqués.
7. Une session unique est créée ou une session existante peut être renouvelée.

Les deux méthodes doivent conduire à la même identité `User` et au même profil `Epargnant`.

### 8.3 Sessions

Chaque connexion crée une session explicite.

Une déconnexion ou une révocation administrative invalide `Session.revokedAt`.

Les sessions peuvent être limitées par utilisateur ou affichées dans une interface de gestion des appareils.

### 8.4 Réinitialisations

Les réinitialisations utilisent :

- un jeton aléatoire ;
- un hash du jeton ;
- une date d'expiration ;
- une seule utilisation ;
- un audit.

Le token en clair n'est jamais conservé.

## 9. Gestion financière

### 9.1 Séparation des concepts

Une opération financière est représentée par une `Transaction`.

Le grand livre est représenté par `EcritureFinanciere`.

Le solde courant est représenté par `SoldeCompte`.

Une correction est représentée par `Regularisation`.

Une annulation est représentée par `Annulation` et crée une transaction inverse.

### 9.2 Règles monétaires XOF

Le franc CFA XOF ne possède pas de sous-unités.

Les montants doivent être stockés en unités entières :

- `Decimal(15,0)` ;
- ou `BigInt` avec conversion contrôlée côté API.

Le modèle retenu pour cette proposition est `Decimal(15,0)`.

Le frontend ne doit jamais utiliser des nombres flottants pour calculer un solde.

Les montants API doivent être acceptés comme chaînes de caractères décimales ou entiers sécurisés.

### 9.3 Dépôt

1. Validation de l'institution, du compte, du statut et du montant.
2. Vérification de la clé d'idempotence.
3. Début d'une transaction Prisma.
4. Verrouillage de `SoldeCompte`.
5. Calcul du nouveau solde.
6. Création ou vérification de la `Transaction`.
7. Création d'une écriture `DEPOSIT` en crédit.
8. Mise à jour atomique du solde et de sa version.
9. Confirmation de la transaction.

### 9.4 Retrait

1. Validation du compte et du montant.
2. Début d'une transaction Prisma.
3. Verrouillage du solde courant.
4. Vérification que le montant ne dépasse pas le solde.
5. Création de la transaction.
6. Création d'une écriture `WITHDRAWAL` en débit.
7. Mise à jour du solde.
8. Confirmation.

Un solde insuffisant entraîne un rejet traçable sans écriture financière.

### 9.5 Concurrence

Les écritures doivent utiliser :

- verrouillage pessimiste PostgreSQL sur `SoldeCompte` ;
- transaction SQL `SERIALIZABLE` ou verrouillage explicite ;
- contrôle de version ;
- clé d'idempotence.

La solution minimale utilise `FOR UPDATE` sur la ligne de solde.

Prisma ne doit pas effectuer une lecture puis une mise à jour non atomique du solde.

### 9.6 Immutabilité du grand livre

Les lignes `EcritureFinanciere` ne sont jamais mises à jour ou supprimées.

Une correction ou une annulation ajoute de nouvelles écritures.

Les colonnes `balanceBefore` et `balanceAfter` rendent chaque variation vérifiable.

Protections PostgreSQL obligatoires :

- retirer les privilèges `UPDATE` et `DELETE` sur `ecritures_financieres` du rôle applicatif ;
- accorder seulement `INSERT` et `SELECT` sur cette table ;
- installer un trigger `BEFORE UPDATE OR DELETE` qui lève une exception ;
- ne pas permettre aux routines applicatives de modifier ou supprimer les écritures ;
- conserver les contraintes d'intégrité même si l'application est contournée ;
- utiliser une contrainte `CHECK` sur la colonne `amount` : montant strictement positif ;
- utiliser des contraintes tenant-consistantes sur les clés étrangères.

Un trigger PostgreSQL conceptuel :

```sql
CREATE OR REPLACE FUNCTION prevent_ledger_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  RAISE EXCEPTION 'Les écritures financières sont immuables';
END;
$$;

CREATE TRIGGER prevent_ledger_update
BEFORE UPDATE OR DELETE ON ecritures_financieres
FOR EACH ROW EXECUTE FUNCTION prevent_ledger_mutation();
```

La migration doit aussi exécuter :

```sql
REVOKE UPDATE, DELETE ON ecritures_financieres FROM kollekt_app;
GRANT INSERT, SELECT ON ecritures_financieres TO kollekt_app;
```

Le nom du rôle PostgreSQL applicatif doit être confirmé. Le trigger reste une défense supplémentaire si les privilèges sont mal configurés.

Une `EcritureFinanciere` possède exactement une origine.
Prisma ne peut exprimer directement cette contrainte d'exclusivité inclusive.
Une migration SQL doit ajouter :

```sql
ALTER TABLE ecritures_financieres
ADD CONSTRAINT ecritures_exactement_une_origine
CHECK (
  ((transaction_id IS NOT NULL)::int +
   (regularisation_id IS NOT NULL)::int +
   (annulation_id IS NOT NULL)::int) = 1
);
```

Des clés étrangères composites tenant-consistantes sont ajoutées pour chaque origine :

```sql
ALTER TABLE ecritures_financieres
ADD CONSTRAINT ecritures_transaction_tenant_fk
FOREIGN KEY (institution_id, transaction_id)
REFERENCES transactions(institution_id, id);

ALTER TABLE ecritures_financieres
ADD CONSTRAINT ecritures_regularisation_tenant_fk
FOREIGN KEY (institution_id, regularisation_id)
REFERENCES regularisations(institution_id, id);

ALTER TABLE ecritures_financieres
ADD CONSTRAINT ecritures_annulation_tenant_fk
FOREIGN KEY (institution_id, annulation_id)
REFERENCES annulations(institution_id, id);
```

Les colonnes étrangères optionnelles doivent contenir `institution_id` dans chacune des contraintes. Une origine provenant d'une autre institution est donc rejetée par PostgreSQL.

### 9.7 Régularisations

Une régularisation doit être approuvée selon les permissions institutionnelles.

Elle devient une transaction `ADJUSTMENT` confirmée.

Elle ajoute une écriture `ADJUSTMENT_CREDIT` ou `ADJUSTMENT_DEBIT`.

Une régularisation approuvée ne doit jamais remplacer une écriture existante.

### 9.8 Annulations

Une annulation ne supprime pas la transaction initiale.

Elle exige :

- motif obligatoire ;
- autorisation ;
- transaction inverse ;
- nouvelles écritures opposées ;
- journal d'audit ;
- clé d'idempotence distincte.

## 10. Synchronisation hors connexion

### 10.1 Statuts locaux

Les statuts locaux restent uniquement dans IndexedDB :

- `LOCAL_DRAFT`
- `READY_TO_SYNC`
- `SYNC_IN_PROGRESS`
- `SYNC_CONFIRMED`
- `SYNC_REJECTED`
- `SYNC_FAILED`

Ces statuts ne doivent pas être présentés comme des confirmations serveur.

Cycle de vie côté serveur :

1. `RECEIVED` : l'opération est reçue, son UUID local et sa clé d'idempotence sont enregistrés.
2. Validation atomique : tenant, compte, agent, montant, état du compte et unicité.
3. `CONFIRMED` : la transaction est enregistrée et son écriture financière est créée dans la même transaction SQL.
4. `REJECTED` : la validation échoue et aucune écriture n'est créée.
5. `CANCELLED` : une opération déjà confirmée fait l'objet d'une annulation par contre-passation.

`PENDING_SYNC` n'existe pas dans PostgreSQL. Il appartient uniquement à IndexedDB.

### 10.2 Données locales

Chaque opération locale contient :

- UUID local ;
- institution ;
- compte ;
- agent ;
- montant ;
- type ;
- date locale ;
- clé d'idempotence ;
- statut local ;
- nombre de tentatives ;
- dernière erreur ;
- date de dernière tentative.

### 10.3 Réception serveur

Le serveur reçoit :

- `localId` ;
- `idempotencyKey` ;
- montant ;
- type ;
- compte ;
- agent ;
- date d'opération.

Il applique :

- validation du tenant ;
- validation des relations ;
- validation du montant ;
- recherche par clé d'idempotence ;
- retour identique à la soumission précédente ;
- stockage initial comme `RECEIVED` puis `CONFIRMED` ou `REJECTED` dans la même opération atomique ;
- retour au client avec la valeur serveur définitive.

### 10.4 Validation et rejet

Un rejet contient une raison traçable :

- compte introuvable ;
- compte bloqué ;
- produit inactif ;
- retrait supérieur au solde ;
- doublon ;
- relation cross-tenant ;
- montant invalide ;
- agent non autorisé.

Le rejet ne crée aucune écriture financière.

### 10.5 Double comptabilisation

La combinaison `(institutionId, idempotencyKey)` empêche une seconde validation.

Le serveur vérifie aussi `localId` par institution.

Toute reprise renvoie le résultat enregistré de la transaction.

Les modèles `SyncBatch` et `SyncOperation` ne sont pas nécessaires pour le MVP.

## 11. Schéma relationnel lisible

```text
INSTITUTION
  | 1
  +-- 0..* DEMANDE_INSCRIPTION
  +-- 0..* AGENCE
  |       +-- 0..* AGENT
  +-- 0..* INSTITUTION_USER
  |       +-- ROLE
  |       +-- ROLE_PERMISSION
  +-- 0..* EPARGNANT
  |       +-- USER
  +-- 0..* PRODUIT_EPARGNE
  +-- 0..* COMPTE_EPARGNE
          +-- 1 SOLDE_COMPTE
          +-- 0..* TRANSACTION
          |       +-- 0..* ECRITURE_FINANCIERE
          |       +-- 0..1 ANNULATION
          +-- 0..* REGULARISATION
          +-- 0..* ECRITURE_FINANCIERE

USER
  +-- 0..* AUTHENTICATION_CREDENTIAL
  +-- 0..* AUTHENTICATION_ATTEMPT
  +-- 0..* SESSION
  +-- 0..* INSTITUTION_USER
  +-- 0..1 AGENT
  +-- 0..1 EPARGNANT
  +-- 0..* NOTIFICATION
  +-- 0..* JOURNAL_AUDIT

ROLE
  +-- 0..* ROLE_PERMISSION

PERMISSION
  +-- 0..* ROLE_PERMISSION
```

## 12. Index et intégrité

Index minimum recommandé :

- `Institution(status)`
- `DemandeInscription(status, createdAt)`
- `InstitutionUser(institutionId, roleId)`
- `Agent(institutionId, agenceId, status)`
- `Epargnant(institutionId, status)`
- `Epargnant(institutionId, phone)`
- `ProduitEpargne(institutionId, status)`
- `CompteEpargne(institutionId, epargnantId, status)`
- `CompteEpargne(institutionId, produitId)`
- `Transaction(institutionId, compteEpargneId, operationDate)`
- `Transaction(institutionId, status, operationDate)`
- `EcritureFinanciere(institutionId, compteEpargneId, createdAt)`
- `AuthenticationCredential(institutionId, type, identifier)`
- `AuthenticationCredential(userId, status)`
- `AuthenticationAttempt(institutionId, createdAt)`
- `Session(userId, revokedAt, expiresAt)`
- `Notification(institutionId, userId, status)`
- `JournalAudit(institutionId, createdAt)`.

Les index ne remplacent pas les contraintes d'unicité.

## 13. Ordre de migration recommandé

1. Sauvegarder PostgreSQL.
2. Valider les données actuelles.
3. Ajouter les nouveaux enums compatibles.
4. Ajouter les contraintes tenant aux utilisateurs institutionnels.
5. Ajouter les permissions et rôles.
6. Ajouter les credentials, sessions et tentatives.
7. Étendre `User` et `Epargnant`.
8. Ajouter les contraintes composites agences/agents.
9. Ajouter les produits et comptes avec contraintes tenant.
10. Séparer les soldes courants.
11. Ajouter les transactions serveur et locales.
12. Ajouter les écritures financières immuables.
13. Ajouter les régularisations et annulations.
14. Ajouter les index.
15. Générer Prisma.
16. Exécuter les tests d'intégrité.
17. Migrer les données existantes par lots avec sauvegarde.
18. Activer les contraintes finales.
19. Désactiver les anciens chemins applicatifs.

Aucune étape ne doit être appliquée sans validation explicite.

## 14. Risques résiduels

- L'utilisation d'adresses électroniques globalement uniques peut compliquer des emails similaires entre institutions.
- La référence client dépend de règles de génération non encore validées.
- Argon2id nécessite une configuration de coût adaptée aux capacités serveur.
- Les sessions nécessitent HTTPS et une configuration CORS/CSRF adéquate.
- Les soldes historiques peuvent être volumineux.
- Les écritures append-only nécessitent une stratégie de partitionnement future.
- Les clés d'idempotence peuvent rester inutilisées si le frontend ne les conserve pas pendant la synchronisation.
- Les relations composites augmentent la complexité des requêtes Prisma.
- PostgreSQL doit recevoir des contraintes explicites si les clés composites ne sont pas entièrement générées par Prisma.

## 15. Proposition Prisma complète

Cette proposition est complète pour le périmètre métier retenu. Elle exclut volontairement les tournées et les lots PWA complexes du MVP.

```prisma
generator client {
  provider = "prisma-client"
  output   = "../src/generated/prisma"
}

datasource db {
  provider = "postgresql"
}

enum PlatformRole {
  SUPER_ADMIN
  SUPPORT
}

enum InstitutionStatus {
  PENDING
  ACTIVE
  SUSPENDED
  REJECTED
}

enum RegistrationStatus {
  PENDING
  APPROVED
  REJECTED
}

enum UserStatus {
  ACTIVE
  INACTIVE
  SUSPENDED
  LOCKED
}

enum MembershipStatus {
  INVITED
  ACTIVE
  INACTIVE
  SUSPENDED
}

enum CredentialType {
  PLATFORM_PASSWORD
  MEMBER_PASSWORD
  AGENT_PASSWORD
  SAVER_PIN
  SAVER_PASSWORD
}

enum CredentialStatus {
  ACTIVE
  LOCKED
  EXPIRED
  REVOKED
}

enum AuthenticationMethod {
  PASSWORD
  PIN
  SESSION
}

enum AgentStatus {
  ACTIVE
  INACTIVE
  SUSPENDED
}

enum SaverStatus {
  ACTIVE
  INACTIVE
  BLOCKED
}

enum AgencyStatus {
  ACTIVE
  INACTIVE
}

enum ProductCategory {
  DAILY
  WEEKLY
  MONTHLY
  FREE
}

enum CollectionFrequency {
  DAILY
  WEEKLY
  MONTHLY
  FLEXIBLE
}

enum ProductStatus {
  ACTIVE
  INACTIVE
  ARCHIVED
}

enum AccountStatus {
  ACTIVE
  INACTIVE
  CLOSED
  BLOCKED
}

enum TransactionType {
  DEPOSIT
  WITHDRAWAL
  ADJUSTMENT
}

enum TransactionSource {
  WEB
  OFFLINE_AGENT
  ADMIN_REGULARIZATION
}

enum TransactionStatus {
  RECEIVED
  CONFIRMED
  REJECTED
  CANCELLED
}

enum LedgerEntryType {
  DEPOSIT
  WITHDRAWAL
  OPENING
  ADJUSTMENT_CREDIT
  ADJUSTMENT_DEBIT
  CANCELLATION_REVERSAL
}

enum LedgerDirection {
  CREDIT
  DEBIT
}

enum RegularizationType {
  CREDIT
  DEBIT
}

enum RegularizationStatus {
  PENDING
  APPROVED
  REJECTED
  CANCELLED
}

enum CancellationStatus {
  PENDING
  APPROVED
  REJECTED
  CANCELLED
}

enum NotificationType {
  TRANSACTION
  ACCOUNT
  SYSTEM
  GENERAL
}

enum NotificationChannel {
  IN_APP
  SMS
  EMAIL
}

enum NotificationStatus {
  PENDING
  SENT
  FAILED
  READ
}

model User {
  id           String       @id @default(uuid()) @db.Uuid
  email        String?      @unique @db.VarChar(320)
  phone        String?      @db.VarChar(32)
  firstName    String
  lastName     String
  platformRole PlatformRole?
  status       UserStatus   @default(ACTIVE)

  credentials  AuthenticationCredential[]
  attempts     AuthenticationAttempt[]
  sessions     Session[]
  memberships  InstitutionUser[]
  agentProfiles Agent[] @relation("AgentUser")
  saverProfiles Epargnant[] @relation("EpargnantUser")
  decidedRegistrations DemandeInscription[]
  notifications Notification[]
  auditLogs    JournalAudit[]

  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt

  @@index([status])
  @@map("users")
}

model AuthenticationCredential {
  id           String           @id @default(uuid()) @db.Uuid
  institutionId String?         @db.Uuid
  userId       String           @db.Uuid
  type         CredentialType
  identifier   String
  secretHash   String?
  status       CredentialStatus @default(ACTIVE)
  failedAttempts Int            @default(0)
  lockedUntil  DateTime?
  lastUsedAt   DateTime?
  expiresAt    DateTime?
  revokedAt    DateTime?

  institution Institution? @relation(fields: [institutionId], references: [id])
  user        User         @relation(fields: [userId], references: [id], onDelete: Cascade)
  attempts    AuthenticationAttempt[]

  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt

  @@unique([institutionId, type, identifier])
  @@unique([institutionId, id])
  @@index([userId, status])
  @@index([institutionId, type, status])
  @@map("authentication_credentials")
}

model AuthenticationAttempt {
  id                   String               @id @default(uuid()) @db.Uuid
  institutionId        String?              @db.Uuid
  credentialId         String?              @db.Uuid
  userId               String?              @db.Uuid
  identifierFingerprint String
  method               AuthenticationMethod
  success              Boolean
  ipAddress            String?
  userAgent            String?

  institution Institution?            @relation(fields: [institutionId], references: [id])
  credential  AuthenticationCredential? @relation(fields: [institutionId, credentialId], references: [institutionId, id])
  user        User?                   @relation(fields: [userId], references: [id])

  createdAt DateTime @default(now())

  @@index([institutionId, createdAt])
  @@index([credentialId, createdAt])
  @@index([identifierFingerprint, createdAt])
  @@map("authentication_attempts")
}

model Session {
  id            String    @id @default(uuid()) @db.Uuid
  userId        String    @db.Uuid
  institutionId String?   @db.Uuid
  tokenHash     String
  expiresAt     DateTime
  revokedAt     DateTime?
  ipAddress     String?
  userAgent     String?
  lastUsedAt    DateTime?

  user        User         @relation(fields: [userId], references: [id], onDelete: Cascade)
  institution Institution? @relation(fields: [institutionId], references: [id])

  createdAt DateTime @default(now())

  @@unique([tokenHash])
  @@index([userId, revokedAt, expiresAt])
  @@index([institutionId, revokedAt])
  @@map("sessions")
}

model Permission {
  id          String @id @default(uuid()) @db.Uuid
  code        String @unique
  name        String
  description String?

  rolePermissions RolePermission[]

  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt

  @@map("permissions")
}

model Role {
  id            String @id @default(uuid()) @db.Uuid
  institutionId String @db.Uuid
  name          String
  code          String
  description   String?

  institution Institution @relation(fields: [institutionId], references: [id])
  memberships InstitutionUser[]
  rolePermissions RolePermission[]

  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt

  @@unique([institutionId, id])
  @@unique([institutionId, code])
  @@index([institutionId])
  @@map("roles")
}

model RolePermission {
  roleId       String @db.Uuid
  permissionId String @db.Uuid

  role       Role       @relation(fields: [roleId], references: [id], onDelete: Cascade)
  permission Permission @relation(fields: [permissionId], references: [id], onDelete: Cascade)

  createdAt DateTime @default(now())

  @@id([roleId, permissionId])
  @@map("role_permissions")
}

model InstitutionUser {
  id            String           @id @default(uuid()) @db.Uuid
  userId        String           @db.Uuid
  institutionId String           @db.Uuid
  roleId        String           @db.Uuid
  status        MembershipStatus @default(ACTIVE)

  user        User        @relation(fields: [userId], references: [id], onDelete: Cascade)
  institution Institution @relation(fields: [institutionId], references: [id])
  role        Role        @relation(fields: [institutionId, roleId], references: [institutionId, id])
  createdTransactions Transaction[]
  requestedRegularizations Regularisation[] @relation("RegularisationRequestedBy")
  approvedRegularizations Regularisation[] @relation("RegularisationApprovedBy")
  requestedCancellations Annulation[] @relation("AnnulationRequestedBy")
  approvedCancellations Annulation[] @relation("AnnulationApprovedBy")

  activatedAt   DateTime?
  deactivatedAt DateTime?
  createdAt     DateTime @default(now())
  updatedAt     DateTime @updatedAt

  @@unique([userId, institutionId])
  @@unique([institutionId, id])
  @@index([institutionId, roleId])
  @@map("institution_users")
}

model DemandeInscription {
  id                 String             @id @default(uuid()) @db.Uuid
  denomination       String
  sigle              String?
  adresse            String
  ville              String
  emailContact       String
  telephoneContact   String
  nomResponsable     String
  statut             RegistrationStatus @default(PENDING)
  dateDecision       DateTime?
  motifRejet         String?
  decidedByUserId    String?            @db.Uuid

  institution Institution?
  decidedBy  User? @relation(fields: [decidedByUserId], references: [id])

  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt

  @@index([statut, createdAt])
  @@map("demandes_inscription")
}

model Institution {
  id                   String            @id @default(uuid()) @db.Uuid
  demandeInscriptionId String?           @unique @db.Uuid
  name                 String
  slug                 String            @unique
  email                String            @unique
  phone                String?
  address              String?
  city                 String?
  logoUrl              String?
  primaryColor         String?           @default("#1C4A3E")
  status               InstitutionStatus @default(PENDING)

  demandeInscription DemandeInscription? @relation(fields: [demandeInscriptionId], references: [id])
  agencies           Agence[]
  roles              Role[]
  memberships        InstitutionUser[]
  credentials        AuthenticationCredential[]
  attempts           AuthenticationAttempt[]
  sessions           Session[]
  agents             Agent[]
  savers             Epargnant[]
  products           ProduitEpargne[]
  accounts           CompteEpargne[]
  transactions       Transaction[]
  regularizations    Regularisation[]
  cancellations      Annulation[]
  ledgerEntries      EcritureFinanciere[]
  notifications      Notification[]
  auditLogs          JournalAudit[]

  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt

  @@index([status])
  @@map("institutions")
}

model Agence {
  id            String       @id @default(uuid()) @db.Uuid
  institutionId String       @db.Uuid
  name          String
  code          String
  address       String?
  city          String?
  phone         String?
  status        AgencyStatus @default(ACTIVE)

  institution Institution @relation(fields: [institutionId], references: [id])
  agents      Agent[]

  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt

  @@unique([institutionId, id])
  @@unique([institutionId, code])
  @@index([institutionId, status])
  @@map("agences")
}

model Agent {
  id            String      @id @default(uuid()) @db.Uuid
  institutionId String      @db.Uuid
  userId        String      @db.Uuid
  agenceId      String      @db.Uuid
  matricule     String
  status        AgentStatus @default(ACTIVE)

  institution Institution @relation(fields: [institutionId], references: [id])
  user        User        @relation("AgentUser", fields: [userId], references: [id])
  agence      Agence      @relation(fields: [institutionId, agenceId], references: [institutionId, id])
  transactions Transaction[]

  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt

  @@unique([institutionId, id])
  @@unique([institutionId, matricule])
  @@unique([institutionId, userId])
  @@index([institutionId, agenceId, status])
  @@map("agents")
}

model Epargnant {
  id            String      @id @default(uuid()) @db.Uuid
  institutionId String      @db.Uuid
  userId        String?     @db.Uuid
  clientCode    String
  firstName     String
  lastName      String
  phone         String?
  address       String?
  city          String?
  status        SaverStatus @default(ACTIVE)

  institution Institution @relation(fields: [institutionId], references: [id])
  user        User?       @relation("EpargnantUser", fields: [userId], references: [id])
  accounts    CompteEpargne[]
  notifications Notification[]

  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt

  @@unique([institutionId, id])
  @@unique([institutionId, clientCode])
  @@unique([institutionId, phone])
  @@unique([institutionId, userId])
  @@index([institutionId, status])
  @@map("epargnants")
}

model ProduitEpargne {
  id            String              @id @default(uuid()) @db.Uuid
  institutionId String              @db.Uuid
  name          String
  code          String
  category      ProductCategory
  frequency     CollectionFrequency
  minimumAmount Decimal?            @db.Decimal(15, 0)
  maximumAmount Decimal?            @db.Decimal(15, 0)
  description   String?
  status        ProductStatus       @default(ACTIVE)

  institution Institution @relation(fields: [institutionId], references: [id])
  accounts    CompteEpargne[]

  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt

  @@unique([institutionId, id])
  @@unique([institutionId, code])
  @@index([institutionId, status])
  @@map("produits_epargne")
}

model CompteEpargne {
  id            String        @id @default(uuid()) @db.Uuid
  institutionId String        @db.Uuid
  epargnantId   String        @db.Uuid
  produitId     String        @db.Uuid
  accountNumber String
  status        AccountStatus @default(ACTIVE)
  openedAt      DateTime      @default(now())
  closedAt      DateTime?

  institution Institution   @relation(fields: [institutionId], references: [id])
  epargnant   Epargnant     @relation(fields: [institutionId, epargnantId], references: [institutionId, id])
  produit     ProduitEpargne @relation(fields: [institutionId, produitId], references: [institutionId, id])
  balance     SoldeCompte?
  transactions Transaction[]
  ledgerEntries EcritureFinanciere[]
  regularizations Regularisation[]

  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt

  @@unique([institutionId, id])
  @@unique([institutionId, accountNumber])
  @@index([institutionId, epargnantId, status])
  @@index([institutionId, produitId])
  @@map("comptes_epargne")
}

model SoldeCompte {
  compteEpargneId String  @id @db.Uuid
  institutionId   String  @db.Uuid
  balance         Decimal @default(0) @db.Decimal(15, 0)
  version         BigInt  @default(0)

  compte CompteEpargne @relation(fields: [institutionId, compteEpargneId], references: [institutionId, id])

  updatedAt DateTime @updatedAt

  @@unique([institutionId, compteEpargneId])
  @@index([institutionId])
  @@map("soldes_comptes")
}

model Transaction {
  id              String            @id @default(uuid()) @db.Uuid
  institutionId   String            @db.Uuid
  compteEpargneId String            @db.Uuid
  agentId         String?           @db.Uuid
  createdByInstitutionUserId String? @db.Uuid
  localId         String?           @db.Uuid
  reference       String
  idempotencyKey  String
  type            TransactionType
  source          TransactionSource @default(WEB)
  amount          Decimal           @db.Decimal(15, 0)
  status          TransactionStatus @default(RECEIVED)
  description     String?
  rejectionReason String?
  operationDate   DateTime          @default(now())
  syncedAt        DateTime?
  confirmedAt     DateTime?
  rejectedAt      DateTime?
  cancelledAt     DateTime?

  institution Institution   @relation(fields: [institutionId], references: [id])
  compteEpargne CompteEpargne @relation(fields: [institutionId, compteEpargneId], references: [institutionId, id])
  agent       Agent?       @relation(fields: [institutionId, agentId], references: [institutionId, id])
  createdByMembership InstitutionUser? @relation(fields: [institutionId, createdByInstitutionUserId], references: [institutionId, id])
  ledgerEntries EcritureFinanciere[]
  regularization Regularisation?
  cancellation Annulation? @relation("AnnulationOriginal")
  reversalForCancellation Annulation? @relation("AnnulationReversal")

  createdAt DateTime @default(now())

  @@unique([institutionId, reference])
  @@unique([institutionId, idempotencyKey])
  @@unique([institutionId, localId])
  @@unique([institutionId, id])
  @@index([institutionId, compteEpargneId, operationDate])
  @@index([institutionId, status, operationDate])
  @@map("transactions")
}

model EcritureFinanciere {
  id              String          @id @default(uuid()) @db.Uuid
  institutionId   String          @db.Uuid
  compteEpargneId String          @db.Uuid
  transactionId   String?         @db.Uuid
  regularisationId String?        @db.Uuid
  annulationId    String?         @db.Uuid
  entryType       LedgerEntryType
  direction       LedgerDirection
  amount          Decimal         @db.Decimal(15, 0)
  balanceBefore   Decimal         @db.Decimal(15, 0)
  balanceAfter    Decimal         @db.Decimal(15, 0)
  operationDate   DateTime

  institution Institution   @relation(fields: [institutionId], references: [id])
  compteEpargne CompteEpargne @relation(fields: [institutionId, compteEpargneId], references: [institutionId, id])
  transaction Transaction? @relation(fields: [institutionId, transactionId], references: [institutionId, id])
  regularisation Regularisation? @relation(fields: [institutionId, regularisationId], references: [institutionId, id])
  annulation Annulation? @relation(fields: [institutionId, annulationId], references: [institutionId, id])

  createdAt DateTime @default(now())

  @@index([institutionId, compteEpargneId, createdAt])
  @@index([transactionId])
  @@index([regularisationId])
  @@index([annulationId])
  @@map("ecritures_financieres")
}

model Regularisation {
  id                 String               @id @default(uuid()) @db.Uuid
  institutionId      String               @db.Uuid
  compteEpargneId    String               @db.Uuid
  requestedByMembershipId String               @db.Uuid
  approvedByMembershipId  String?              @db.Uuid
  transactionId      String?              @unique @db.Uuid
  type               RegularizationType
  amount             Decimal              @db.Decimal(15, 0)
  reason             String
  status             RegularizationStatus @default(PENDING)
  requestedAt        DateTime             @default(now())
  approvedAt         DateTime?
  rejectedAt         DateTime?

  institution Institution @relation(fields: [institutionId], references: [id])
  compteEpargne CompteEpargne @relation(fields: [institutionId, compteEpargneId], references: [institutionId, id])
  requestedBy InstitutionUser @relation("RegularisationRequestedBy", fields: [institutionId, requestedByMembershipId], references: [institutionId, id])
  approvedBy  InstitutionUser? @relation("RegularisationApprovedBy", fields: [institutionId, approvedByMembershipId], references: [institutionId, id])
  transaction Transaction? @relation(fields: [institutionId, transactionId], references: [institutionId, id])
  ledgerEntries EcritureFinanciere[]

  @@unique([institutionId, transactionId])
  @@unique([institutionId, id])
  @@index([institutionId, status, requestedAt])
  @@map("regularisations")
}

model Annulation {
  id                   String           @id @default(uuid()) @db.Uuid
  institutionId        String           @db.Uuid
  transactionId        String           @unique @db.Uuid
  reversalTransactionId String          @unique @db.Uuid
  requestedByMembershipId String           @db.Uuid
  approvedByMembershipId  String?          @db.Uuid
  reason               String
  status               CancellationStatus @default(PENDING)
  requestedAt          DateTime         @default(now())
  approvedAt           DateTime?
  rejectedAt           DateTime?

  institution Institution @relation(fields: [institutionId], references: [id])
  transaction Transaction @relation("AnnulationOriginal", fields: [institutionId, transactionId], references: [institutionId, id])
  reversalTransaction Transaction @relation("AnnulationReversal", fields: [institutionId, reversalTransactionId], references: [institutionId, id])
  requestedBy InstitutionUser @relation("AnnulationRequestedBy", fields: [institutionId, requestedByMembershipId], references: [institutionId, id])
  approvedBy InstitutionUser? @relation("AnnulationApprovedBy", fields: [institutionId, approvedByMembershipId], references: [institutionId, id])
  ledgerEntries EcritureFinanciere[]

  @@unique([institutionId, transactionId])
  @@unique([institutionId, reversalTransactionId])
  @@unique([institutionId, id])
  @@index([institutionId, status, requestedAt])
  @@map("annulations")
}

model Notification {
  id            String              @id @default(uuid()) @db.Uuid
  institutionId String @db.Uuid
  userId        String?             @db.Uuid
  epargnantId   String?             @db.Uuid
  type          NotificationType
  channel       NotificationChannel @default(IN_APP)
  status        NotificationStatus  @default(PENDING)
  title         String
  message       String
  sentAt        DateTime?
  readAt        DateTime?

  institution Institution @relation(fields: [institutionId], references: [id])
  user        User?       @relation(fields: [userId], references: [id])
  epargnant   Epargnant?  @relation(fields: [institutionId, epargnantId], references: [institutionId, id])

  createdAt DateTime @default(now())

  @@index([institutionId, userId, status])
  @@index([epargnantId])
  @@map("notifications")
}

model JournalAudit {
  id            String  @id @default(uuid()) @db.Uuid
  institutionId String? @db.Uuid
  userId        String? @db.Uuid
  action        String
  entity        String
  entityId      String?
  before        Json?
  after         Json?
  ipAddress     String?
  correlationId String?

  institution Institution? @relation(fields: [institutionId], references: [id])
  user        User?        @relation(fields: [userId], references: [id])

  createdAt DateTime @default(now())

  @@index([institutionId, createdAt])
  @@index([userId, createdAt])
  @@index([correlationId])
  @@map("journal_audit")
}
```

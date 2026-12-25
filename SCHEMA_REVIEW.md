# KOLLEKT - Revue du modèle de données cible

Date : 18 décembre 2026

Ce document propose une architecture PostgreSQL/Prisma de production pour KOLLEKT. Le diagramme UML éventuellement fourni n'est pas une contrainte : il doit être utilisé uniquement comme référence fonctionnelle. Aucun changement n'a été appliqué à `schema.prisma`, aucune migration n'a été créée et aucune donnée n'a été modifiée.

## 1. Objectifs du modèle

Le schéma cible doit :

- isoler strictement les données de chaque institution ;
- permettre une administration générale de la plateforme ;
- éviter les doublons de comptes utilisateurs ;
- prendre en charge l'authentification hybride des épargnants ;
- garantir l'exactitude des soldes ;
- protéger les dépôts et retraits contre les doubles soumissions ;
- permettre une synchronisation hors ligne fiable ;
- offrir des rôles, permissions et journaux d'audit ;
- rester simple à migrer et à exploiter.

## 2. Principes architecturaux

### Base partagé, isolation par tenant

Une seule base PostgreSQL est conservée. Chaque donnée métier appartient à une institution via une clé `institutionId`.

Les règles suivantes sont obligatoires :

- aucune requête métier ne doit être exécutée sans tenant vérifié ;
- les relations croisées entre institutions doivent être bloquées ;
- les identifiants métier uniques restent uniques par institution ;
- les opérations doivent être réalisées dans des transactions Prisma atomiques ;
- les contrôles applicatifs complètent les contraintes de base de données.

Les contraintes PostgreSQL protègent les données au niveau SQL. Les services Prisma restent responsables de dériver le tenant depuis l'utilisateur authentifié.

### Séparation identité / profil métier

On conserve une identité technique commune, `User`, séparée des profils métier.

`User` représente une personne capable de s'authentifier :

- administrateur KOLLEKT ;
- membre institutionnel ;
- agent ;
- épargnant.

`InstitutionUser`, `Agent` et `Epargnant` représentent les rôles ou profils métier attachés à une personne.

Cette séparation évite de dupliquer les comptes lorsque les rôles évoluent.

### Héritage évité

Les modèles techniques ne doivent pas tenter de reproduire un héritage UML complet.

Les profils métier restent des relations explicitement modélisées :

- `InstitutionUser` pour les membres d'une institution ;
- `Agent` pour les capacités collectrices ;
- `Epargnant` pour les capacités d'épargne.

### Données financieres

Le schéma conserve `Decimal(15,2)` pour les montants.

Les soldes ne sont pas recalculés par le frontend. Les opérations enregistrées constituent la source de justification des soldes.

Une mutation financière doit utiliser une transaction Prisma avec :

1. verrouillage ou lecture cohérente du compte ;
2. vérification du statut ;
3. vérification du solde pour un retrait ;
4. création de la transaction ;
5. mise à jour du solde ;
6. écriture du journal d'audit.

## 3. Modèles conservés

Les modèles suivants constituent une base valide et doivent être conservés après nettoyage des relations :

| Modèle | Rôle |
|---|---|
| `User` | Identité commune et authentification |
| `Institution` | Tenant institutionnel |
| `InstitutionUser` | Membres d'une institution |
| `Role` | Groupe de permissions institutionnel |
| `DemandeInscription` | Candidature d'une IMF |
| `Agence` | Structure opérationnelle |
| `Agent` | Profil collecteur |
| `Epargnant` | Profil client épargnant |
| `ProduitEpargne` | Produit proposé par une institution |
| `CompteEpargne` | Compte et solde |
| `Transaction` | Mouvement financier confirmé ou hors ligne |
| `Notification` | Notification utilisateur ou épargnant |
| `JournalAudit` | Traces de décisions et modifications |

`JourCollecte` peut être conservé uniquement si les tournées par jour sont réellement nécessaires. Il peut devenir un sous-modèle plus simple lié aux produits ou supprimé au profit d'une entité tournée.

## 4. Modèles remplacés ou restructurés

### `User`

Le modèle actuel mélange identité globale et mot de passe obligatoire.

Conception recommandée :

- `email` nullable et unique uniquement selon la règle retenue ;
- `phone` nullable ;
- `passwordHash` nullable ;
- `status` ;
- `platformRole` nullable ;
- relation vers les membres institutionnels ;
- relation vers les profils agent et épargnant ;
- relation vers les sessions ;
- relation vers les notifications.

Les responsables institutionnels utilisent généralement `email + passwordHash`.
Les agents peuvent utiliser une authentification à définir avec l'interface métier.
Les épargnants peuvent utiliser un profil non lié à `User` avec deux identifiants séparés.

Nous recommandons cependant de conserver un `User` unique pour l'épargnant afin de préparer les sessions et les notifications. Ce n'est pas une obligation absolue : `Epargnant` peut conserver son propre secret si la complexité doit rester minimale.

Pour commencer rapidement, la recommandation principale est :

- `Epargnant` contient la référence client, les données métier et le `PIN` hashé ;
- `User` contient l'identité technique optionnelle, notamment pour le téléphone + mot de passe ;
- `Epargnant.userId` lie les deux profils lorsqu'un utilisateur secondaire existe ;
- les deux modes d'épargnant vérifient que l'épargnant appartient à l'institution courante.

Cela évite deux comptes indépendants tout en permettant une migration progressive.

### `InstitutionUser`

Ce modèle convient comme liaison de membre.

Améliorations :

- contrainte unique `(userId, institutionId)` ;
- index sur `(institutionId, roleId)` ;
- date d'inactivation ou statut optionnel ;
- relation vers l'utilisateur ayant créé ou désactivé le membre.

Le rôle doit être tenant-scoped. Un utilisateur ne doit pas recevoir un rôle appartenant à une autre institution.

### `Role`

Le modèle `Role` doit rester tenant-scoped.

Ajouter une relation avec les permissions est préférable à une liste de permissions dans une colonne JSON.

Modèles recommandés :

- `Permission`
- `RolePermission`

`Permission` doit stocker un code stable, par exemple :

- `institution.manage`
- `agency.manage`
- `agent.manage`
- `saver.manage`
- `product.manage`
- `account.view`
- `transaction.create`
- `transaction.confirm`
- `transaction.view`
- `report.view`
- `registration.approve`

Les codes doivent être constants côté application. Les permissions doivent être vérifiées dans les services Express, pas uniquement dans les écrans Next.js.

### `DemandeInscription`

Le modèle est conservé.

Le premier statut reste `PENDING`.

Après décision :

- `APPROVED` : une institution peut être créée séparément ;
- `REJECTED` : la demande reste archivée ;
- aucune demande approuvée ne doit activer automatiquement l'institution ;

L'approbation doit créer ou préparer l'institution selon un flux en transaction.

Contrainte recommandée :

- une institution possède au plus une demande approuvée ;
- les décisions sont enregistrées avec la date et l'administrateur ayant décidé.

## 5. Authentification hybride des épargnants

La décision validée est :

1. référence client + code PIN, mode principal ;
2. téléphone + mot de passe, mode secondaire.

### Modèle recommandé

La solution minimale professionnelle consiste à ajouter les éléments suivants à `Epargnant` :

- `pinHash`
- `failedPinAttempts`
- `pinLockedUntil`
- `lastLoginAt`

Et à conserver ou ajouter les éléments suivants à `User` :

- `phone`
- `passwordHash`
- `failedPasswordAttempts`
- `passwordLockedUntil`
- `lastLoginAt`

Le modèle hybride reste lié par `Epargnant.userId -> User`.

Le téléphone reste tenant-scoped :

```prisma
@@unique([institutionId, phone])
```

Cette contrainte doit être appliquée au niveau de `Epargnant` ou de `User`, selon l'emplacement final du téléphone.

La référence client reste tenant-scoped :

```prisma
@@unique([institutionId, clientCode])
```

### Stockage des secrets

- Le PIN doit utiliser Argon2id ou bcrypt avec coût adapté.
- Le mot de passe doit utiliser Argon2id ou bcrypt avec coût adapté.
- Aucun secret en clair ne doit être enregistré.
- Le PIN ne doit pas être journalisé.
- Les erreurs d'authentification ne doivent pas révéler si la référence, le téléphone ou le compte existe.
- Les champs d'essais échoués doivent être mis à jour atomiquement.

### Protection contre les tentatives répétées

Deux types de limites sont recommandés :

- verrouillage progressif du profil épargnant ;
- limitation globale API par institution et adresse IP.

Les limites peuvent être :

- compteur d'échecs ;
- verrouillage temporaire ;
- heure de réinitialisation ;
- horodatage du dernier échec ;
- journal des tentatives sans conserver le secret saisi.

Un modèle dédié `AuthenticationAttempt` peut être ajouté si les exigences de sécurité ou d'audit l'exigent.

Ce modèle n'est pas nécessaire dans la première version si les compteurs et événements d'audit suffisent.

## 6. Sessions et jetons

KOLLEKT doit garder une seule stratégie d'authentification cohérente pour tous les profils.

Deux options sont possibles :

### Option recommandée : sessions HTTP sécurisées

- cookies `HttpOnly`, `Secure`, `SameSite`;
- révocation côté serveur ;
- rotation de session ;
- modèle `Session` ;
- meilleur contrôle des appareils PWA.

Cette option est adaptée aux PWA Next.js lorsqu'elles sont servies depuis des domaines connus.

### Option alternative : access/refresh tokens

- access token court ;
- refresh token révoqué ;
- stockage sécurisé ;
- plus de complexité côté PWA.

Une décision définitive est nécessaire avant l'implémentation. La recommandation initiale est une authentification par sessions HTTP sécurisées.

Si un modèle `Session` est retenu :

- `id`
- `userId`
- `institutionId?`
- `expiresAt`
- `revokedAt`
- `ipAddress`
- `userAgent`
- `createdAt`

Pour les PWA, une session de longue durée peut être liée à l'appareil, mais doit rester révocable.

## 7. Produits, comptes et soldes

### `ProduitEpargne`

Le modèle doit conserver :

- `institutionId`
- code tenant-scoped ;
- catégorie ;
- fréquence ;
- limites min/max ;
- statut ;
- description.

Le produit doit être actif avant création d'un compte.

### `CompteEpargne`

Le modèle doit conserver :

- `institutionId`
- `epargnantId`
- `produitId`
- numéro de compte tenant-scoped ;
- solde ;
- statut.

Contraintes recommandées :

- l'épargnant appartient à la même institution que le compte ;
- le produit appartient à la même institution ;
- un compte n'est jamais créé pour un produit inactif ;
- aucun solde négatif non autorisé.

Une contrainte PostgreSQL peut empêcher un solde négatif pour les dépôts simples, mais les règles métier restent dans le service transactionnel.

### `Transaction`

Le modèle actuel possède plusieurs champs utiles :

- `institutionId`
- `compteEpargneId`
- `agentId`
- `reference`
- `idempotencyKey`
- type ;
- montant ;
- soldes avant/après ;
- statut ;
- date d'opération ;
- date de synchronisation.

Le modèle doit distinguer les opérations locales des opérations serveur.

Nous recommandons un statut serveur plus explicite :

```text
DRAFT
PENDING_SYNC
CONFIRMED
REJECTED
FAILED_SYNC
```

Toutefois, `DRAFT` et `PENDING_SYNC` sont des états locaux PWA. Ils ne doivent pas être présentés comme confirmés dans l'interface.

Le serveur peut conserver uniquement :

- `PENDING_SYNC`
- `CONFIRMED`
- `REJECTED`
- `FAILED_SYNC`

Après synchronisation réussie, `PENDING_SYNC` devient `CONFIRMED`.

Les champs nécessaires sont :

- cle d'idempotence unique par institution ;
- reference unique par institution ;
- montant strictement positif ;
- statut ;
- date locale ;
- date serveur ;
- date de synchronisation ;
- source locale ou web ;
- identifiant local PWA optionnel ;
- identifiant de lot ou tournée optionnel.

Une opération rejetée ne doit pas modifier le solde.

## 8. Hors ligne et synchronisation

### Principe

Les PWA doivent enregistrer les opérations dans IndexedDB.

Chaque opération locale contient :

- identifiant UUID créé sur l'appareil ;
- clé d'idempotence ;
- institution ;
- compte ;
- montant ;
- type ;
- date locale ;
- état de synchronisation ;
- compteur de tentatives ;
- erreur éventuelle ;
- horodatage de dernière tentative.

### Modèle minimal côté serveur

Si les transactions servent déjà à recevoir les opérations synchronisées, un champ `source` ou `syncStatus` suffit pour la première version.

Si plusieurs lots doivent être suivis, ajouter :

- `SyncBatch`
- `SyncOperation`

Les modèles ne sont pas indispensables avant que les PWA soient développées.

`SyncBatch` peut contenir :

- `id`
- `institutionId`
- `agentId`
- `deviceId`
- `status`
- `startedAt`
- `completedAt`
- compteurs envoyés, confirmés et rejetés.

`SyncOperation` peut contenir :

- `id`
- `syncBatchId`
- `transactionId`
- `idempotencyKey`
- `status`
- `attemptCount`
- `lastError`
- `syncedAt`.

Cette structure doit rester optionnelle jusqu'à validation du parcours PWA.

### Reprise fiable

Les opérations utilisent l'idempotence côté serveur.

Un même UUID ou code d'idempotence soumis plusieurs fois doit retourner la même opération sans changer le solde une seconde fois.

Les conflits doivent être conservés sous forme d'erreur explicite et non écrasés silencieusement.

## 9. Journal d'audit

Le modèle `JournalAudit` est conservé.

Il est recommandé d'ajouter :

- `institutionId` nullable uniquement pour les actions plateforme ;
- `actorId` ou l'utilisation explicite de `userId` ;
- `action`
- `entity`
- `entityId`
- `before`
- `after`
- `ipAddress`
- `correlationId`
- `createdAt`.

Ne jamais journaliser :

- PIN ;
- mot de passe ;
- hash complet ;
- données de carte ou autres secrets ;
- payload hors ligne contenant des secrets.

Les événements financiers doivent inclure une référence vers la transaction.

## 10. Modèles potentiellement à ajouter

| Modèle | Nécessité estimée | Décision |
|---|---|---|
| `Permission` | Autorisations fines | À ajouter avec les rôles |
| `RolePermission` | Lien rôle-permission | À ajouter avec les rôles |
| `Session` | Révocation des authentifications | Recommandé |
| `AuthenticationAttempt` | Audit et protection PIN/mot de passe | À confirmer |
| `SyncBatch` | Suivi d'un lot PWA | À confirmer lors des PWA |
| `SyncOperation` | Résultat détaillé des opérations locales | À confirmer lors des PWA |
| `Tournee` | Parcours des agents | À confirmer selon le métier |
| `ArretTournee` | Étapes ordonnées d'une tournée | À confirmer selon le métier |

## 11. Modèles à remplacer ou supprimer

Aucun modèle actuel n'est supprimé dans la proposition immédiate.

Avant toute suppression réelle, il faut confirmer les données déjà créées et les API prévues.

Simplifications possibles :

- supprimer `JourCollecte` si les tournées remplacent ce concept ;
- ne pas dupliquer les profils épargnant et utilisateur ;
- ne pas créer de table distincte pour chaque type d'utilisateur ;
- ne pas ajouter les tournes avant le développement PWA agent ;
- ne pas ajouter un modèle de sessions si l'authentification reste à implémenter selon le choix JWT.

## 12. Contraintes d'unicité cible

### Tenant-local

- `(institutionId, code)` pour les produits ;
- `(institutionId, code)` pour les agences ;
- `(institutionId, matricule)` pour les agents ;
- `(institutionId, clientCode)` pour les épargnants ;
- `(institutionId, accountNumber)` pour les comptes ;
- `(institutionId, reference)` pour les transactions ;
- `(institutionId, idempotencyKey)` pour les transactions ;
- `(institutionId, roleCode)` pour les rôles ;
- `(institutionId, phone)` pour l'identifiant téléphone secondaire ;
- `(institutionId, dayOfWeek, produitId)` pour les jours de collecte si conservé.

### Global

- `User.email` si l'email reste obligatoire pour les membres ;
- `Institution.slug` ;
- `Institution.email` ;
- `DemandeInscription` vers `Institution` reste une relation unique ;
- `Session.tokenHash` si les tokens sont utilisés.

## 13. Enums recommandés

Enum conservés :

- `PlatformRole`
- `InstitutionStatus`
- `UserStatus`
- `AgentStatus`
- `SaverStatus`
- `ProductCategory`
- `CollectionFrequency`
- `ProductStatus`
- `AccountStatus`
- `TransactionType`
- `TransactionStatus`
- `NotificationType`
- `NotificationChannel`
- `NotificationStatus`
- `RegistrationStatus`

Enum à définir lors du développement concerné :

- `PermissionScope`
- `SyncStatus`
- `SyncOperationStatus`
- `SessionStatus`
- `TourneeStatus`

Ne pas modifier les enums existants avant validation des parcours métier.

## 14. Proposition Prisma conceptuelle

La structure suivante illustre le noyau de l'architecture :

```prisma
model User {
  id             String  @id @default(uuid()) @db.Uuid
  email          String? @unique
  passwordHash   String?
  phone          String?
  firstName      String
  lastName       String
  platformRole   PlatformRole?
  status         UserStatus @default(ACTIVE)

  memberships    InstitutionUser[]
  agentProfile   Agent?
  saverProfile   Epargnant?
  sessions       Session[]
  notifications  Notification[]
  auditLogs      JournalAudit[]
}

model Institution {
  id      String @id @default(uuid()) @db.Uuid
  name    String
  slug    String @unique
  status  InstitutionStatus @default(PENDING)

  agencies        Agence[]
  roles           Role[]
  memberships     InstitutionUser[]
  agents          Agent[]
  savers          Epargnant[]
  products        ProduitEpargne[]
  accounts        CompteEpargne[]
  transactions    Transaction[]
  notifications   Notification[]
}

model Epargnant {
  id             String @id @default(uuid()) @db.Uuid
  institutionId  String @db.Uuid
  userId         String? @unique @db.Uuid
  clientCode     String
  pinHash        String?
  failedPinAttempts Int @default(0)
  pinLockedUntil DateTime?
  status         SaverStatus @default(ACTIVE)

  institution    Institution @relation(fields: [institutionId], references: [id])
  user           User? @relation(fields: [userId], references: [id])
  accounts       CompteEpargne[]

  @@unique([institutionId, clientCode])
  @@index([institutionId])
}

model Transaction {
  id              String @id @default(uuid()) @db.Uuid
  institutionId   String @db.Uuid
  compteEpargneId String @db.Uuid
  agentId         String? @db.Uuid
  reference       String
  idempotencyKey  String
  type            TransactionType
  amount          Decimal @db.Decimal(15, 2)
  balanceBefore   Decimal @db.Decimal(15, 2)
  balanceAfter    Decimal @db.Decimal(15, 2)
  status          TransactionStatus @default(CONFIRMED)
  source          TransactionSource @default(WEB)
  operationDate   DateTime @default(now())
  syncedAt        DateTime?

  institution     Institution @relation(fields: [institutionId], references: [id])
  account         CompteEpargne @relation(fields: [compteEpargneId], references: [id])
  agent           Agent? @relation(fields: [agentId], references: [id])

  @@unique([institutionId, reference])
  @@unique([institutionId, idempotencyKey])
  @@index([institutionId, operationDate])
}
```

Ce modèle est conceptuel. Il ne remplace pas `schema.prisma` avant validation.

## 15. Risques et compromis

### Risque : complexité des permissions

Ajouter `Permission` et `RolePermission` apporte une gestion fine, mais nécessite des migrations, des seeds de permissions et des tests d'autorisation.

Compromis retenu : commencer avec des rôles standards et une matrice de permissions centrale, puis migrer vers des permissions relationnelles si nécessaire.

### Risque : sessions

Les sessions HTTP sécurisées sont plus faciles à révoquer mais nécessitent une configuration CORS, des cookies sécurisés et une infrastructure HTTPS.

Les JWT peuvent être plus simples pour certaines API mais rendent les révocations plus difficiles.

Compromis recommandé : sessions HTTP sécurisées en priorité.

### Risque : secrets épargnants

Le PIN et le mot de passe peuvent vivre dans des modèles différents.

Compromis recommandé : un seul `User` technique lie à un profil `Epargnant`, avec deux secrets possibles selon le mode utilisé.

### Risque : transactions hors ligne

Une trop grande complexité locale peut ralentir le développement.

Compromis recommandé :

- UUID local ;
- clé d'idempotence ;
- statut local ;
- synchronisation directe ;
- modèle de lot ajouté seulement si le suivi opérationnel le justifie.

### Risque : migrations

Le modèle actuel contient déjà des données possibles.

Avant toute migration :

- sauvegarde complète ;
- migration en environnement de développement ;
- stratégie pour les champs obligatoires ;
- tests sur données représentatives ;
- migration transactionnelle ou par étapes ;
- vérification des contraintes.

## 16. Recommandation finale

Le modèle actuel ne doit pas être reconstruit intégralement.

Il contient déjà les bons domaines métier fondamentaux :

- institution ;
- utilisateur ;
- rôle ;
- agence ;
- agent ;
- épargnant ;
- produit ;
- compte ;
- transaction ;
- notification ;
- audit.

Les extensions prioritaires sont :

1. permissions ;
2. sessions ;
3. authentification hybride ;
4. statut de synchronisation ;
5. contraintes tenant plus strictes ;
6. tournée uniquement si les parcours PWA le justifient.

Cette approche conserve une base existante utile tout en corrigeant les fondations manquantes sans sur-concevoir.

## 17. Décisions attendues avant modification

1. Session HTTP sécurisée ou JWT.
2. Emplacement des secrets de l'épargnant.
3. Rôles institutionnels initiaux.
4. Permissions initiales.
5. Statuts de transactions synchronisées.
6. Besoin réel d'un modèle de tournée.
7. Durée et règles des verrouillages.

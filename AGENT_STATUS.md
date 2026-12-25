# KOLLEKT - Statut global et passation aux agents IA

Derniere verification documentaire : 21 decembre 2026.
Etat du projet : developpement MVP avance, puis mise en pause temporaire.
Document source pour la reprise : lire ce fichier integralement avant toute intervention.

## INSTRUCTIONS OBLIGATOIRES POUR LA REPRISE

Le prochain agent doit obligatoirement :

1. Lire integralement ce document avant toute intervention.
2. Examiner le code existant avant de proposer ou modifier une implementation.
3. Ne pas reconstruire les fonctionnalites deja presentees comme operationnelles.
4. Travailler fonctionnalite par fonctionnalite, en preservant les parcours existants.
5. Respecter les decisions metier, les autorisations, l'isolation multi-tenant et les transactions financieres documentees.
6. Examiner les migrations deja appliquees et ne jamais ajouter de migration sans presentation prealable du delta exact a l'utilisateur.
7. Attendre l'approbation explicite de l'utilisateur avant toute modification Prisma ou migration.
8. Ne jamais supprimer, reinitialiser ou alterer des donnees existantes pour faciliter les tests.
9. Utiliser uniquement des donnees temporaires clairement identifiables et ne jamais supprimer une operation financiere deja confirmee.
10. Tester chaque changement avant de le declarer termine.
11. Mettre a jour ce fichier apres chaque etape significative.
12. Ne pas commencer une autre fonctionnalite lorsqu'une fonctionnalite en cours n'est pas validee.

## 1. PRESENTATION DU PROJET

KOLLEKT est une plateforme SaaS multi-tenant destinee aux institutions de microfinance pour digitaliser :

- l'inscription et l'administration des IMF ;
- les agences, agents, responsables et epargnants ;
- les produits d'epargne ;
- les comptes d'epargne ;
- les depots et retraits ;
- le suivi operationnel des agents et des institutions.

Objectif actuel :

- fournir un MVP web professionnel utilisable par un SUPER_ADMIN, un RESPONSABLE_IMF et un AGENT_COLLECTEUR ;
- conserver une base PostgreSQL partagee avec isolation stricte par institution ;
- securiser les operations financieres par transactions Prisma atomiques, soldes avant/apres et idempotence ;
- preparer une utilisation PWA sur le terrain, sans promettre une gestion hors ligne complete tant que le shell complet et la synchronisation ne sont pas robustes.

## 2. STACK TECHNIQUE

Frontend :

- Next.js 16.5.1 ;
- React 19.3.1 ;
- TypeScript strict ;
- Tailwind CSS 4.3.3 ;
- Lucide React ;
- PWA minimale avec manifest Next.js, service worker et IndexedDB ;
- Appels API avec cookies de session via `credentials: "include"`.

Backend :

- Node.js ;
- Express 5 ;
- TypeScript NodeNext ;
- Prisma 7.10.1 ;
- PostgreSQL ;
- Argon2id pour les mots de passe ;
- CORS restreint aux origines configurees ;
- Helmet, Morgan et gestionnaire d'erreurs global.

Base de donnees :

- base PostgreSQL partagee ;
- schema `public` ;
- base/connexion configurees dans `backend/.env` ;
- Prisma utilise le schema `backend/prisma/schema.prisma` ;
- le client genere se trouve dans `backend/src/generated/prisma`.

## 3. ORGANISATION DES DOSSIERS

```text
backend/
  prisma/
    schema.prisma
    migrations/
  src/
    app.ts
    server.ts
    seed.ts
    config/
    middlewares/
    routes/
    services/
    validators/
    types/
    generated/prisma/

frontend/
  public/
  src/
    app/
      administration/
      institution/
      collecte/
      connexion/
      inscription-institution/
    components/
      auth/
      layout/
      landing/
      ui/
    lib/

AGENT_STATUS.md
README.md
SCHEMA_REVIEW.md
docs/architecture/SCHEMA_REVIEW.md
```

## 4. BASE DE DONNEES ET PRISMA

Migrations presentes :

1. `20261214112714_init`
2. `20261218134952_registration_requests_mvp`
3. `20261218141042_auth_sessions_and_attempts`
4. `20261220200327_institution_branding` (approuvee explicitement par l'utilisateur : ajout de `commercialName`, `secondaryColor`, `accentColor`, `backgroundColor` sur `Institution` ; `logoUrl` et `primaryColor` existaient deja ; aucune suppression ni reecriture de donnees)
5. `20261221103405_saver_pin_access` (approuvee explicitement par l'utilisateur : ajout de `pinHash`, `pinUpdatedAt`, `pinMustChange` sur `Epargnant` ; aucune autre modification ; donnees existantes conservees, verifiees par comptage avant/apres)
6. `20261221125930_saver_common_auth` (approuvee explicitement par l'utilisateur : ajout de `User.mustChangePassword`, index unique global `Epargnant.clientCode`, reprise `mustChangePassword = true` pour les comptes epargnants existants ; colonnes PIN conservees ; aucun doublon de reference client verifie avant creation de l'index)

Prisma a ete utilise sans changement de schema depuis les fonctionnalites suivantes :

- sessions ;
- institutions ;
- agences ;
- agents ;
- epargnants ;
- produits d'epargne ;
- comptes d'epargne ;
- depots ;
- retraits ;
- PWA ;
- historique hors ligne ;
- cloture journaliere agent (lecture seule) ;
- tableau de bord et supervision financiere responsable (lecture seule, etape 1) ;
- performances des agents, journal d'audit et rapprochement responsable (lecture seule, sans changement de schema) ;
- personnalisation de l'identite visuelle par institution (migration `20261220200327_institution_branding`, approuvee).

Schemas ou migrations futurs : aucune migration ne doit etre ajoutee sans presentation du delta exact, justification, consequences et approbation explicite de l'utilisateur.

## 5. MODELES METIER ESSENTIELS

Identite et autorisations :

- `User` ;
- `Session` ;
- `AuthenticationAttempt` ;
- `Role` ;
- `InstitutionUser` ;
- `PlatformRole` ;
- `UserStatus`.

Institutions :

- `Institution` ;
- `DemandeInscription` ;
- `InstitutionStatus`.

Structures operationnelles :

- `Agence` ;
- `Agent` ;
- `AgentStatus` ;
- `Epargnant` ;
- `SaverStatus`.

Epargne :

- `ProduitEpargne` ;
- `ProductCategory` ;
- `CollectionFrequency` ;
- `ProductStatus` ;
- `CompteEpargne` ;
- `AccountStatus`.

Finance :

- `Transaction` ;
- `TransactionType` avec `DEPOSIT` et `WITHDRAWAL` ;
- `TransactionStatus` avec `CONFIRMED` et `REJECTED` ;
- champs `idempotencyKey`, `balanceBefore`, `balanceAfter`, `syncedAt`, `reference`, `operationDate` ;
- contraintes d'unicite `(institutionId, reference)` et `(institutionId, idempotencyKey)`.

Audit :

- `JournalAudit` ;
- les actions financieres et les changements sensibles sont journalises lorsqu'une fonctionnalite les met en oeuvre.

## 6. ARCHITECTURE MULTI-TENANT

Regles obligatoires :

- chaque donnee operationnelle doit etre rattachee a son `institutionId` ;
- l'institution d'une operation responsable ou agent provient de la session authentifiee ;
- les requetes ne doivent pas accepter aveuglement un `institutionId` du frontend ;
- les responsables ne peuvent gerer que les donnees de leur institution ;
- les agents ne peuvent agir que dans leur institution ;
- l'administration KOLLEKT peut consulter les donnees globales en lecture ou avec les actions explicitement prevues ;
- une agence etant definie dans une institution ne peut pas recevoir un agent ou un rattachement d'une autre institution ;
- les echecs inter-institutions doivent etre testes backend et retourner une erreur explicite.

Une institution suspendue doit etre bloquee pour les operations metier prevues.
Une institution doit avoir ete approuvee avant l'activation operationnelle.

## 7. AUTHENTIFICATION, ROLES ET AUTORISATIONS

Authentification :

- cookies HTTPOnly ;
- token de session hashé en base ;
- expiration et révocation ;
- Argon2id ;
- verrouillage apres echecs ;
- `requireSession`, `requirePlatformRole` et `requireRole` dans `backend/src/middlewares/authMiddleware.ts`.

Roles actuels utilises :

- `SUPER_ADMIN` pour l'administration centrale ;
- `RESPONSABLE_IMF` pour l'institution ;
- `AGENT_COLLECTEUR` pour les operations terrain ;
- `EPARGNANT` dispose desormais d'un parcours de consultation complet (espace `/espace`, §10.21) ;
- `SUPPORT` existe dans l'architecture mais ne dispose pas d'un parcours complet.

Redirections actuelles :

- SUPER_ADMIN -> `/administration` ;
- RESPONSABLE_IMF -> `/institution` ;
- AGENT_COLLECTEUR -> `/collecte`.

## 8. ROUTES BACKEND ACTUELLES

API publiques/protegees principales :

- `/api/health`
- `/api/auth/*`
- `/api/registrations/*`
- `/api/institution/dashboard` (lecture seule, `RESPONSABLE_IMF`, §10.14)
- `/api/institution/operations` (lecture seule, `RESPONSABLE_IMF`, §10.14)
- `/api/institution/operations/:id` (lecture seule, `RESPONSABLE_IMF`, §10.14)
- `/api/institution/supervision/agents` (options agents recherchables et paginées, `RESPONSABLE_IMF`)
- `/api/institution/supervision/agencies` (options agences recherchables et paginées, `RESPONSABLE_IMF`)
- `/api/institution/performance/agents` (lecture seule, `RESPONSABLE_IMF`, §10.15)
- `/api/institution/audit` (lecture seule, `RESPONSABLE_IMF`, §10.16)
- `/api/institution/reconciliation` (lecture seule, `RESPONSABLE_IMF`, §10.17)
- `/api/institution/branding` (GET lecture session, PATCH `RESPONSABLE_IMF`, §10.18)
- `/api/institution/branding/reset` (POST `RESPONSABLE_IMF`, §10.18)
- `/api/institution/me`
- `/api/institutions/*`
- `/api/institution/agencies/*`
- `/api/institution/agents/*`
- `/api/institution/epargnants/*`
- `/api/collecte/epargnants/*`
- `/api/institution/produits/*`
- `/api/institution/comptes/*`
- `/api/collecte/comptes/*`

Le SUPER_ADMIN n'accede qu'aux routes de `/api/registrations/*` (administration) et `/api/institutions/*` ; les anciens routeurs admin `/api/agencies`, `/api/agents`, `/api/epargnants`, `/api/produits` et `/api/comptes` ont ete retires (§10.20).
- `/api/collecte/depots/*`
- `/api/collecte/retraits/*`
- `/api/collecte/operations` (lecture unifiée détaillée §10.13)
- `/api/collecte/cloture-journaliere/*`
- `/api/institution/epargnants/:id/access` (etat) et `/access/{suspend,reactivate,block,reset-password}` (gestion de l'acces epargnant, `RESPONSABLE_IMF`, §10.21)
- `/api/auth/login` (formulaire commun : e-mail pour le personnel, reference client pour l'epargnant)
- `/api/espace/*` (`me`, `dashboard`, `comptes`, `operations`, `operations/:id`, `profil`, `password` ; role `EPARGNANT` uniquement, §10.21)

Toutes les operations responsables et agents doivent continuer a utiliser ces routeurs avec les middlewares existants.

## 9. NAVIGATION FRONTEND ACTUELLE

Shell reutilisable :

- `frontend/src/components/layout/AppShell.tsx`
- layouts distincts pour administration, institution et collecte.

Routes administrateur (limitees a la plateforme, §10.20) :

- `/administration`
- `/administration/institutions`
- `/administration/demandes`

Routes responsable IMF :

- `/institution`
- `/institution/supervision`
- `/institution/performances`
- `/institution/audit`
- `/institution/rapprochement`
- `/institution/informations`
- `/institution/agences`
- `/institution/agents`
- `/institution/epargnants`
- `/institution/produits`
- `/institution/comptes`

Routes agent :

- `/collecte`
- `/collecte/depot`
- `/collecte/retrait`
- `/collecte/epargnants`
- `/collecte/comptes`
- `/collecte/historique`
- `/collecte/cloture`

Routes epargnant (connexion via le formulaire commun `/connexion`) :

- `/espace`
- `/espace/comptes`
- `/espace/historique`
- `/espace/historique/[id]`
- `/espace/profil`

Routes publiques :

- `/`
- `/connexion`
- `/inscription-institution`

## 10. FONCTIONNALITES REALISEES

### 10.1 Demandes d'inscription

Operationnel :

- formulaire public ;
- liste, detail, approbation et rejet administrateur ;
- creation automatique d'une institution ACTIVE apres approbation ;
- motif de rejet ;
- journal d'audit ;
- motifs obligatoires ;
- aucune suppression physique.

### 10.2 Authentification et sessions

Operationnel :

- connexion e-mail/mot de passe ;
- cookies HttpOnly ;
- sessions hashées et révocables ;
- verrouillage temporaire apres echecs ;
- redirection par role ;
- route `/api/auth/me` ;
- deconnexion.

### 10.3 Institutions

Operationnel :

- liste avec recherche et filtres ;
- fiche détaillée ;
- activation ;
- suspension avec motif ;
- historique d'audit ;
- tableau responsable limité à son institution.

### 10.4 Agences

Operationnel :

- CRUD responsable par institution ;
- code unique tenant-scoped ;
- activation/desactivation ;
- refus lors d'agent actif ;
- vue globale administrateur ;
- pas de suppression physique.

### 10.5 Agents

Operationnel :

- liste responsable tenant-scoped ;
- création/modification ;
- affectation a une agence de l'institution ;
- activation/desactivation ;
- comptes professionnels ;
- vue globale administrateur ;
- identification matricule tenant-scoped ;
- mot de passe temporaire au moment de la creation ;
- redirection `/collecte`.

### 10.6 Epargnants

Operationnel :

- liste responsable avec recherche ;
- creation/modification ;
- activation/desactivation ;
- référence client automatique ;
- contrôles téléphone et référence tenant-scoped ;
- fiche détaillée ;
- lecture globale administrateur ;
- lecture et création limitée agent ;
- aucune création automatique de compte utilisateur pour l'épargnant ;
- champ agence non disponible sur `Epargnant` ;
- champs sexe et date de naissance non disponibles.

### 10.7 Produits d'epargne

Operationnel :

- création/modification responsable ;
- code unique tenant-scoped ;
- catégorie, périodicité, montants et description ;
- activation/suspension ;
- nombre de comptes associés ;
- vue globale administrateur ;
- aucun champ frais ou conditions particulières inventé ;
- aucun écran de comptes ouverture ici.

### 10.8 Comptes d'epargne

Operationnel :

- ouverture responsable ;
- épargnant actif et produit actif obligatoire ;
- vérification tenant du produit et de l'épargnant ;
- référence compte auto `CPT-00000000...` ;
- solde initial à zéro ;
- consultation responsable, agent et administrateur ;
- activation/suspension ;
- interdiction d'ouverture si produit suspendu ;
- aucun dépôt/retrait créé depuis l'ouverture ;
- aucune modification directe du solde depuis l'interface.

### 10.9 Depots en ligne

Operationnel :

- page `/collecte/depot` ;
- recherche épargnant ;
- sélection compte actif ;
- saisie montant entier positif ;
- limites de montant du produit ;
- confirmation serveur ;
- transaction atomique ;
- mise à jour du solde dans la même transaction Prisma que `Transaction` ;
- attribution automatique à l'agent connecté ;
- référence `DEP-...` ;
- preuve imprimable après confirmation ;
- historique `/collecte/historique` ;
- statut serveur `CONFIRMED` ;
- doublons empêchés par `(institutionId, idempotencyKey)`.

### 10.10 Retraits

Operationnel :

- page `/collecte/retrait` ;
- recherche épargnant ;
- sélection compte actif ;
- affichage du solde ;
- montant entier positif ;
- rejet si montant supérieur au solde ;
- confirmation serveur ;
- transaction atomique ;
- solde jamais négatif ;
- référence `RET-...` ;
- justificatif après confirmation ;
- attribution à l'agent connecté ;
- doublons empêchés par `(institutionId, idempotencyKey)`;
- retraits strictement en ligne ;
- aucun retrait hors ligne ;
- correction : la route `GET /api/collecte/retraits` est enregistree des le demarrage du serveur (elle etait auparavant declaree dans une fonction interne).

### 10.11 PWA et depots hors ligne

Present :

- manifest Next.js `/manifest.webmanifest` ;
- icônes PWA 192×192 et 512×512 ;
- service worker `/sw.js` ;
- cache statique limité aux ressources statiques ;
- IndexedDB `kollekt-offline` ;
- collection `deposits` ;
- statuts locaux `PENDING_SYNC`, `SYNC_ERROR`, `SYNCED`, `REJECTED` ;
- champs agent/institution/account/accountNumber/saverName/productName/montant/date/clé/état ;
- synchronisation au retour de connexion et à l'ouverture de l'application ;
- file d'attente interne (`syncQueue` dans `frontend/src/lib/offlineDeposits.ts`) sérialisant les synchronisations automatiques et manuelles ;
- relance manuelle globale et relance ciblée d'un dépôt `SYNC_ERROR` dans l'historique ;
- bilan lisible après chaque synchronisation (`formatSyncResult` + événement fenêtre `kollekt:offline-sync-completed`) ;
- aucune suppression d'enregistrement IndexedDB après synchronisation ou rejet ;
- aucune réponse API privée, session ou donnée financière serveur mise en cache.

Comportement actuel :

- un depot hors ligne est enregistré localement uniquement ;
- il ne crée aucune transaction côté serveur ;
- il ne modifie aucun solde avant confirmation ;
- il utilise la même cle d'idempotence lors de la synchronisation ;
- la correspondance serveur exige type `DEPOSIT`, statut `CONFIRMED`, institution, compte, montant entier, agent et clé d'idempotence identiques avant de marquer `SYNCED` ;
- les erreurs 4xx définitives deviennent `REJECTED`, les erreurs temporaires restent `SYNC_ERROR` ;
- aucun enregistrement local n'est supprimé ni présenté comme une seconde opération après `SYNCED` (référence serveur + lien vers la transaction).

### 10.12 Cloture journaliere agent

Operationnel :

- page `/collecte/cloture`, accessible depuis le menu agent « Cloture journaliere » ;
- endpoint `GET /api/collecte/cloture-journaliere?date=AAAA-MM-JJ`, protege par `requireSession` et `requireRole("AGENT_COLLECTEUR")` ;
- date par defaut : jour courant dans le fuseau `Africa/Lome` ;
- periode de cloture semi-ouverte `[00h00, 00h00 le jour suivant[` dans `Africa/Lome` ;
- institution et agent determines uniquement cote serveur depuis la session, puis filtre strict sur `institutionId`, `agentId` et `operationDate` ;
- une seule requete `findMany` alimente a la fois la liste detaillee et les totaux, garantissant leur coherence ;
- seules les transactions serveur `CONFIRMED` alimentent les totaux ; les transactions `REJECTED` figurent dans la liste avec une mention et sont exclues des montants ;
- montants recalcules en `Prisma.Decimal` (jamais en nombres flottants), avec depots, retraits, nombre total d'operations confirmees et net = depots - retraits ;
- consultation dynamique, sans validation definitive, verrouillage ni persistance ;
- section distincte « Depots en attente de synchronisation » alimentee par IndexedDB (`PENDING_SYNC` et `SYNC_ERROR` uniquement), affichee hors totaux et sans compter les depots deja synchronises ;
- les depots hors ligne restent rattaches a leur date de confirmation serveur ;
- rendu mobile verifie et impression professionnelle (en-tete institution, agent, periode, totaux, tableau detaille, mentions) ;
- aucune modification de `schema.prisma`, aucune migration, aucune ecriture sur les transactions ou les soldes.

### 10.13 Suivi unifié des opérations, justificatifs et synchronisation locale

Opérationnel :

- endpoint `GET /api/collecte/operations` (`backend/src/routes/operationsRoutes.ts`, `backend/src/services/agentOperationsService.ts`), protégé par `requireSession` et `requireRole("AGENT_COLLECTEUR")`, institution et agent déduits de la session ;
- filtres validés strictement : `search` (référence ou numéro de compte), `type` (`DEPOSIT`/`WITHDRAWAL`), `status` (`CONFIRMED`/`REJECTED`), `dateFrom`, `dateTo` (dates civiles `AAAA-MM-JJ` interprétées en période semi-ouverte `Africa/Lome`), `page`, `limit` (plafonné à 100) ;
- pagination globale cohérente dépôts + retraits, tri `operationDate desc, id desc` ;
- réponse `{ items, summary, pagination }` ; `summary` calculé sur tous les résultats correspondant aux filtres, toutes pages confondues : dépôts/retraits confirmés (nombre + montant), `rejectedCount`, `totals.confirmedCount`, `totals.netAmount = dépôts − retraits` via `Prisma.Decimal` ;
- les endpoints existants `/collecte/depots/*` et `/collecte/retraits/*` sont conservés ;
- page `/collecte/historique` : filtres appliqués via « Appliquer les filtres »/Entrée + « Réinitialiser », résumé filtré, pagination serveur, détail par clic ou lien profond `?id=...&type=DEPOSIT|WITHDRAWAL` (type optionnel : tentative dépôt puis retrait) ;
- justificatif commun `frontend/src/components/collecte/TransactionReceipt.tsx` utilisé après confirmation dépôt/retrait et depuis l'historique : logo/nom institution, type, référence, montant, épargnant, compte, produit, date/heure `Africa/Lome`, agent, statut réel, soldes avant/après si disponibles ;
- impression isolée : seul le justificatif est imprimé (navigation, filtres, liste et suivi local masqués en print) ; bouton d'impression affiché uniquement pour une transaction `CONFIRMED`, une transaction `REJECTED` affiche son statut sans justificatif de confirmation imprimable ;
- section locale distincte « Suivi des dépôts hors ligne » dans l'historique : statuts locaux explicites (`PENDING_SYNC`, `SYNC_ERROR`, `SYNCED`, `REJECTED`), tentatives/dernière tentative/erreur, référence serveur et bouton « Voir la transaction serveur » pour `SYNCED`, relance ciblée `SYNC_ERROR`, bouton de synchronisation globale, bilan après synchronisation ; jamais mélangés aux statuts serveur ni au résumé ;
- tableau de bord `/collecte` : compteur local réel des dépôts en attente (`PENDING_SYNC` et `SYNC_ERROR` via IndexedDB), lien vers le suivi, liens profonds vers l'historique avec `type=DEPOSIT`, dates et montants formatés (`Africa/Lome`, FCFA) ;
- helpers dates/heures `Africa/Lome` et montants dans `frontend/src/lib/format.ts` ;
- pages agent en vue unique : depot et retrait (etape 1 epargnant puis etape 2 compte/montant empilees, plus de colonnes), epargnants, comptes et historique (liste OU detail avec « Retour a la liste ») ; le justificatif reste imprimable depuis le detail ;
- aucune modification de `schema.prisma`, aucune migration, aucune suppression de données, aucune modification de transaction confirmée ni de solde hors services financiers existants.

### 10.14 Tableau de bord et supervision financiere responsable (etape 1)

Operationnel (etape 1 ; les livraisons suivantes sont decrites en §10.15 a §10.19) :

- fichiers crees ou modifies : `backend/src/services/institutionSupervisionService.ts` (cree), `backend/src/routes/institutionSupervisionRoutes.ts` (cree), `backend/src/app.ts` (montage du routeur), `backend/src/services/institutionSupervisionService.test.ts` (cree puis enrichie), `backend/src/routes/institutionSupervisionRoutesAccess.test.ts` (cree puis enrichie), `frontend/src/app/institution/page.tsx` (reecrit), `frontend/src/app/institution/supervision/page.tsx` (cree), `frontend/src/components/layout/AppShell.tsx` (entree de menu et titre), `AGENT_STATUS.md` (mis a jour) ; aucun autre fichier applicatif, `schema.prisma` ou dependance n'a ete modifie ;
- backend : `backend/src/services/institutionSupervisionService.ts` (service de lecture) et `backend/src/routes/institutionSupervisionRoutes.ts` (routes), montes dans `backend/src/app.ts` sous `/api/institution` avant `institutionRouter` sans modifier `/api/institution/me` ;
- endpoints `GET /api/institution/dashboard?dateFrom=&dateTo=`, `GET /api/institution/operations?search=&agentId=&agenceId=&type=&status=&dateFrom=&dateTo=&page=&limit=`, `GET /api/institution/operations/:id`, `GET /api/institution/supervision/agents?search=&page=&limit=`, `GET /api/institution/supervision/agencies?search=&page=&limit=` ;
- securite : `requireSession` + `requireRole("RESPONSABLE_IMF")`, `institutionId` deduit uniquement de la session, tout parametre `institutionId` fourni par le client refuse en `400`, appartenance de l'agent et de l'agence filtres verifiee avant requete (`404` sinon), operation d'une autre institution ou inconnue retournee en `404` ;
- tableau de bord : profil de l'institution, compteurs actifs / total des agences, agents, epargnants, comptes d'epargne et produits d'epargne, activite du jour (`Africa/Lome`), indicateurs financiers sur une periode selectionnable (par defaut aujourd'hui) et 8 dernieres operations avec statut, agent, agence, epargnant, compte et produit ;
- supervision : recherche sur reference, numero de compte, nom/prenom ou code client de l'epargnant ; filtres agent, agence, type (`DEPOSIT`/`WITHDRAWAL`), statut (`CONFIRMED`/`REJECTED`), periode `dateFrom`/`dateTo` en jours civils `Africa/Lome` (periode semi-ouverte) ; pagination serveur plafonnee a 100 ; tri `operationDate desc, id desc` ; resume financier calcule sur tous les resultats filtres, toutes pages confondues ;
- calculs : `Prisma.Decimal` via `groupBy` et reutilisation de `summarizeAgentOperations` ; seules les transactions `CONFIRMED` alimentent depots, retraits et net, les `REJECTED` sont comptees separement et jamais incluses dans les montants ; montants serialises en chaines a deux decimales ; detail complet avec soldes avant/apres et institution pour le justificatif ;
- frontend : `frontend/src/app/institution/page.tsx` reecrit sur `/api/institution/dashboard` ; creation de `frontend/src/app/institution/supervision/page.tsx` (resume, filtres, pagination serveur, detail, lien profond `?id=`, justificatif via `TransactionReceipt` existant, impression isolee pour les transactions confirmees uniquement, defilement automatique vers le detail sur mobile) ; les filtres agent et agence utilisent des recherches serveur debouees (250 ms) et le chargement progressif via `GET /api/institution/supervision/agents` et `GET /api/institution/supervision/agencies`, avec bouton « Charger plus » ; entree « Supervision financiere » et titre de page ajoutes dans `frontend/src/components/layout/AppShell.tsx` ;
- lecture seule : aucune ecriture, aucune modification de transaction confirmee ni de solde, aucun workflow de rejet/annulation/litige, aucune route agent modifiee, aucune modification de `schema.prisma`, aucune migration, aucune nouvelle dependance, aucune suppression de donnees.

### 10.15 Performances individuelles des agents

Operationnel :

- endpoint `GET /api/institution/performance/agents?search=&agentId=&agenceId=&dateFrom=&dateTo=&page=&limit=` (`backend/src/services/agentPerformanceService.ts`, `backend/src/routes/institutionSupervisionRoutes.ts`), `requireSession` + `requireRole("RESPONSABLE_IMF")`, `institutionId` deduit de la session et refuse s'il est fourni par le client ;
- periode par defaut : jour courant `Africa/Lome`, periode semi-ouverte, dates invalides ou inversees en `400` ;
- par agent : nombre et volume de depots confirmes, nombre et volume de retraits confirmes, net, nombre d'operations rejetees (hors montants), operations confirmees, jours actifs distincts, derniere activite ;
- resume global sur tous les agents correspondant aux filtres (pas seulement la page) et nombre d'agents actifs sur la periode ;
- pagination serveur 20 par defaut, `limit` plafonne a 100 comme garde technique de taille de requete (pas un plafond metier) ;
- filtres recherche (matricule/prenom/nom), agent et agence verifies comme appartenant a l'institution (`404` sinon) ;
- calculs `Prisma.Decimal` via `groupBy`, seules les `CONFIRMED` alimentent les montants ;
- page `/institution/performances` : filtres agent/agence recherchables et charges progressivement (endpoints de supervision), periode, resume, tableau desktop et cartes mobile, pagination, etats de chargement/erreur/vide, bouton « Reessayer ».

### 10.16 Journal d'audit

Operationnel :

- les actions sensibles etaient deja journalisees par les services existants (`AGENCY_CREATED/UPDATED`, `AGENT_CREATED/UPDATED`, `SAVER_CREATED/UPDATED`, `PRODUCT_CREATED/UPDATED`, `SAVINGS_ACCOUNT_CREATED`, `DEPOSIT_CONFIRMED`, `WITHDRAWAL_CONFIRMED`, `INSTITUTION_ACTIVATED/SUSPENDED`, `REGISTRATION_APPROVED/REJECTED`) ;
- nouvel endpoint en lecture seule `GET /api/institution/audit?action=&entity=&actorId=&search=&dateFrom=&dateTo=&page=&limit=` (`backend/src/services/institutionAuditService.ts`), `RESPONSABLE_IMF`, filtre strict par `institutionId` de session ;
- reponse `{ items, actions, pagination }` : action, entite, identifiant de l'entite, details JSON, date, acteur (nom/e-mail) ; actions disponibles pour alimenter le filtre ;
- recherche sur action, entite, identifiant et acteur ; periode `Africa/Lome` ; pagination 20 par defaut, `limit` plafonne a 100 ; tri `createdAt desc, id desc` ;
- page `/institution/audit` : filtres action/entite/recherche/periode, tableau desktop et fuseau mobile (`details`), pagination, etats vide/erreur/chargement, bouton « Reessayer » ;
- lecture seule : aucune modification possible depuis cet ecran, aucune donnee supprimee.

### 10.17 Rapprochement des operations

Operationnel :

- endpoint `GET /api/institution/reconciliation?search=&signal=&status=&page=&limit=` (`backend/src/services/institutionReconciliationService.ts`), `RESPONSABLE_IMF`, isolation par session ;
- compare pour chaque compte le solde officiel (`CompteEpargne.balance`) au solde reconstitue a partir des transactions `CONFIRMED` (depots - retraits) ;
- signaux neutres de verification : `ECART` (difference non nulle), `SANS_AGENT` (transaction confirmee sans agent), `REJETEE` (operations rejetees) ; aucun libelle ni texte accusatoire de fraude, aucun agent designe automatiquement ;
- resume : comptes examines, comptes a verifier, ecarts de solde, operations sans agent, operations rejetees ;
- filtres recherche (compte/epargnant/produit), signal et statut de compte, pagination 20 par defaut, `limit` plafonne a 100, parametres invalides en `400` ;
- page `/institution/rapprochement` : filtres, resume, tableau desktop et cartes mobile, pagination, etats vide/erreur/chargement, bouton « Reessayer » ;
- strictement en lecture seule : aucune modification de solde, de transaction ni de donnee.

### 10.18 Parametrage de l'institution et identite visuelle

Operationnel :

- page `/institution/informations` : consultation du profil, des contacts, du responsable et des membres, et edition de l'identite visuelle ;
- paramètres par institution : logo (PNG/JPEG/WebP/GIF, 1,5 Mo maximum cote client), nom commercial, couleur principale, couleur secondaire, accents, fond de l'interface ;
- apercu en direct des changements avant enregistrement ; bouton « Annuler les modifications » ; bouton « Restaurer les parametres par defaut » avec confirmation ;
- endpoints `GET /api/institution/branding` (toute session), `PATCH /api/institution/branding` et `POST /api/institution/branding/reset` (`RESPONSABLE_IMF` uniquement), `institutionId` toujours deduit de la session et refuse s'il est fourni ; validation stricte des couleurs `#RRGGBB`, du nom commercial (1-100 caracteres) et du logo (data URL image ou URL http(s)) ;
- mise a jour et restauration journalisees (`INSTITUTION_BRANDING_UPDATED`, `INSTITUTION_BRANDING_RESET`) sans stocker l'image dans le journal ;
- application dynamique : `frontend/src/lib/branding.ts` derive `--brand`, `--brand-dark`, `--brand-mid`, `--brand-soft`, `--brand-tint`, `--accent`, `--canvas` et `meta theme-color` ; `BrandingApplier` charge le branding dans les layouts `/institution`, `/collecte` et `/espace` ; logo et nom commercial affiches dans la barre laterale, dans l'en-tete superieur (le logo remplace l'initiale de l'avatar, repli sur l'initiale sans logo) et dans l'espace epargnant ;
- isolation : chaque institution ne lit et ne modifie que sa propre configuration (test unitaire sur deux institutions et verifications API reelles).

### 10.19 Pagination des listes de gestion responsable

Operationnel :

- les pages `/institution/agences`, `/institution/agents`, `/institution/epargnants`, `/institution/produits` et `/institution/comptes` utilisent desormais la pagination serveur deja exposee par leurs routes (`page`, `limit=20`) avec boutons Precedent/Suivant, compteur `total` et conservation des filtres ;
- plus aucun acces limite a la premiere page : le `limit` de 100 reste une garde technique de taille de requete, pas un plafond metier ;
- verifications navigateur desktop des 5 pages et mobile de la page agences.

### 10.20 Espace Super Administrateur restreint a la plateforme

Operationnel :

- perimetre : le SUPER_ADMIN gere uniquement les demandes d'inscription et les institutions ; il n'a plus acces aux donnees internes des IMF (agences, agents, epargnants, produits, comptes, soldes, transactions, performances, audit interne, branding) ;
- backend : suppression des routeurs admin `/api/agencies`, `/api/agents`, `/api/epargnants`, `/api/produits`, `/api/comptes` (et de leurs fonctions de liste globales) ; les routes institutionnelles et agent correspondantes sont conservees ;
- frontend : suppression des pages `/administration/agences`, `/agents`, `/epargnants`, `/produits` et `/comptes` ; menu admin reduit a Tableau de bord, Institutions et Demandes d'inscription ; les anciennes URL renvoient la page 404 de Next.js ;
- tableau de bord `/administration` reecrit : institutions totales, actives, suspendues, demandes en attente (plus demandes approuvees/rejetees), 5 dernieres demandes, 5 dernieres institutions, liens rapides ; aucune statistique d'agence, d'agent, d'epargnant, de compte ou d'operation financiere ;
- institutions : liste paginee (20 par requete, sans plafond metier), recherche et filtre de statut ; fiche limitee aux informations administratives (nom, sigle, nom commercial, logo, coordonnees, responsable de l'inscription, dates, statut, historique de statut de la plateforme) ; aucune liste de membres, d'agents, d'agences, de comptes ou de transactions ;
- demandes d'inscription : workflow existant conserve (liste paginee, filtres, detail, approbation, rejet motive) ; une demande rejetee ne peut jamais etre approuvee (`409`) et ne cree aucune institution ;
- actions institutions : consultation, suspension avec motif obligatoire, reactivation ; aucune suppression physique implementee (voir §17) ;
- confidentialite backend : `GET /api/institution/branding` exige desormais un role institutionnel (`RESPONSABLE_IMF`, `AGENT_COLLECTEUR` ou `EPARGNANT`) et `requireRole` accepte une liste ; les reponses admin des institutions et des demandes sont limitees a des champs explicites (jamais les couleurs de branding) ;
- parametres de la plateforme : aucune rubrique dediee n'existe encore ; le SUPER_ADMIN n'a en aucun cas acces aux parametres de branding prives des IMF.

### 10.21 Espace Epargnant (consultation securisee)

Operationnel :

- migrations `20261221103405_saver_pin_access` (colonnes PIN) puis `20261221125930_saver_common_auth` (`User.mustChangePassword`, unicite globale de `Epargnant.clientCode`) ; les colonnes PIN restent en base mais sont obsoletes et ne servent plus a l'authentification ;
- creation d'un epargnant par le Responsable (ou l'agent) : profil + reference `EPG-000001` generee cote backend (maximum existant + 1, transaction, reprise sur collision d'unicite) + `User` avec e-mail technique en `.invalid` + adhésion `EPARGNANT` + lien `Epargnant.userId`, le tout dans une transaction unique ; mot de passe temporaire robuste (generateur cryptographique) hache Argon2id, affiche une seule fois avec copie, jamais journalise ;
- l'acces est actif immediatement ; `mustChangePassword = true` impose son remplacement a la premiere connexion ; aucune etape separee d'activation ;
- l'e-mail technique n'est jamais expose dans l'interface epargnant (`/auth/me` renvoie `email: null` pour un epargnant) ;
- connexion commune `POST /api/auth/login` : e-mail pour le personnel, reference client (globalement unique) pour l'epargnant ; utilisateur, role et institution deduits de la base ; messages generiques et verrouillage 5 echecs/15 minutes existants conserves ;
- middleware `requireSaverAccess` : profil retrouvé uniquement via `session.userId` → `Epargnant.userId`, filtre `institutionId` de session, rôle `EPARGNANT` vérifié dans cette institution, statuts vérifiés ; si `mustChangePassword`, seules `/espace/me` et `/espace/password` sont accessibles (`403` sur le reste) ;
- API de consultation `/api/espace` : `me`, `dashboard` (solde total des comptes actifs en `Prisma.Decimal`, comptes actifs, produits, 5 comptes, 6 dernières opérations confirmées), `comptes` (pagination 20, `limit` plafonne a 100 comme garde technique), `operations` (filtres recherche/type/statut/période `Africa/Lome`, pagination, resume `CONFIRMED` uniquement avec rejetées comptées séparément), `operations/:id` (vérifie l'appartenance a l'épargnant et a l'institution, `404` sinon), `profil` et `profil` en `PUT` (seuls téléphone, ville et adresse sont modifiables ; institution, identité, statut, solde et transactions jamais modifiables), `password` (ancien mot de passe vérifié, nouveau mot de passe d'au moins 8 caractères avec lettres et chiffres, confirmation, hash Argon2id, `mustChangePassword = false`, révocation des autres sessions) ;
- refus de tout `institutionId`, `saverId`, `epargnantId` ou `userId` transmis par le client (`400`) ;
- lecture seule : aucune route de l'espace Épargnant n'écrit dans `Transaction` ou `CompteEpargne.balance` ;
- frontend : connexion via le formulaire commun `/connexion`, shell dédié responsive (sidebar desktop, navigation basse mobile, branding IMF), tableau de bord, comptes, historique filtrable, détail d'opération avec justificatif `TransactionReceipt` imprimable (uniquement si `CONFIRMED`), profil et changement de mot de passe, écran bloquant de première connexion ;
- gestion de l'acces par le Responsable : `GET /institution/epargnants/:id/access`, `POST .../access/suspend|reactivate|block|reset-password` ; suspension et blocage mettent a jour `User.status` (statut d'acces distinct du statut du profil `Epargnant`), revoquent les sessions et sont audites (`SAVER_ACCESS_SUSPENDED`, `SAVER_ACCESS_REACTIVATED`, `SAVER_ACCESS_BLOCKED`, `SAVER_PASSWORD_RESET`) sans secret ;
- `PrismaClient` configuré avec `omit: { epargnant: { pinHash: true } }` : le hash ne sort jamais par défaut et exige un select explicite.

### 10.22 Jeu de donnees de demonstration local

Operationnel :

- script `backend/src/populate-demo.ts`, commande `npm run demo:populate` (execution via `tsx` deja present, aucune dependance ajoutee) ;
- garde-fous : `NODE_ENV` doit valoir `development`, verification de `DATABASE_URL` (hote local uniquement, base `kollekt_db`) puis de l'hote réellement resolu par PostgreSQL (`current_database()`, `inet_server_addr()`), affichage de la cible, confirmation explicite (`--yes` en non interactif), aucune suppression ni reinitialisation ;
- trois IMF entierement fictives : Kpessi Finance (`kpessi-finance`), Avenir Solidaire (`avenir-solidaire`), Sika Proximite (`sika-proximite`), creees via le workflow reel `createRegistration` + `approveRegistration` (Super Admin existant, aucun second Super Admin cree) ;
- responsables IMF crees en Prisma direct (aucun service dedie n'existe), avec Argon2id, role `RESPONSABLE_IMF`, adhésion, `mustChangePassword = false` et e-mail technique `.invalid` ;
- agences, agents, produits, epargnants, comptes, depots et retraits crees via les services metier existants ; les epargnants passent par `createSaver` (reference `EPG-...`, `User`, role `EPARGNANT`, mot de passe temporaire, `mustChangePassword = true`) ;
- effectifs reels : 3 institutions actives, 3 responsables, 9 agences, 15 agents, 11 produits, 30 epargnants, 45 comptes d'epargne, 112 depots et 15 retraits confirmes ;
- idempotence : reutilisation par slug, code d'agence, matricule, code produit, telephone et cle d'idempotence `demo-<slug>-<compte>-dep|ret-NNN` ; une seconde execution ne cree rien (0 creation) et laisse compteurs, soldes et sommes des transactions strictement identiques ;
- `comptes_test.txt` a la racine contient les identifiants de demonstration ; il est ignore par le nouveau `.gitignore` racine (regle verifiee avec `git check-ignore` dans un depot temporaire, le projet n'etant pas lui-meme un depot Git) ; en cas de reexecution, le fichier est complete sans jamais remplacer les mots de passe existants ;
- limites : les operations sont datees du jour d'execution (les services ne permettent pas de simuler des dates historiques) ; aucune transaction `REJECTED` ni depot hors ligne n'est cree ; le mot de passe d'un epargnant de demonstration a ete change lors du test de premiere connexion.

## 11. GESTION FINANCIERE ET IDEMPOTENCE

Règles impératives :

- le solde officiel est `CompteEpargne.balance` ;
- le frontend ne modifie jamais directement ce champ ;
- `Transaction.balanceBefore` et `Transaction.balanceAfter` sont conservés ;
- depot et retrait sont enregistrés avec `TransactionType.DEPOSIT` ou `WITHDRAWAL` ;
- chaque opération confirme transaction et solde dans une transaction Prisma atomique ;
- `idempotencyKey` est unique par institution ;
- une répétition renvoie l'opération existante uniquement si institution, agent, type, compte, montant et statut `CONFIRMED` correspondent exactement ; en cas de divergence, la requête est refusée explicitement en `409` sans créer ni modifier d'opération (`backend/src/services/transactionIdempotency.ts`) ;
- une transaction confirmée ne doit pas être modifiée ou supprimée directement ;
- les corrections futures exigent une contre-écriture ou annulation financiere autorisee ;
- aucune opération retrait hors ligne n'est autorisée ;
- les dépôts hors ligne ne sont jamais présentés comme confirmés avant synchronisation.

## 12. INTERFACE ET RESPONSIVE

Le frontend utilise un shell SaaS reutilisable avec :

- sidebar blanche professionnelle ;
- navigation directe sans sous-menus déroulants ;
- barre supérieure ;
- indicateurs actifs ;
- profil connecté ;
- menu mobile ;
- sidebar rétractable ;
- pages cartes/tableaux adaptés au mobile ;
- vues de gestion en une seule colonne : une liste OU un détail/une fiche, jamais les deux côte à côte ; le détail et le formulaire remplacent la liste avec un bouton « Retour à la liste » (règle à conserver pour tous les futurs espaces, y compris Épargnant) ;
- états chargement, erreur et liste vide ;
- confirmations avant actions financières ou sensibles ;
- preuves de dépôt/retrait imprimables (justificatif commun, impression isolée, imprimable seulement si `CONFIRMED`) ;
- dates et heures affichées dans le fuseau `Africa/Lome`.

Le shell agent inclut :

- Espace collecte ;
- Nouveau depot ;
- Effectuer un retrait ;
- Epargnants ;
- Comptes d'epargne ;
- Historique ;
- Clôture journalière.

Le shell responsable IMF inclut desormais :

- Tableau de bord ;
- Supervision financière ;
- Informations generales ;
- Agences ;
- Agents collecteurs ;
- Epargnants ;
- Produits d'epargne ;
- Comptes d'epargne.

## 13. COMPTES DE TEST DU DEVELOPPEMENT UNIQUEMENT

Ces comptes sont réservés aux environnements de développement/test.
Ne jamais les utiliser ou les créer en production.

Administrateur :

- email : `admin@kollekt.test`
- mot de passe : `AdminKollekt2026!`
- role : `SUPER_ADMIN`
- redirection : `/administration`

Responsable IMF :

- email : `responsable@institution-test.tg`
- mot de passe : `ResponsableKollekt2026!`
- role : `RESPONSABLE_IMF`
- institution : `Institution Test KOLLEKT`
- redirection : `/institution`

Agent :

- email : `agent@kollekt.test`
- mot de passe : `AgentKollekt2026!`
- nom : Test
- prénom : Agent
- role : `AGENT_COLLECTEUR`
- matricule : `AGT-TEST-001`
- agence : `Agence Test KOLLEKT`
- institution : `Institution Test KOLLEKT`
- redirection : `/collecte`

Epargnant (developpement uniquement) :

- `EP_DEPOT_TEST` (« Depot Test ») : epargnant historique avec 1 compte et 3 operations ; acces numerique gere par le Responsable ;
- `EPG-000001` (« Awa Test Espace », telephone `92000001`, ville Lome, Institution Test KOLLEKT) : compte cree par le parcours metier reel le 21/12/2026, statut ACTIF, role `EPARGNANT`, adhésion a l'institution ;
- mot de passe temporaire courant de `EPG-000001` : `g39wQ-6vTZsivn4c` (a changer a la premiere connexion ; valable jusqu'a utilisation ; jamais reutilise en production) ;
- les mots de passe sont haches avec Argon2id et jamais stockes en clair ; un mot de passe temporaire n'est affiche qu'une seule fois.

Le seed est idempotent et interdit en production.

## 14. COMMANDES UTILES

Depuis `backend/` :

```powershell
npm install
npm run dev
npm run build
npm run test
npm run seed
npx prisma validate
npx prisma migrate status
npx prisma migrate deploy
npx prisma generate
```

Depuis `frontend/` :

```powershell
npm install
npm run dev
npm run lint
npm run build
npm run start
```

API locale : `http://localhost:5000/api`
Frontend local : `http://localhost:3000`
Health API : `GET http://localhost:5000/api/health`

## 15. VALIDATIONS REALISEMENT EXECUTEES

Les validations suivantes ont ete réellement exécutées lors du développement :

- backend `npm run build` réussi (dernière exécution après branding, rapprochement, audit, performances et pagination) ;
- backend `npm run test` réussi avec 73 tests, 0 échec, dont 19 tests dédiés à l'espace Épargnant (3 création/référence, 6 accès, 4 mot de passe, 5 consultation, 1 contrôle d'accès HTTP) ;
- frontend `npm run lint` réussi (aucune erreur) ;
- frontend `npm run build` réussi (routes `/institution`, `/institution/supervision`, `/institution/performances`, `/institution/audit`, `/institution/rapprochement`, `/espace`, `/espace/connexion`, `/espace/comptes`, `/espace/historique`, `/espace/historique/[id]` et `/espace/profil` compilées) ;
- tests service supervision (`institutionSupervisionService.test.ts`) : agrégations `Prisma.Decimal` (0,10 + 0,20 + 0,05, net négatif), exclusion des `REJECTED` des montants, compteurs actifs/total, activité du jour et période `Africa/Lome` semi-ouverte, dates invalides et période inversée en `400`, filtres recherche référence/compte/épargnant/code client, agent, agence, type, statut, période, pagination avec résumé sur tous les résultats filtrés, taille de page plafonnée à 100, isolation inter-institution en fake DB, `404` pour agent/agence/opération d'une autre institution ou inconnue ; options supervision : accessibilité au-delà de 100 premiers avec 250 agents et 150 agences, recherche serveur (matricule/nom/téléphone/agence pour agents ; nom/code/ville pour agences), isolation par institution et rejets de paramètres ;
- contrôle d'accès HTTP (`institutionSupervisionRoutesAccess.test.ts`) : les 5 routes répondent `401` sans session dès le démarrage ; vérification API réelle complémentaire : `403` pour un agent et un administrateur, `401` sans session, `200` avec le responsable, `400` pour paramètre `institutionId` fourni ; vérification API réelle des options supervision : 6 contrôles réussis (liste pagineée et recherches agent/agence, rejets de paramètres) ;
- vérification API réelle (40 contrôles réussis) : tableau de bord (compteurs 1/1, 3 dernières opérations avec agent/épargnant/compte, période 18/12/2026 = 2 dépôts 3 250,00 / 1 retrait 500,00 / net 2 750,00, jour 19/12 vide) ; supervision (résumé global 3 250,00 / 500,00 / 2 750,00, filtres type/search/agent/agence/période, pagination `limit=1` avec résumé identique sur pages 1 et 2, détail complet) ; `400` pour type, statut, date, période inversée, pagination et paramètre `institutionId` fourni par le client ; `404` pour agent/agence hors institution et détail inconnu ; `/api/institution/me` toujours `200` ; routes agent `/api/collecte/operations` et `/api/collecte/cloture-journaliere` toujours `200` pour l'agent et `403` pour le responsable ;
- vérification navigateur réelle (Chrome headless, desktop 1280 px et mobile 390 px, 31 contrôles réussis, captures inspectées) : `/institution` (menu, 5 compteurs actifs/total, activité du jour, période 18/12/2026, 3 dernières opérations avec liens profonds, menu mobile, absence de débordement horizontal) ; `/institution/supervision` (résumé, filtres type `WITHDRAWAL` → net -500,00, réinitialisation, recherche `DEP-0000000001` → 2 500,00, statut `REJECTED` → état vide et résumé à zéro, détail et justificatif complet, impression isolée du seul justificatif) ; mobile (navigation par menu, détail par clic, lien profond `?id=`, contrôles tactiles ≥ 40 px, absence de débordement horizontal) ;
- isolation inter-institution : validée par le test unitaire avec deux institutions distinctes en fake DB et par les `404` réels sur agent/agence inconnus et opération inconnue ; la base de développement ne contenant qu'une seule institution, aucun test API réel avec une seconde institution réelle n'a été exécuté ;
- tests performances agents (`agentPerformanceService.test.ts`) : 150 agents et volumes en `Decimal`, periode `Africa/Lome`, rejetes comptes separement, jour actif, acces aux pages au-dela de 100, recherche, plafond de page 100, isolation inter-institution, filtres agent/agence, `404` hors institution et `400` sur dates/pagination invalides ;
- tests journal d'audit (`institutionAuditService.test.ts`) : 150 evenements, acces au-dela de 100, tri recent, liste des actions, filtres action/entite/acteur/recherche/periode, isolation inter-institution, `400` sur dates inversees/invalides et pagination invalide ;
- tests rapprochement (`institutionReconciliationService.test.ts`) : ecart de solde, transaction confirmee sans agent et rejet comme signaux neutres, filtres par signal, pagination au-dela de 100, plafond de page 100, recherche, isolation inter-institution, `400` sur signal/statut/page invalides ;
- tests branding (`institutionBrandingService.test.ts`) : lecture des valeurs par defaut et du nom affiche, mise a jour validee et journalisee sans stocker l'image, restauration, isolation entre deux institutions, `400` sur couleur/nom/logo invalides, `404` sur institution inconnue ;
- verification API reelle performances agents (10 controles) : `401` sans session, `403` agent et administrateur, `200` responsable avec depots 3 250,00 / retraits 500,00 / net 2 750,00, periode vide, `400` dates/page/`institutionId` client, `404` agent hors institution ;
- verification API reelle journal d'audit (11 controles) : `401`, `403`, `200` responsable avec actions et acteurs, filtre action, recherche acteur, periode, etat vide, `400` page/date/`institutionId` client ;
- verification API reelle rapprochement (10 controles) : `401`, `403`, `200` responsable avec soldes officiel et reconstitue identiques (2 750,00) et zero faux positif, filtre `ECART` vide, recherche, etat vide, `400` signal/statut/`institutionId` client ;
- verification API reelle branding (13 controles) : `401` sans session, lecture `200` pour l'agent, ecriture `403` pour agent et administrateur, `200` responsable, persistance, `400` couleur invalide et `institutionId` client, mise a jour journalisee, restauration des valeurs par defaut et journalisee ;
- verification navigateur branding (11 controles, desktop et mobile) : formulaire complet (4 couleurs, logo, nom commercial), apercu en direct de la couleur et du nom, enregistrement, theme persistant sur une autre page responsable, theme applique dans l'espace agent, restauration, absence de debordement mobile ;
- verification navigateur du logo d'en-tete (3 controles) : le logo de l'institution remplace l'initiale de l'avatar en haut a droite (desktop, right=1248/1280 ; mobile, right=374/390 sans debordement) ; le branding personnalise de l'institution est sauvegarde puis restaure a l'identique apres le test ;
- verification navigateur performances (6 controles) : titre/menu/filtres, periode 18/12/2026 avec resume 3 250,00 / 500,00 / 2 750,00, recherche serveur agent, reinitialisation, mobile sans debordement ;
- verification navigateur journal d'audit (6 controles) : lignes et actions reelles, filtre action, reinitialisation, mobile avec details depliables ;
- verification navigateur rapprochement (6 controles) : compte `CPT-00000001` avec soldes 2 750,00 / 2 750,00 et signal « Aucun », mention explicite de non-accusation, filtre `ECART` vide sans faux positif, reinitialisation, mobile ;
- verification navigateur pagination et vues de gestion (16 controles) : les 5 pages affichent leur pagination (page 1 / 1) et aucun debordement desktop ; pour chacune, le clic sur une ligne ouvre une vue detail unique (liste masquee, bouton « Retour a la liste ») puis le retour restaure la liste ; page agences mobile sans debordement ; captures inspectees (liste mobile, fiche agence desktop) ;
- verification navigateur de l'espace Super Administrateur apres passage en une colonne : les 7 controles reussissent (liste avec pagination, fiche unique avec retour, demandes, 404, mobile) ;
- verification navigateur responsive des trois espaces (44 controles) : les 21 routes des espaces Responsable IMF (11), Super Admin (3) et Agent collecteur (7) sont chargees a 1280 px et 390 px ; aucun debordement horizontal de page, aucun texte brut `undefined`/`[object Object]`, aucun ecran bloque en verification de session, controles tactiles d'au moins 40 px ; historique agent : vue detail unique, retour, impression isolee du justificatif verifiee en emulation print ;
- corrections issues de cette verification : tableau du journal d'audit resserre (`max-w-[380px]`, cesure des details), boutons de pagination et de relance de l'historique agent portes a 40 px de hauteur ;
- verification navigateur de non-regression de l'espace responsable : les 31 controles existants (dashboard, supervision, detail, justificatif, impression, mobile) reussissent apres l'ensemble des changements ;
- verification API reelle de l'espace Super Administrateur (37 controles) : `404` sur les anciens routeurs `/api/agencies`, `/api/agents`, `/api/epargnants`, `/api/produits`, `/api/comptes` ; `403` sur 10 routes internes institution/agent/collecte et sur `/institution/branding` ; `200` sur les institutions, la fiche institution (sans membres, agents, agences, comptes, transactions ; audit limite aux actions de plateforme) et les demandes ; `RESPONSABLE_IMF` conserve 6 routes internes et se voit refuser `/api/institutions` ; `AGENT_COLLECTEUR` conserve `/collecte/operations` et le branding ; workflow reel sur demandes temporaires clairement identifiees (`ZZ Test ...`) : rejet avec motif puis refus d'approbation `409` sans institution creee, approbation creant une institution active, suspension puis reactivation, institution temporaire laissee suspendue ;
- verification navigateur de l'espace Super Administrateur (8 controles, desktop 1280 px et mobile 390 px) : menu admin a 3 entrees, tableau de bord sans indicateurs internes IMF, fiche institution limitee aux informations administratives, demandes avec filtres et pagination, ancienne URL `/administration/agences` en 404, mobile sans debordement horizontal apres correction (`min-w-0` sur les panneaux) ;
- migration `20261220200327_institution_branding` creee et appliquee apres approbation explicite de l'utilisateur ; `npx prisma migrate status` a jour ; client Prisma regenere ;
- migration `20261221103405_saver_pin_access` creee et appliquee apres approbation explicite de l'utilisateur ; comptage avant/apres identique (1 epargnant, 1 compte, 3 transactions, 3 institutions, 3 utilisateurs, 2 roles, 2 adhésions) ; 5 migrations a jour ; client Prisma regenere ;
- tests espace epargnant : creation (suite `EPG-` deterministe, reference non fournie par le client, champs obligatoires) ; acces (etat, suspension/blocage/reactivation avec revocation, audit sans secret, `404` inter-institution, `409` sans compte) ; mot de passe (validation, ancien mot de passe faux `401`, revocation des autres sessions, audit sans secret, autre institution `404`) ; consultation (soldes `Decimal`, resume `CONFIRMED`/rejetees, isolation epargnants et institutions, pagination 150 comptes, profil limite aux champs autorises) ; 9 routes protegees en `401` et login vide en `400` ;
- verification API reelle de l'authentification commune et de l'espace Epargnant (34 contrôles) : connexion e-mail des 3 acteurs existants avec leurs redirections ; creation atomique d'un epargnant (reference `EPG-000001`, mot de passe temporaire de 16 caracteres, aucun hash expose) ; mauvais mot de passe generique ; connexion par reference client ; changement obligatoire bloque avant (`403`) ; changement refuse avec un faux mot de passe actuel (`401`) puis reussi ; nouvelle connexion ; e-mail technique masque ; comptes/historique/profil ; `saverId` client refuse ; suspension (session revoquee, connexion refusee), reactivation, blocage, reinitialisation (nouveau temporaire, changement impose), changement final et connexion finale ; isolation (`404` sur un epargnant inconnu et une operation d'autrui) ; espace refuse a l'agent, au responsable et au super admin ; un second passage a volontairement rencontre le verrouillage `429` apres tentatives repetees, comportement attendu ;
- verification navigateur de l'espace Epargnant via la connexion commune (16 contrôles, desktop 1280 px et mobile 390 px) : formulaire commun a 2 champs, changement obligatoire du mot de passe, tableau de bord complet avec branding IMF (couleur réelle, logo, nom commercial), aucun débordement, comptes, historique avec résumé et statuts, filtre retrait, justificatif cohérent, impression isolée du justificatif (navigation masquée), profil et formulaire de mot de passe sans hash, navigation basse mobile, déconnexion et page de connexion mobile sans débordement ;
- peuplement de demonstration : deux executions reelles du script sur la base locale ; la premiere cree 3 institutions, 3 responsables, 9 agences, 15 agents, 11 produits, 30 epargnants, 45 comptes, 112 depots et 15 retraits ; la seconde ne cree rien et un instantane base avant/apres est identique (6 institutions, 53 utilisateurs, 12 roles, 52 adhésions, 10 agences, 16 agents, 12 produits, 32 epargnants, 46 comptes, 130 transactions, solde total 276 750, depots 284 750, retraits 8 000) ;
- verification API reelle du jeu de demonstration (31 controles) : connexion des 3 responsables (`/institution`, sans changement obligatoire), d'un agent par IMF (`/collecte`, sans changement obligatoire) et d'un epargnant par IMF (reference client, `/espace`, changement obligatoire puis `403` sur le dashboard), changement obligatoire effectue sur un epargnant puis nouvelle connexion et dashboard `200` ; isolation (Responsable A ne voit pas l'epargnant de B, `404` pour gerer son acces, un epargnant ne lit pas l'operation d'une autre IMF, `saverId` refuse en `400`) ; rapprochement sans ecart et tableaux de bord coherents (3 agences, 5 agents, 10 epargnants, 15 comptes) pour les 3 IMF ;
- non-regression du jeu de demonstration : 73 tests backend, build backend, lint et build frontend, 31 controles navigateur Responsable, 8 controles navigateur Super Admin et 44 controles responsive des trois autres espaces, tous reussis ;
- tests lecture unifiée (`agentOperationsService.test.ts`) : période `Africa/Lome` semi-ouverte, recherche référence/compte, filtres type/statut, pagination globale dépôts+retraits, résumé portant sur tous les résultats filtrés (pas seulement la page), montants `Decimal`, isolation agent/institution, rejet des filtres/paramètres invalides ;
- tests idempotence durcie (`transactionIdempotency.test.ts`) : clé identique acceptée seulement si toutes les informations correspondent, refus si divergence ;
- contrôle d'accès (`agentRoutesAccess.test.ts`) : `/api/collecte/operations` exige une session et le rôle `AGENT_COLLECTEUR` ;
- vérification API réelle : `GET /api/collecte/operations` répond `401` sans session, `200` avec session agent et renvoie `{ items, summary, pagination }` ; filtres `type=DEPOSIT&status=CONFIRMED` cohérents ; date invalide rejetée en `400` ; endpoints historiques `/collecte/depots` et `/collecte/retraits` toujours `200` ; détail renvoie institution, agent, statut et soldes avant/après ;
- vérification API idempotence réelle : même clé + mêmes données renvoie la transaction existante sans doublon ; même clé avec montant ou type différent refusée en `409` sans nouvelle opération ni changement des totaux ;
- vérification navigateur réelle (Chrome headless, mobile 390 px) de `/collecte/historique` : résumé filtré, filtres type + réinitialisation, pagination, lien profond détail retrait, justificatif complet sans entités brutes échappées, section « Suivi des dépôts hors ligne » distincte avec les 4 statuts locaux, relance ciblée `SYNC_ERROR`, bilan de synchronisation, lien « Voir la transaction serveur », synchronisation globale et conservation des enregistrements IndexedDB ;
- vérification navigateur réelle de `/collecte` : compteur local réel des dépôts en attente, lien vers le suivi, liens profonds avec `type=DEPOSIT`, résumé serveur inchangé ;
- vérification impression (émulation média print) du justificatif depuis l'historique : navigation masquée, liste et filtres masqués, justificatif seul visible ;
- `npx prisma migrate status` : schéma à jour, aucune migration ajoutée ; `schema.prisma` inchangé ;
- tests clôture journalière : période `Africa/Lome` semi-ouverte, rejet des dates invalides, calcul `Decimal` avec exclusion des `REJECTED`, cohérence totaux/liste, isolation entre agents et entre institutions, refus d'un agent absent de l'institution ;
- test de démarrage : les routes `GET /api/collecte/depots`, `/retraits` et `/cloture-journaliere` répondent 401 sans session (routes enregistrées dès le démarrage) ;
- appel réel en lecture de la clôture journalière sur les données existantes : dépôts 3 250,00 / retraits 500,00 / net 2 750,00 pour le 18/12/2026 ;
- vérification navigateur mobile (390 px) de `/collecte/cloture` : aucun débordement horizontal, totaux et liste cohérents, dépôt local `PENDING_SYNC` affiché uniquement dans la section séparée ;
- vérification de l'impression (émulation média print) : navigation masquée, en-tête et totaux visibles, section des dépôts en attente masquée, tableau détaillé présent ;
- `npx prisma migrate status` (lors de la clôture journalière) : schéma à jour, 3 migrations à cette date, aucune migration ajoutée alors ; la 4e migration `20261220200327_institution_branding` a été ajoutée plus tard, après approbation ;
- connexion administrateur, responsable et agent testées ;
- sessions HTTP, roles et interdictions inter-espaces vérifiés ;
- gestion institutions/agences/agents/epargnants/produits/comptes vérifiée ;
- dépôts en ligne testés avec mise à jour atomique du solde ;
- idempotence des dépôts vérifiée ;
- retraits testés avec solde avant/après ;
- double soumission retrait vérifiée comme idempotente ;
- compte suspendu, montant supérieur au solde, montant nul et accès inter-tenant testés ;
- manifest PWA consulté dans Chromium ;
- service worker enregistré et actif ;
- stockage IndexedDB testé avec un dépôt hors ligne ;
- synchronisation hors ligne testée avec génération d'une transaction serveur confirmée ;
- seed agent exécuté plusieurs fois avec conservation d'une seule occurrence.

Cette section ne doit etre modifiée qu'après un test réellement exécuté.

## 16. LIMITATIONS TECHNIQUES CONNUES

- aucune infrastructure PWA complète pour l'offline shell privé ;
- les pages privées ne sont pas toutes garanties hors ligne après actualisation ;
- le service worker ne cache pas les API ni les réponses privées ;
- Background Sync natif n'est pas implémenté ;
- la synchronisation hors ligne utilise la détection en ligne/événements navigateur ;
- les opérations hors ligne sont limitées aux dépôts ;
- les retraits ne sont jamais hors ligne ;
- aucun mécanisme de contre-écriture/annulation d'une transaction confirmée n'est implémenté ;
- la clôture journalière est une consultation dynamique sans persistance, validation définitive ni verrouillage ;
- le fuseau de clôture est fixé à `Africa/Lome` et n'est pas paramétrable par institution ;
- les dépôts hors ligne sont rattachés à leur date de confirmation serveur, pas à leur date de saisie locale ;
- la section des dépôts en attente de synchronisation dépend du stockage local de l'appareil et du navigateur utilisés ;
- la liste des opérations de la clôture n'est pas paginée ;
- l'historique unifié est limité aux dépôts et retraits de l'agent connecté (pas de vue consolidée institution ni d'export) ;
- la synchronisation hors ligne reste séquentielle et dépend de la connexion/du navigateur (pas de Background Sync natif) ;
- le compteur de dépôts hors ligne du tableau de bord est lu depuis IndexedDB de l'appareil courant ;
- les justificatifs sont imprimables mais sans modèle PDF dédié ;
- l'intégration du justificatif commun juste après confirmation sur `/collecte/depot` et `/collecte/retrait` a été validée par compilation, lint et revue de code, mais pas rejouée en navigateur sur une nouvelle opération afin de ne pas créer de transaction supplémentaire de test ;
- la supervision, les performances, le journal d'audit et le rapprochement sont en lecture seule : aucun workflow de rejet, d'annulation, de litige, de modification ou de suppression d'une transaction confirmée n'est disponible ; aucune modification directe de solde n'est possible ; le branding est la seule écriture ajoutée et ne porte que sur les paramètres visuels de l'institution ;
- la supervision financière responsable n'offre ni export de fichier ni rapports téléchargeables ; le tableau de bord affiche les 8 dernières opérations et des indicateurs sur une période sélectionnable, sans graphiques d'évolution ;
- la période et les dates de la supervision sont interprétées dans le fuseau fixe `Africa/Lome` non paramétrable par institution ; les dépôts hors ligne restent datés à leur confirmation serveur ;
- les sélecteurs agent et agence de `/institution/supervision` ne chargent plus toute la liste : ils utilisent les endpoints dédiés avec recherche serveur débouncée (250 ms), pagination par page (20 par défaut, 100 au maximum par requête) et bouton « Charger plus » ; la taille de page maximum de 100 est une garde technique de taille de requête, pas un plafond métier ; les 250 agents et 150 agences du test d'isolation sont accessibles via pagination ;
- l'isolation inter-institution est couverte par tests unitaires sur deux institutions et par les réponses `404` réelles sur des identifiants inconnus ; la base de développement ne contient qu'une institution, donc aucun test API réel inter-tenant avec une seconde institution n'a été possible sans créer de données ;
- les performances agents, le journal d'audit et le rapprochement sont en lecture seule : aucun export, aucun workflow de correction, aucune accusation automatique ;
- le rapprochement ne signale que les ecarts de solde, transactions sans agent et operations rejetees ; il ne detecte pas d'autres anomalies (doublons, sequences suspectes) ;
- le branding est applique aux espaces Responsable et Agent verifies en navigateur ; l'espace Epargnant applique le composant et le logo/nom mais n'a pas ete verifie en navigateur, faute de compte epargnant reel ;
- le manifest PWA garde ses icones et sa `theme_color` statiques ; la couleur d'institution est appliquee a l'interface et a la balise `meta theme-color`, pas au manifest servi ;
- le logo est stocke comme data URL (limite client 1,5 Mo, limite serveur 2 Mo) dans `Institution.logoUrl` ; aucune redimensionnement d'image n'est fait ;
- la limite `express.json` est passee de 32 Ko a 2 Mo pour permettre l'envoi du logo ;
- les pages de gestion utilisent la pagination serveur, mais les selecteurs d'agence (page agents) et d'epargnant/produit (ouverture de compte) restent limites a 100 entrees par requete (`limit=100`), sans recherche progressive ;
- les notifications restent limitées aux fonctionnalités existantes ;
- les champs sexe, date de naissance et agence n'existent pas sur `Epargnant` ;
- les modules epargnant avancés, PWA installabilité complete hors ligne, rapports responsables, clôtures persistées/verrouillées et contre-écritures restent à développer ;
- l'espace Épargnant est une consultation : l'épargnant ne peut pas initier de dépôt ou de retrait, et aucune route de l'espace n'écrit dans un solde ou une transaction ;
- l'accès numérique épargnant est créé automatiquement avec l'épargnant par le Responsable (ou l'agent), sans auto-inscription ; le mot de passe temporaire est transmis manuellement, sans SMS, e-mail ni WhatsApp ; aucun second facteur ni OTP SMS ; verrouillage 5 échecs/15 min ; seul le Responsable peut réinitialiser un mot de passe perdu ;
- le rôle `EPARGNANT` n'est pas créé par le seed : il est provisionné par institution à la création de l'épargnant (lignes de données, pas de schéma) ;
- la référence client est unique globalement (`EPG-000001`) pour rendre la connexion commune non ambiguë ; les colonnes PIN (`pinHash`, `pinUpdatedAt`, `pinMustChange`) restent en base mais sont obsolètes ;
- l'e-mail du `User` épargnant est technique (`saver.<uuid>@epargnants.kollekt.invalid`) et ne sert à aucune communication ;
- le profil épargnant ne permet de modifier que le téléphone, la ville et l'adresse ; nom, référence client, institution et statut restent gérés par l'IMF ;
- l'espace Épargnant ne propose ni export de relevé, ni notifications, ni messagerie, et la durée de session est celle configurée globalement (12 h par défaut) ;
- le manifest PWA garde ses icônes et sa `theme_color` statiques ; le branding de l'IMF est appliqué à l'interface épargnant (couleurs, logo, nom commercial) mais pas au manifest servi ;
- l'espace Épargnant a été vérifié en émulation navigateur desktop 1280 px et mobile 390 px, pas sur terminaux réels.
- l'espace Super Administrateur ne propose ni suppression ni archivage d'institution : une institution suspendue reste conservee avec tout son historique ; aucune migration de statut `ARCHIVED` n'a ete ajoutee ;
- aucune rubrique de parametres generaux de la plateforme n'existe encore (section 5 du cahier des charges, facultative) ;
- deux institutions temporaires de test (`ZZ Test Approbation ...`) creees pour verifier le workflow d'approbation restent en base, suspendues et clairement identifiables, faute de mecanisme de suppression approuve.

## 17. TRAVAUX RESTANTS

### Priorite 1 - finalisation de l'espace agent

1. Suivi enrichi des opérations, justificatifs et opérations PENDING_SYNC/rejetées : livré (§10.13), à confirmer sur appareils réels.
2. Expérience mobile approfondie sur les échanges instables (vérifiée en émulation 390 px, restes à tester sur terminaux réels).
3. Gestion plus robuste des erreurs temporaires/définitives PWA (relance ciblée livrée ; Background Sync natif non implémenté).
4. Vérification d'installation PWA sur plusieurs appareils compatibles.
5. Aucun retrait hors ligne.
6. Éventuelle clôture persistée/verrouillée par un responsable (à définir, hors périmètre de la consultation dynamique actuelle).

### Priorite 2 - espace responsable IMF

État général :

- institutions, informations générales, agences, agents, épargnants, produits et comptes sont déjà présents ;
- le responsable dispose de pages dédiées tenant-scoped ;
- étape 1 livrée : tableau de bord fiable et supervision financière `/institution/supervision` en lecture seule (§10.14) ;
- livrés et vérifiés : performances des agents (§10.15), journal d'audit (§10.16), rapprochement des opérations (§10.17), identité visuelle et paramétrage (§10.18), pagination des listes de gestion (§10.19) ;
- les éléments suivants restent à définir ou compléter selon le besoin :
  - rapports et exports de fichiers ;
  - notifications ;
  - gestion fine des clôtures persistées/verrouillées ;
  - workflows de rejet, d'annulation ou de litige ;
  - branding dans le manifest PWA et verification de l'espace épargnant sur un compte réel.

Ne pas présenter ces éléments comme terminés.

### Priorite 3 - espace épargnant

Fait (§10.21) :

- migration Prisma approuvée (`pinHash`, `pinUpdatedAt`, `pinMustChange`) ;
- provisionnement et réinitialisation du PIN par le Responsable IMF ;
- connexion institution + référence client + PIN, changement obligatoire du premier PIN ;
- tableau de bord, comptes, historique, détail/justificatif, profil et changement de PIN ;
- branding IMF, navigation dédiée, responsive vérifié en 390 px et 1280 px.

Reste à faire ou à décider :

- notifications et messagerie entre l'IMF et l'épargnant ;
- export de relevé d'opérations ;
- éventuel second facteur (OTP SMS) si l'infrastructure le permet ;
- manifest PWA dynamique par institution ;
- vérification sur terminaux réels ;
- suppression éventuelle des colonnes PIN devenues obsolètes : uniquement après présentation du delta Prisma et approbation explicite (aucune donnée PIN n'est supprimée pour l'instant).

### Priorite 4 - espace Super Administrateur

Fait (§10.20) :

- acces interne aux IMF retire cote backend et frontend ;
- tableau de bord limite aux institutions et demandes ;
- fiche institution administrative uniquement ;
- inscription, approbation, rejet, suspension et reactivation conserves et verifies.

En attente d'une decision : suppression definitive d'une institution.

Analyse des dependances (aucune suppression n'a ete implementee) :

- `Institution` est referencee par `Agence`, `Agent`, `Epargnant`, `ProduitEpargne`, `CompteEpargne`, `JourCollecte`, `Transaction`, `Notification`, `InstitutionUser`, `Role`, `Session`, `AuthenticationAttempt`, `JournalAudit` et `DemandeInscription` ;
- seule la relation `Session.user` a un `onDelete: Cascade` ; les relations obligatoires vers l'institution utilisent le comportement par defaut (`Restrict`) et les relations optionnelles (`JournalAudit.institution`, `DemandeInscription.institution`) seraient mises a `NULL` ;
- un `delete` echouerait donc des qu'une agence, un agent, un epargnant, un compte ou une transaction existe, ou detacherait des journaux d'audit ;
- les comptes `User` du responsable et des agents ne seraient pas supprimes et pourraient rester connectables : risque de securite majeur ;
- les transactions confirmees et les soldes ne doivent jamais etre supprimes.

Options soumises a approbation :

1. (recommandee, deja disponible) conserver la suspension avec motif, sans suppression ;
2. ajout d'un statut `ARCHIVED` (migration Prisma requise) : institution masquee des listes operationnelles et connexions bloquees, toutes les donnees financieres conservees ;
3. traitement d'effacement legal/anonymisation, a concevoir separement, en preservant les enregistrements financiers obligatoires.

## 18. DECISIONS IMPERATIVES A PRESERVER

- une institution doit être approuvée avant son activation ;
- les données des institutions restent strictement isolées ;
- l'institution est déterminée côté serveur depuis la session ;
- le frontend ne modifie jamais directement le solde ;
- une transaction financière confirmée ne doit jamais être supprimée ou modifiée directement ;
- les dépôts hors ligne restent locaux jusqu'à leur synchronisation ;
- un dépôt n'actualise le solde qu'après confirmation serveur ;
- les retraits ne sont pas autorisés hors ligne ;
- les clés d'idempotence empêchent les doubles opérations ;
- aucune migration Prisma ne doit être exécutée sans présentation préalable du changement exact et approbation ;
- aucune donnée existante ne doit être supprimée pour faciliter les tests ;
- aucun nouveau champ ou modèle ne doit être ajouté sans nécessité démontrée ;
- les opérations hors ligne ne doivent pas être présentées comme confirmées ;
- les corrections financières futures doivent utiliser un mécanisme explicite autorisé.

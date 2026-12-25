# KOLLEKT

KOLLEKT est une plateforme SaaS multi-tenant de digitalisation de la collecte d'épargne de proximité pour les institutions de microfinance (IMF).

Elle couvre :

- l'inscription et l'administration des IMF ;
- la gestion des agences, agents collecteurs et épargnants ;
- les produits et comptes d'épargne ;
- les dépôts et retraits (avec dépôts hors ligne synchronisables) ;
- la supervision financière, l'audit et le rapprochement côté IMF ;
- l'espace de consultation de l'épargnant.

## Architecture

```text
KOLLEKT/
├── backend/    API REST Express + Prisma + PostgreSQL
├── frontend/   Application Next.js (PWA)
├── docs/       Documentation d'architecture
├── AGENT_STATUS.md        État réel du projet et passation
├── SCHEMA_REVIEW.md       Revue du schéma de données
└── README.md
```

| Couche | Technologies |
|---|---|
| Frontend | Next.js 16, React 19, TypeScript strict, Tailwind CSS 4, Lucide |
| Backend | Node.js, Express 5, TypeScript (NodeNext), Prisma 7, PostgreSQL |
| Sécurité | Argon2id, sessions hachées, cookies HttpOnly, isolation par `institutionId` |

## Les quatre espaces

| Espace | URL | Rôle |
|---|---|---|
| Administration KOLLEKT | `/administration` | SUPER_ADMIN : demandes d'inscription et institutions uniquement |
| Institution (IMF) | `/institution` | RESPONSABLE_IMF : agences, agents, épargnants, produits, comptes, supervision, audit, rapprochement, branding |
| Collecte terrain | `/collecte` | AGENT_COLLECTEUR : dépôts, retraits, épargnants, comptes, historique, clôture journalière |
| Épargnant | `/espace` | EPARGNANT : consultation de ses comptes, opérations, reçus et profil |

La connexion est commune à tous les acteurs sur `/connexion` : e-mail pour le personnel, référence client pour l'épargnant. Le rôle et l'institution sont toujours déterminés côté serveur.

## Démarrage rapide

Prérequis : Node.js récent et PostgreSQL 15 ou supérieur.

### 1. Backend

```bash
cd backend
npm install
cp .env.example .env   # renseigner DATABASE_URL et les secrets
npx prisma migrate deploy
npx prisma generate
npm run seed          # données de développement uniquement
npm run dev
```

API locale : `http://localhost:5000/api` · Santé : `GET /api/health`.

### 2. Frontend

```bash
cd frontend
npm install
npm run dev
```

Application locale : `http://localhost:3000`. L'API est lue via `NEXT_PUBLIC_API_URL` (valeur par défaut : `http://localhost:5000/api`).

## Commandes utiles

| Depuis | Commande | Rôle |
|---|---|---|
| `backend/` | `npm run dev` | API en développement (tsx watch) |
| `backend/` | `npm run build` / `npm start` | Build TypeScript / exécution |
| `backend/` | `npm run test` | Tests unitaires et d'intégration |
| `backend/` | `npm run seed` | Données de développement |
| `backend/` | `npx prisma migrate status` | État des migrations |
| `frontend/` | `npm run dev` | Next.js en développement |
| `frontend/` | `npm run lint` | ESLint |
| `frontend/` | `npm run build` / `npm start` | Build production / démarrage |

## Sécurité et isolation

- Chaque donnée opérationnelle est rattachée à un `institutionId`, toujours déduit de la session authentifiée.
- Un `institutionId`, `saverId` ou `userId` transmis par le client n'est jamais utilisé pour choisir les données.
- Les soldes contenus dans `CompteEpargne.balance` ne sont jamais modifiés directement par le frontend.
- Les transactions confirmées sont immuables ; les montants utilisent `Prisma.Decimal`.
- Les clés d'idempotence empêchent les doubles opérations.
- Toute migration Prisma doit être présentée précisément et approuvée avant exécution.

## Documentation

- `AGENT_STATUS.md` : état réel des fonctionnalités, validations exécutées, limites connues et comptes de développement.
- `SCHEMA_REVIEW.md` et `docs/architecture/SCHEMA_REVIEW.md` : revue du schéma.
- `backend/README.md` et `frontend/README.md` : documentation détaillée de chaque application.

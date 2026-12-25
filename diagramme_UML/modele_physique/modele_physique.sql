-- ============================================================================
-- KOLLEKT - Modele physique de donnees (PostgreSQL)
-- Genere depuis les metadonnees reelles de la base locale kollekt_db
-- (information_schema / pg_catalog, PostgreSQL 18), coherent avec les 6 migrations
-- backend/prisma/migrations et avec backend/prisma/schema.prisma.
-- 16 tables, 178 colonnes, 15 types enum, 16 PK, 30 FK, 18 index uniques,
-- 30 index simples (hors index de PK). Aucune contrainte CHECK, aucune RLS.
-- Script de reference (non execute) : les montants sont en DECIMAL(15,2).
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Types enumeres
-- ----------------------------------------------------------------------------
CREATE TYPE "AccountStatus" AS ENUM (
    'ACTIVE',
    'INACTIVE',
    'CLOSED',
    'BLOCKED'
);
CREATE TYPE "AgentStatus" AS ENUM (
    'ACTIVE',
    'INACTIVE',
    'SUSPENDED'
);
CREATE TYPE "CollectionFrequency" AS ENUM (
    'DAILY',
    'WEEKLY',
    'MONTHLY',
    'FLEXIBLE'
);
CREATE TYPE "InstitutionStatus" AS ENUM (
    'PENDING',
    'ACTIVE',
    'SUSPENDED',
    'REJECTED'
);
CREATE TYPE "NotificationChannel" AS ENUM (
    'IN_APP',
    'SMS',
    'EMAIL'
);
CREATE TYPE "NotificationStatus" AS ENUM (
    'PENDING',
    'SENT',
    'FAILED',
    'READ'
);
CREATE TYPE "NotificationType" AS ENUM (
    'TRANSACTION',
    'ACCOUNT',
    'SYSTEM',
    'GENERAL'
);
CREATE TYPE "PlatformRole" AS ENUM (
    'SUPER_ADMIN',
    'SUPPORT'
);
CREATE TYPE "ProductCategory" AS ENUM (
    'DAILY',
    'WEEKLY',
    'MONTHLY',
    'FREE'
);
CREATE TYPE "ProductStatus" AS ENUM (
    'ACTIVE',
    'INACTIVE',
    'ARCHIVED'
);
CREATE TYPE "RegistrationStatus" AS ENUM (
    'PENDING',
    'APPROVED',
    'REJECTED'
);
CREATE TYPE "SaverStatus" AS ENUM (
    'ACTIVE',
    'INACTIVE',
    'BLOCKED'
);
CREATE TYPE "TransactionStatus" AS ENUM (
    'CONFIRMED',
    'REJECTED'
);
CREATE TYPE "TransactionType" AS ENUM (
    'DEPOSIT',
    'WITHDRAWAL'
);
CREATE TYPE "UserStatus" AS ENUM (
    'ACTIVE',
    'INACTIVE',
    'SUSPENDED'
);

-- ----------------------------------------------------------------------------
-- Tables
-- ----------------------------------------------------------------------------
CREATE TABLE agences (
    id                               UUID NOT NULL,
    "institutionId"                  UUID NOT NULL,
    name                             TEXT NOT NULL,
    code                             TEXT NOT NULL,
    address                          TEXT,
    city                             TEXT,
    phone                            TEXT,
    "isActive"                       BOOLEAN NOT NULL DEFAULT true,
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt"                      TIMESTAMP(3) NOT NULL
);

CREATE TABLE agents (
    id                               UUID NOT NULL,
    "institutionId"                  UUID NOT NULL,
    "userId"                         UUID NOT NULL,
    "agenceId"                       UUID,
    matricule                        TEXT NOT NULL,
    address                          TEXT,
    status                           "AgentStatus" NOT NULL DEFAULT 'ACTIVE'::"AgentStatus",
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt"                      TIMESTAMP(3) NOT NULL
);

CREATE TABLE authentication_attempts (
    id                               UUID NOT NULL,
    "institutionId"                  UUID,
    "userId"                         UUID,
    "identifierFingerprint"          TEXT NOT NULL,
    success                          BOOLEAN NOT NULL,
    "ipAddress"                      TEXT,
    "userAgent"                      TEXT,
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE comptes_epargne (
    id                               UUID NOT NULL,
    "institutionId"                  UUID NOT NULL,
    "epargnantId"                    UUID NOT NULL,
    "produitId"                      UUID NOT NULL,
    "accountNumber"                  TEXT NOT NULL,
    balance                          DECIMAL(15,2) NOT NULL DEFAULT 0,
    status                           "AccountStatus" NOT NULL DEFAULT 'ACTIVE'::"AccountStatus",
    "openedAt"                       TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "closedAt"                       TIMESTAMP(3),
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt"                      TIMESTAMP(3) NOT NULL
);

CREATE TABLE demandes_inscription (
    id                               UUID NOT NULL,
    denomination                     TEXT NOT NULL,
    sigle                            TEXT,
    adresse                          TEXT NOT NULL,
    ville                            TEXT NOT NULL,
    "emailContact"                   TEXT NOT NULL,
    "telephoneContact"               TEXT NOT NULL,
    "nomResponsable"                 TEXT NOT NULL,
    statut                           "RegistrationStatus" NOT NULL DEFAULT 'PENDING'::"RegistrationStatus",
    "dateDecision"                   TIMESTAMP(3),
    "motifRejet"                     TEXT,
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt"                      TIMESTAMP(3) NOT NULL,
    "decidedByUserId"                UUID,
    "fonctionResponsable"            TEXT,
    message                          TEXT,
    pays                             TEXT,
    "siteWeb"                        TEXT
);

CREATE TABLE epargnants (
    id                               UUID NOT NULL,
    "institutionId"                  UUID NOT NULL,
    "userId"                         UUID,
    "clientCode"                     TEXT NOT NULL,
    "firstName"                      TEXT NOT NULL,
    "lastName"                       TEXT NOT NULL,
    phone                            TEXT NOT NULL,
    address                          TEXT,
    city                             TEXT,
    status                           "SaverStatus" NOT NULL DEFAULT 'ACTIVE'::"SaverStatus",
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt"                      TIMESTAMP(3) NOT NULL,
    "pinHash"                        TEXT,
    "pinMustChange"                  BOOLEAN NOT NULL DEFAULT true,
    "pinUpdatedAt"                   TIMESTAMP(3)
);

CREATE TABLE institution_users (
    id                               UUID NOT NULL,
    "userId"                         UUID NOT NULL,
    "institutionId"                  UUID NOT NULL,
    "roleId"                         UUID NOT NULL,
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE institutions (
    id                               UUID NOT NULL,
    "demandeInscriptionId"           UUID,
    name                             TEXT NOT NULL,
    slug                             TEXT NOT NULL,
    email                            TEXT NOT NULL,
    phone                            TEXT,
    address                          TEXT,
    city                             TEXT,
    "logoUrl"                        TEXT,
    "primaryColor"                   TEXT DEFAULT '#1F7A63'::text,
    status                           "InstitutionStatus" NOT NULL DEFAULT 'PENDING'::"InstitutionStatus",
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt"                      TIMESTAMP(3) NOT NULL,
    "accentColor"                    TEXT DEFAULT '#C8E6D7'::text,
    "backgroundColor"                TEXT DEFAULT '#F6F8F7'::text,
    "commercialName"                 TEXT,
    "secondaryColor"                 TEXT DEFAULT '#E8F2EE'::text
);

CREATE TABLE journal_audit (
    id                               UUID NOT NULL,
    "institutionId"                  UUID,
    "userId"                         UUID,
    action                           TEXT NOT NULL,
    entity                           TEXT NOT NULL,
    "entityId"                       TEXT,
    details                          JSONB,
    "ipAddress"                      TEXT,
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE jours_collecte (
    id                               UUID NOT NULL,
    "institutionId"                  UUID NOT NULL,
    "produitId"                      UUID NOT NULL,
    "dayOfWeek"                      INTEGER NOT NULL,
    "collectionTime"                 TEXT,
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE notifications (
    id                               UUID NOT NULL,
    "institutionId"                  UUID NOT NULL,
    "userId"                         UUID,
    "epargnantId"                    UUID,
    type                             "NotificationType" NOT NULL,
    channel                          "NotificationChannel" NOT NULL DEFAULT 'IN_APP'::"NotificationChannel",
    status                           "NotificationStatus" NOT NULL DEFAULT 'PENDING'::"NotificationStatus",
    title                            TEXT NOT NULL,
    message                          TEXT NOT NULL,
    "sentAt"                         TIMESTAMP(3),
    "readAt"                         TIMESTAMP(3),
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE produits_epargne (
    id                               UUID NOT NULL,
    "institutionId"                  UUID NOT NULL,
    name                             TEXT NOT NULL,
    code                             TEXT NOT NULL,
    category                         "ProductCategory" NOT NULL,
    frequency                        "CollectionFrequency" NOT NULL,
    "minAmount"                      DECIMAL(15,2),
    "maxAmount"                      DECIMAL(15,2),
    description                      TEXT,
    status                           "ProductStatus" NOT NULL DEFAULT 'ACTIVE'::"ProductStatus",
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt"                      TIMESTAMP(3) NOT NULL
);

CREATE TABLE roles (
    id                               UUID NOT NULL,
    "institutionId"                  UUID NOT NULL,
    name                             TEXT NOT NULL,
    code                             TEXT NOT NULL,
    description                      TEXT,
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt"                      TIMESTAMP(3) NOT NULL
);

CREATE TABLE sessions (
    id                               UUID NOT NULL,
    "userId"                         UUID NOT NULL,
    "institutionId"                  UUID,
    "tokenHash"                      TEXT NOT NULL,
    "expiresAt"                      TIMESTAMP(3) NOT NULL,
    "revokedAt"                      TIMESTAMP(3),
    "ipAddress"                      TEXT,
    "userAgent"                      TEXT,
    "lastUsedAt"                     TIMESTAMP(3),
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE transactions (
    id                               UUID NOT NULL,
    "institutionId"                  UUID NOT NULL,
    "compteEpargneId"                UUID NOT NULL,
    "agentId"                        UUID,
    reference                        TEXT NOT NULL,
    "idempotencyKey"                 TEXT NOT NULL,
    type                             "TransactionType" NOT NULL,
    amount                           DECIMAL(15,2) NOT NULL,
    "balanceBefore"                  DECIMAL(15,2),
    "balanceAfter"                   DECIMAL(15,2),
    status                           "TransactionStatus" NOT NULL DEFAULT 'CONFIRMED'::"TransactionStatus",
    description                      TEXT,
    "operationDate"                  TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "syncedAt"                       TIMESTAMP(3),
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE users (
    id                               UUID NOT NULL,
    email                            TEXT NOT NULL,
    "passwordHash"                   TEXT NOT NULL,
    "firstName"                      TEXT NOT NULL,
    "lastName"                       TEXT NOT NULL,
    phone                            TEXT,
    "platformRole"                   "PlatformRole",
    status                           "UserStatus" NOT NULL DEFAULT 'ACTIVE'::"UserStatus",
    "createdAt"                      TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt"                      TIMESTAMP(3) NOT NULL,
    "failedLoginAttempts"            INTEGER NOT NULL DEFAULT 0,
    "lastLoginAt"                    TIMESTAMP(3),
    "lockedUntil"                    TIMESTAMP(3),
    "mustChangePassword"             BOOLEAN NOT NULL DEFAULT false
);

-- ----------------------------------------------------------------------------
-- Cles primaires et contraintes de cles etrangeres
-- ----------------------------------------------------------------------------
ALTER TABLE ONLY agences
    ADD CONSTRAINT agences_pkey PRIMARY KEY (id);
ALTER TABLE ONLY agents
    ADD CONSTRAINT agents_pkey PRIMARY KEY (id);
ALTER TABLE ONLY authentication_attempts
    ADD CONSTRAINT authentication_attempts_pkey PRIMARY KEY (id);
ALTER TABLE ONLY comptes_epargne
    ADD CONSTRAINT comptes_epargne_pkey PRIMARY KEY (id);
ALTER TABLE ONLY demandes_inscription
    ADD CONSTRAINT demandes_inscription_pkey PRIMARY KEY (id);
ALTER TABLE ONLY epargnants
    ADD CONSTRAINT epargnants_pkey PRIMARY KEY (id);
ALTER TABLE ONLY institution_users
    ADD CONSTRAINT institution_users_pkey PRIMARY KEY (id);
ALTER TABLE ONLY institutions
    ADD CONSTRAINT institutions_pkey PRIMARY KEY (id);
ALTER TABLE ONLY journal_audit
    ADD CONSTRAINT journal_audit_pkey PRIMARY KEY (id);
ALTER TABLE ONLY jours_collecte
    ADD CONSTRAINT jours_collecte_pkey PRIMARY KEY (id);
ALTER TABLE ONLY notifications
    ADD CONSTRAINT notifications_pkey PRIMARY KEY (id);
ALTER TABLE ONLY produits_epargne
    ADD CONSTRAINT produits_epargne_pkey PRIMARY KEY (id);
ALTER TABLE ONLY roles
    ADD CONSTRAINT roles_pkey PRIMARY KEY (id);
ALTER TABLE ONLY sessions
    ADD CONSTRAINT sessions_pkey PRIMARY KEY (id);
ALTER TABLE ONLY transactions
    ADD CONSTRAINT transactions_pkey PRIMARY KEY (id);
ALTER TABLE ONLY users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);
ALTER TABLE ONLY agences
    ADD CONSTRAINT "agences_institutionId_fkey" FOREIGN KEY ("institutionId") REFERENCES institutions(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY agents
    ADD CONSTRAINT "agents_agenceId_fkey" FOREIGN KEY ("agenceId") REFERENCES agences(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY agents
    ADD CONSTRAINT "agents_institutionId_fkey" FOREIGN KEY ("institutionId") REFERENCES institutions(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY agents
    ADD CONSTRAINT "agents_userId_fkey" FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY authentication_attempts
    ADD CONSTRAINT "authentication_attempts_institutionId_fkey" FOREIGN KEY ("institutionId") REFERENCES institutions(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY authentication_attempts
    ADD CONSTRAINT "authentication_attempts_userId_fkey" FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY comptes_epargne
    ADD CONSTRAINT "comptes_epargne_epargnantId_fkey" FOREIGN KEY ("epargnantId") REFERENCES epargnants(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY comptes_epargne
    ADD CONSTRAINT "comptes_epargne_institutionId_fkey" FOREIGN KEY ("institutionId") REFERENCES institutions(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY comptes_epargne
    ADD CONSTRAINT "comptes_epargne_produitId_fkey" FOREIGN KEY ("produitId") REFERENCES produits_epargne(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY demandes_inscription
    ADD CONSTRAINT "demandes_inscription_decidedByUserId_fkey" FOREIGN KEY ("decidedByUserId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY epargnants
    ADD CONSTRAINT "epargnants_institutionId_fkey" FOREIGN KEY ("institutionId") REFERENCES institutions(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY epargnants
    ADD CONSTRAINT "epargnants_userId_fkey" FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY institution_users
    ADD CONSTRAINT "institution_users_institutionId_fkey" FOREIGN KEY ("institutionId") REFERENCES institutions(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY institution_users
    ADD CONSTRAINT "institution_users_roleId_fkey" FOREIGN KEY ("roleId") REFERENCES roles(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY institution_users
    ADD CONSTRAINT "institution_users_userId_fkey" FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY institutions
    ADD CONSTRAINT "institutions_demandeInscriptionId_fkey" FOREIGN KEY ("demandeInscriptionId") REFERENCES demandes_inscription(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY journal_audit
    ADD CONSTRAINT "journal_audit_institutionId_fkey" FOREIGN KEY ("institutionId") REFERENCES institutions(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY journal_audit
    ADD CONSTRAINT "journal_audit_userId_fkey" FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY jours_collecte
    ADD CONSTRAINT "jours_collecte_institutionId_fkey" FOREIGN KEY ("institutionId") REFERENCES institutions(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY jours_collecte
    ADD CONSTRAINT "jours_collecte_produitId_fkey" FOREIGN KEY ("produitId") REFERENCES produits_epargne(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY notifications
    ADD CONSTRAINT "notifications_epargnantId_fkey" FOREIGN KEY ("epargnantId") REFERENCES epargnants(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY notifications
    ADD CONSTRAINT "notifications_institutionId_fkey" FOREIGN KEY ("institutionId") REFERENCES institutions(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY notifications
    ADD CONSTRAINT "notifications_userId_fkey" FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY produits_epargne
    ADD CONSTRAINT "produits_epargne_institutionId_fkey" FOREIGN KEY ("institutionId") REFERENCES institutions(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY roles
    ADD CONSTRAINT "roles_institutionId_fkey" FOREIGN KEY ("institutionId") REFERENCES institutions(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY sessions
    ADD CONSTRAINT "sessions_institutionId_fkey" FOREIGN KEY ("institutionId") REFERENCES institutions(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY sessions
    ADD CONSTRAINT "sessions_userId_fkey" FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE;
ALTER TABLE ONLY transactions
    ADD CONSTRAINT "transactions_agentId_fkey" FOREIGN KEY ("agentId") REFERENCES agents(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY transactions
    ADD CONSTRAINT "transactions_compteEpargneId_fkey" FOREIGN KEY ("compteEpargneId") REFERENCES comptes_epargne(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY transactions
    ADD CONSTRAINT "transactions_institutionId_fkey" FOREIGN KEY ("institutionId") REFERENCES institutions(id) ON UPDATE CASCADE ON DELETE RESTRICT;

-- ----------------------------------------------------------------------------
-- Index (uniques et simples, hors index de cle primaire)
-- ----------------------------------------------------------------------------
CREATE UNIQUE INDEX "agences_institutionId_code_key" ON public.agences USING btree ("institutionId", code);
CREATE INDEX "agences_institutionId_idx" ON public.agences USING btree ("institutionId");
CREATE INDEX "agents_agenceId_idx" ON public.agents USING btree ("agenceId");
CREATE INDEX "agents_institutionId_idx" ON public.agents USING btree ("institutionId");
CREATE UNIQUE INDEX "agents_institutionId_matricule_key" ON public.agents USING btree ("institutionId", matricule);
CREATE UNIQUE INDEX "agents_institutionId_userId_key" ON public.agents USING btree ("institutionId", "userId");
CREATE INDEX "authentication_attempts_identifierFingerprint_createdAt_idx" ON public.authentication_attempts USING btree ("identifierFingerprint", "createdAt");
CREATE INDEX "authentication_attempts_institutionId_createdAt_idx" ON public.authentication_attempts USING btree ("institutionId", "createdAt");
CREATE INDEX "comptes_epargne_epargnantId_idx" ON public.comptes_epargne USING btree ("epargnantId");
CREATE UNIQUE INDEX "comptes_epargne_institutionId_accountNumber_key" ON public.comptes_epargne USING btree ("institutionId", "accountNumber");
CREATE INDEX "comptes_epargne_institutionId_idx" ON public.comptes_epargne USING btree ("institutionId");
CREATE INDEX "comptes_epargne_produitId_idx" ON public.comptes_epargne USING btree ("produitId");
CREATE INDEX demandes_inscription_statut_idx ON public.demandes_inscription USING btree (statut);
CREATE UNIQUE INDEX "epargnants_clientCode_key" ON public.epargnants USING btree ("clientCode");
CREATE UNIQUE INDEX "epargnants_institutionId_clientCode_key" ON public.epargnants USING btree ("institutionId", "clientCode");
CREATE INDEX "epargnants_institutionId_idx" ON public.epargnants USING btree ("institutionId");
CREATE INDEX epargnants_phone_idx ON public.epargnants USING btree (phone);
CREATE UNIQUE INDEX "epargnants_userId_key" ON public.epargnants USING btree ("userId");
CREATE INDEX "institution_users_institutionId_idx" ON public.institution_users USING btree ("institutionId");
CREATE INDEX "institution_users_roleId_idx" ON public.institution_users USING btree ("roleId");
CREATE UNIQUE INDEX "institution_users_userId_institutionId_key" ON public.institution_users USING btree ("userId", "institutionId");
CREATE UNIQUE INDEX "institutions_demandeInscriptionId_key" ON public.institutions USING btree ("demandeInscriptionId");
CREATE UNIQUE INDEX institutions_email_key ON public.institutions USING btree (email);
CREATE UNIQUE INDEX institutions_slug_key ON public.institutions USING btree (slug);
CREATE INDEX institutions_status_idx ON public.institutions USING btree (status);
CREATE INDEX "journal_audit_createdAt_idx" ON public.journal_audit USING btree ("createdAt");
CREATE INDEX "journal_audit_institutionId_idx" ON public.journal_audit USING btree ("institutionId");
CREATE INDEX "journal_audit_userId_idx" ON public.journal_audit USING btree ("userId");
CREATE INDEX "jours_collecte_institutionId_idx" ON public.jours_collecte USING btree ("institutionId");
CREATE UNIQUE INDEX "jours_collecte_produitId_dayOfWeek_key" ON public.jours_collecte USING btree ("produitId", "dayOfWeek");
CREATE INDEX "notifications_epargnantId_idx" ON public.notifications USING btree ("epargnantId");
CREATE INDEX "notifications_institutionId_idx" ON public.notifications USING btree ("institutionId");
CREATE INDEX "notifications_userId_idx" ON public.notifications USING btree ("userId");
CREATE UNIQUE INDEX "produits_epargne_institutionId_code_key" ON public.produits_epargne USING btree ("institutionId", code);
CREATE INDEX "produits_epargne_institutionId_idx" ON public.produits_epargne USING btree ("institutionId");
CREATE UNIQUE INDEX "roles_institutionId_code_key" ON public.roles USING btree ("institutionId", code);
CREATE INDEX "roles_institutionId_idx" ON public.roles USING btree ("institutionId");
CREATE INDEX "sessions_institutionId_revokedAt_idx" ON public.sessions USING btree ("institutionId", "revokedAt");
CREATE UNIQUE INDEX "sessions_tokenHash_key" ON public.sessions USING btree ("tokenHash");
CREATE INDEX "sessions_userId_revokedAt_expiresAt_idx" ON public.sessions USING btree ("userId", "revokedAt", "expiresAt");
CREATE INDEX "transactions_agentId_idx" ON public.transactions USING btree ("agentId");
CREATE INDEX "transactions_compteEpargneId_idx" ON public.transactions USING btree ("compteEpargneId");
CREATE UNIQUE INDEX "transactions_institutionId_idempotencyKey_key" ON public.transactions USING btree ("institutionId", "idempotencyKey");
CREATE INDEX "transactions_institutionId_idx" ON public.transactions USING btree ("institutionId");
CREATE UNIQUE INDEX "transactions_institutionId_reference_key" ON public.transactions USING btree ("institutionId", reference);
CREATE INDEX "transactions_operationDate_idx" ON public.transactions USING btree ("operationDate");
CREATE UNIQUE INDEX users_email_key ON public.users USING btree (email);
CREATE INDEX users_status_idx ON public.users USING btree (status);

BEGIN;

--
-- ACTION CREATE TABLE
--
CREATE TABLE "match_record" (
    "id" bigserial PRIMARY KEY,
    "mode" text NOT NULL,
    "roomCode" text,
    "leftName" text NOT NULL,
    "rightName" text NOT NULL,
    "winnerSide" text NOT NULL,
    "damageDealt" double precision NOT NULL,
    "damageTaken" double precision NOT NULL,
    "maxChargeLevel" double precision NOT NULL,
    "superMovesLanded" bigint NOT NULL,
    "roundsWon" bigint NOT NULL,
    "roundsLost" bigint NOT NULL,
    "durationSeconds" bigint NOT NULL,
    "score" bigint NOT NULL,
    "playerToken" text NOT NULL,
    "createdAt" timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Indexes
CREATE INDEX "match_record_score_idx" ON "match_record" USING btree ("score");
CREATE INDEX "match_record_token_idx" ON "match_record" USING btree ("playerToken");

--
-- ACTION CREATE TABLE
--
CREATE TABLE "player_session" (
    "id" bigserial PRIMARY KEY,
    "token" text NOT NULL,
    "nickname" text NOT NULL,
    "createdAt" timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "lastSeenAt" timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Indexes
CREATE UNIQUE INDEX "player_session__token__unique_idx" ON "player_session" USING btree ("token");

--
-- ACTION CREATE TABLE
--
CREATE TABLE "room" (
    "id" bigserial PRIMARY KEY,
    "code" text NOT NULL,
    "state" text NOT NULL,
    "hostToken" text NOT NULL,
    "createdAt" timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Indexes
CREATE UNIQUE INDEX "room__code__unique_idx" ON "room" USING btree ("code");

--
-- ACTION CREATE TABLE
--
CREATE TABLE "room_participant" (
    "id" bigserial PRIMARY KEY,
    "roomId" bigint NOT NULL,
    "playerToken" text NOT NULL,
    "nickname" text NOT NULL,
    "role" text NOT NULL,
    "supportedSide" text NOT NULL,
    "isReady" boolean NOT NULL DEFAULT false,
    "joinedAt" timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "lastSeenAt" timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Indexes
CREATE UNIQUE INDEX "room_participant_room_token_idx" ON "room_participant" USING btree ("roomId", "playerToken");

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "room_participant"
    ADD CONSTRAINT "room_participant_fk_0"
    FOREIGN KEY("roomId")
    REFERENCES "room"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;


--
-- MIGRATION VERSION FOR airbrawl
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('airbrawl', '20261223134629098-arena-core', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261223134629098-arena-core', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20261016112037532', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261016112037532', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod_auth_idp
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod_auth_idp', '20261125164232178', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261125164232178', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod_auth_core
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod_auth_core', '20261016112140362', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261016112140362', "timestamp" = now();


COMMIT;

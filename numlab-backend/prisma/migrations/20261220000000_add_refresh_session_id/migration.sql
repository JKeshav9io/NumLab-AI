ALTER TABLE "refresh_tokens" ADD COLUMN "session_id" UUID;

UPDATE "refresh_tokens" SET "session_id" = "id";

ALTER TABLE "refresh_tokens"
  ALTER COLUMN "session_id" SET NOT NULL,
  ALTER COLUMN "session_id" SET DEFAULT gen_random_uuid();

CREATE UNIQUE INDEX "refresh_tokens_active_session_key"
  ON "refresh_tokens" ("session_id") WHERE "revoked_at" IS NULL;

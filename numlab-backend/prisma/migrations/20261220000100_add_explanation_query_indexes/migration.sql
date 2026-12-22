-- Match the report's top-one lookup and support ordered history explanation reads.
CREATE INDEX "ai_explanations_run_created_id_idx"
  ON "ai_explanations" ("solver_run_id", "created_at" DESC, "id" DESC);

-- The cleanup worker ignores history-linked and persistent explanations.
CREATE INDEX "ai_explanations_expired_cache_idx"
  ON "ai_explanations" ("expires_at", "id")
  WHERE "solver_run_id" IS NULL AND "expires_at" IS NOT NULL;

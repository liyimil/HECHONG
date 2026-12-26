BEGIN;
ALTER TABLE "care_tasks" ADD COLUMN "original_start_at" TIMESTAMPTZ(3);

-- Recover the first slot before any administrative edits, including repeated moves.
WITH first_edit AS (
  SELECT DISTINCT ON ("resource_id") "resource_id",
    ("before_data"->>'scheduledStartAt')::timestamptz AS original_start
  FROM "audit_logs"
  WHERE "resource_type" = 'CARE_TASK' AND "action" = 'CARE_TASK_OVERRIDDEN'
  ORDER BY "resource_id", ("before_data"->>'version')::int, "created_at"
)
UPDATE "care_tasks" t SET "original_start_at" = first_edit.original_start
FROM first_edit WHERE t.id = first_edit.resource_id;

UPDATE "care_tasks" SET "original_start_at" = "scheduled_start_at"
WHERE "original_start_at" IS NULL;
ALTER TABLE "care_tasks" ALTER COLUMN "original_start_at" SET NOT NULL;
-- Existing duplicate slots require review, never discard a task or its records.
CREATE UNIQUE INDEX "care_tasks_plan_id_original_start_at_occurrence_index_key"
  ON "care_tasks" ("plan_id", "original_start_at", "occurrence_index");
COMMIT;

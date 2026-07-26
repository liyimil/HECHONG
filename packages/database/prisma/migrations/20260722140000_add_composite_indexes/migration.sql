-- DropIndex
DROP INDEX "audit_logs_household_id_created_at_idx";

-- DropIndex
DROP INDEX "care_records_task_id_validity_idx";

-- CreateIndex
CREATE INDEX "audit_logs_household_id_created_at_id_idx" ON "audit_logs"("household_id", "created_at", "id");

-- CreateIndex
CREATE INDEX "care_records_task_id_validity_created_at_idx" ON "care_records"("task_id", "validity", "created_at");

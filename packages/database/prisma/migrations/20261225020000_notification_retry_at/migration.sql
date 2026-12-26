ALTER TABLE "notifications" ADD COLUMN "retry_at" TIMESTAMPTZ(3);
CREATE INDEX "notifications_status_sent_at_idx" ON "notifications"("status", "sent_at");

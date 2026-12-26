ALTER TYPE "NotificationStatus" ADD VALUE 'CLAIMED' BEFORE 'SENDING';
ALTER TABLE "notifications" ADD COLUMN "claim_id" UUID;
CREATE INDEX "notifications_status_updated_at_idx" ON "notifications"("status", "updated_at");

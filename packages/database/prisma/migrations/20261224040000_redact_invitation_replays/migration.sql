-- Legacy create responses contain invitation credentials. Retain request identity
-- so replaying a legacy request cannot issue an additional invitation.
UPDATE "idempotency_requests" AS replay
SET "response_body" = replay."response_body" - 'token' - 'code'
WHERE replay."response_body" ?& ARRAY['token', 'code', 'role', 'expiresAt', 'maxUses', 'id'];

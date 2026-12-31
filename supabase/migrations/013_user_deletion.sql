-- Preserve references and history when removing a user's account.
BEGIN;

ALTER TABLE support_messages
  ALTER COLUMN sender_id DROP NOT NULL;

ALTER TABLE support_messages
  DROP CONSTRAINT IF EXISTS support_messages_sender_id_fkey;

ALTER TABLE support_messages
  ADD CONSTRAINT support_messages_sender_id_fkey
  FOREIGN KEY (sender_id) REFERENCES profiles(id) ON DELETE SET NULL;

ALTER TABLE giveaways
  DROP CONSTRAINT IF EXISTS giveaways_winner_id_fkey;

ALTER TABLE giveaways
  ADD CONSTRAINT giveaways_winner_id_fkey
  FOREIGN KEY (winner_id) REFERENCES profiles(id) ON DELETE SET NULL;

ALTER TABLE kyc_documents
  DROP CONSTRAINT IF EXISTS kyc_documents_reviewed_by_fkey;

ALTER TABLE kyc_documents
  ADD CONSTRAINT kyc_documents_reviewed_by_fkey
  FOREIGN KEY (reviewed_by) REFERENCES profiles(id) ON DELETE SET NULL;

ALTER TABLE support_tickets
  DROP CONSTRAINT IF EXISTS support_tickets_assigned_admin_fkey;

ALTER TABLE support_tickets
  ADD CONSTRAINT support_tickets_assigned_admin_fkey
  FOREIGN KEY (assigned_admin) REFERENCES profiles(id) ON DELETE SET NULL;

ALTER TABLE admin_activity_logs
  ALTER COLUMN admin_id DROP NOT NULL;

ALTER TABLE admin_activity_logs
  DROP CONSTRAINT IF EXISTS admin_activity_logs_admin_id_fkey;

ALTER TABLE admin_activity_logs
  ADD CONSTRAINT admin_activity_logs_admin_id_fkey
  FOREIGN KEY (admin_id) REFERENCES profiles(id) ON DELETE SET NULL;

COMMIT;

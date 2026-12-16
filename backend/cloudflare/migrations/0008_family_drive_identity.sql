-- Family-scoped hash of Google's opaque Drive permissionId, not email/name.
ALTER TABLE bb_drive_connections ADD COLUMN drive_identity TEXT;

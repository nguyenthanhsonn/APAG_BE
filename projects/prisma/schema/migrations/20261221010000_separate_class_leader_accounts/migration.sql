BEGIN;

ALTER TABLE "users" ADD COLUMN "session_version" INTEGER NOT NULL DEFAULT 0;
CREATE UNIQUE INDEX "class_leader_assignments_class_id_key"
  ON "class_leader_assignments" ("class_id");
DROP INDEX "class_leader_assignments_class_id_idx";

-- Keep the student's ID, login and historical records. Provision a separate
-- locked account for each legacy leader whose account doubles as a student.
CREATE TEMP TABLE "legacy_class_leaders" ON COMMIT DROP AS
SELECT a.id AS assignment_id, u.id AS student_id,
       gen_random_uuid() AS leader_id, c.code AS class_code
FROM "class_leader_assignments" a
JOIN "users" u ON u.id = a.user_id AND u.role = 'class_leader'
JOIN "classes" c ON c.id = a.class_id
WHERE EXISTS (SELECT 1 FROM "class_students" s WHERE s.student_id = u.id);

INSERT INTO "users" (
  "id", "username", "email", "full_name", "password_hash", "role",
  "is_active", "locked_at", "updated_at"
)
SELECT leader_id, 'lt-' || lower(class_code),
       'lt-' || lower(class_code) || '@apag.edu.vn',
       'Lớp trưởng ' || class_code, '!', 'class_leader',
       false, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
FROM "legacy_class_leaders";

UPDATE "class_leader_assignments" a
SET "user_id" = l.leader_id
FROM "legacy_class_leaders" l
WHERE a.id = l.assignment_id;

UPDATE "users" u
SET "role" = 'student', "session_version" = u.session_version + 1,
    "refresh_token_hash" = NULL, "refresh_token_expires_at" = NULL,
    "updated_at" = CURRENT_TIMESTAMP
FROM "legacy_class_leaders" l
WHERE u.id = l.student_id;

UPDATE "password_reset_tokens" t
SET "used_at" = CURRENT_TIMESTAMP
FROM "legacy_class_leaders" l
WHERE t.user_id = l.student_id AND t.used_at IS NULL;

COMMIT;

-- Rule checks for the cases schema. Nothing is saved: the script ends with ROLLBACK.
\set ON_ERROR_STOP off
BEGIN;

INSERT INTO organisations (id, name) VALUES
  ('11111111-1111-1111-1111-111111111111', 'Infosys'),
  ('22222222-2222-2222-2222-222222222222', 'Wipro');
INSERT INTO users (id, email, password_hash) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'asha@infosys.test', 'x'),
  ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'dev@wipro.test', 'x');
INSERT INTO memberships (organisation_id, user_id, role) VALUES
  ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'reviewer'),
  ('22222222-2222-2222-2222-222222222222', 'dddddddd-dddd-dddd-dddd-dddddddddddd', 'reviewer');
INSERT INTO vendors (id, organisation_id, legal_name, contact_email, added_by) VALUES
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '11111111-1111-1111-1111-111111111111', 'Acme', 'a@acme.test', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
INSERT INTO workflow_templates (id, organisation_id, name, steps) VALUES
  ('e1e1e1e1-e1e1-e1e1-e1e1-e1e1e1e1e1e1', '11111111-1111-1111-1111-111111111111', 'default', '["screening","review"]'),
  ('e2e2e2e2-e2e2-e2e2-e2e2-e2e2e2e2e2e2', '22222222-2222-2222-2222-222222222222', 'default', '[]');

\echo '1 Wipro case using an Infosys vendor (should fail)'
SAVEPOINT t; INSERT INTO cases (organisation_id, vendor_id, workflow_template_id) VALUES
  ('22222222-2222-2222-2222-222222222222', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'e2e2e2e2-e2e2-e2e2-e2e2-e2e2e2e2e2e2'); ROLLBACK TO t;

\echo '2 Infosys case using a Wipro template (should fail)'
SAVEPOINT t; INSERT INTO cases (organisation_id, vendor_id, workflow_template_id) VALUES
  ('11111111-1111-1111-1111-111111111111', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'e2e2e2e2-e2e2-e2e2-e2e2-e2e2e2e2e2e2'); ROLLBACK TO t;

\echo '3 invalid status (should fail)'
SAVEPOINT t; INSERT INTO cases (organisation_id, vendor_id, workflow_template_id, status) VALUES
  ('11111111-1111-1111-1111-111111111111', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'e1e1e1e1-e1e1-e1e1-e1e1-e1e1e1e1e1e1', 'maybe'); ROLLBACK TO t;

\echo '4 first case for the vendor (should succeed)'
INSERT INTO cases (id, organisation_id, vendor_id, workflow_template_id) VALUES
  ('cafecafe-cafe-cafe-cafe-cafecafecafe', '11111111-1111-1111-1111-111111111111', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'e1e1e1e1-e1e1-e1e1-e1e1-e1e1e1e1e1e1');

\echo '5 second open case for the same vendor (should fail)'
SAVEPOINT t; INSERT INTO cases (organisation_id, vendor_id, workflow_template_id) VALUES
  ('11111111-1111-1111-1111-111111111111', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'e1e1e1e1-e1e1-e1e1-e1e1-e1e1e1e1e1e1'); ROLLBACK TO t;

\echo '6 approved without a decider (should fail)'
SAVEPOINT t; UPDATE cases SET status = 'approved' WHERE id = 'cafecafe-cafe-cafe-cafe-cafecafecafe'; ROLLBACK TO t;

\echo '7 decided by someone who is not a member of Infosys (should fail)'
SAVEPOINT t; UPDATE cases SET status = 'approved', decided_by = 'dddddddd-dddd-dddd-dddd-dddddddddddd', decided_at = now()
  WHERE id = 'cafecafe-cafe-cafe-cafe-cafecafecafe'; ROLLBACK TO t;

\echo '8a first reviewer approves using version 1 (should say UPDATE 1)'
UPDATE cases SET status = 'approved', decided_by = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', decided_at = now(), version = version + 1
  WHERE id = 'cafecafe-cafe-cafe-cafe-cafecafecafe' AND version = 1;
\echo '8b second reviewer also used version 1 (should say UPDATE 0: their change is refused)'
UPDATE cases SET status = 'rejected', decided_by = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', decided_at = now(), version = version + 1
  WHERE id = 'cafecafe-cafe-cafe-cafe-cafecafecafe' AND version = 1;

\echo '9 a new case once the old one is closed (should succeed)'
INSERT INTO cases (organisation_id, vendor_id, workflow_template_id) VALUES
  ('11111111-1111-1111-1111-111111111111', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'e1e1e1e1-e1e1-e1e1-e1e1-e1e1e1e1e1e1');

\echo '10 step for a case (should succeed), then the same position again (should fail)'
INSERT INTO case_steps (organisation_id, case_id, position, name) VALUES
  ('11111111-1111-1111-1111-111111111111', 'cafecafe-cafe-cafe-cafe-cafecafecafe', 1, 'screening');
SAVEPOINT t; INSERT INTO case_steps (organisation_id, case_id, position, name) VALUES
  ('11111111-1111-1111-1111-111111111111', 'cafecafe-cafe-cafe-cafe-cafecafecafe', 1, 'review'); ROLLBACK TO t;

\echo '11 template whose steps are not a list (should fail)'
SAVEPOINT t; INSERT INTO workflow_templates (organisation_id, name, steps) VALUES
  ('11111111-1111-1111-1111-111111111111', 'bad', '{"a":1}'); ROLLBACK TO t;

\echo '12 same template name and version twice (should fail)'
SAVEPOINT t; INSERT INTO workflow_templates (organisation_id, name, version, steps) VALUES
  ('11111111-1111-1111-1111-111111111111', 'default', 1, '[]'); ROLLBACK TO t;

ROLLBACK;
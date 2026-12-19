-- Rule checks for the evidence schema. Nothing is saved: the script ends with ROLLBACK.
\set ON_ERROR_STOP off
BEGIN;

INSERT INTO organisations (id, name) VALUES
  ('11111111-1111-1111-1111-111111111111', 'Infosys'),
  ('22222222-2222-2222-2222-222222222222', 'Wipro');
INSERT INTO users (id, email, password_hash) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'asha@infosys.test', 'x');
INSERT INTO vendors (id, organisation_id, legal_name, contact_email, added_by) VALUES
  ('b1b1b1b1-b1b1-b1b1-b1b1-b1b1b1b1b1b1', '11111111-1111-1111-1111-111111111111', 'Acme', 'a@acme.test', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  ('b2b2b2b2-b2b2-b2b2-b2b2-b2b2b2b2b2b2', '11111111-1111-1111-1111-111111111111', 'Globex', 'g@globex.test', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
INSERT INTO workflow_templates (id, organisation_id, name, steps) VALUES
  ('e1e1e1e1-e1e1-e1e1-e1e1-e1e1e1e1e1e1', '11111111-1111-1111-1111-111111111111', 'default', '[]');
INSERT INTO cases (id, organisation_id, vendor_id, workflow_template_id) VALUES
  ('c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', '11111111-1111-1111-1111-111111111111', 'b1b1b1b1-b1b1-b1b1-b1b1-b1b1b1b1b1b1', 'e1e1e1e1-e1e1-e1e1-e1e1-e1e1e1e1e1e1'),
  ('c2c2c2c2-c2c2-c2c2-c2c2-c2c2c2c2c2c2', '11111111-1111-1111-1111-111111111111', 'b2b2b2b2-b2b2-b2b2-b2b2-b2b2b2b2b2b2', 'e1e1e1e1-e1e1-e1e1-e1e1-e1e1e1e1e1e1');

\echo '1 Wipro document attached to an Infosys case (should fail)'
SAVEPOINT t; INSERT INTO documents (organisation_id, case_id, uploaded_by, filename, storage_key, content_type, size_bytes, sha256) VALUES
  ('22222222-2222-2222-2222-222222222222', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'a.pdf', 'k0', 'application/pdf', 10, repeat('a', 64)); ROLLBACK TO t;

\echo '2 empty file (should fail)'
SAVEPOINT t; INSERT INTO documents (organisation_id, case_id, uploaded_by, filename, storage_key, content_type, size_bytes, sha256) VALUES
  ('11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'a.pdf', 'k1', 'application/pdf', 0, repeat('a', 64)); ROLLBACK TO t;

\echo '3 malformed sha256 (should fail)'
SAVEPOINT t; INSERT INTO documents (organisation_id, case_id, uploaded_by, filename, storage_key, content_type, size_bytes, sha256) VALUES
  ('11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'a.pdf', 'k2', 'application/pdf', 10, 'nothex'); ROLLBACK TO t;

\echo '4 valid document (should succeed)'
INSERT INTO documents (organisation_id, case_id, uploaded_by, filename, storage_key, content_type, size_bytes, sha256) VALUES
  ('11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'a.pdf', 'k3', 'application/pdf', 10, repeat('a', 64));

\echo '5 same storage key twice (should fail)'
SAVEPOINT t; INSERT INTO documents (organisation_id, case_id, uploaded_by, filename, storage_key, content_type, size_bytes, sha256) VALUES
  ('11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'b.pdf', 'k3', 'application/pdf', 10, repeat('b', 64)); ROLLBACK TO t;

\echo '6 pending_review with no extracted data (should fail)'
SAVEPOINT t; UPDATE documents SET extraction_status = 'pending_review' WHERE storage_key = 'k3'; ROLLBACK TO t;

\echo '7 extracted data with status pending_review (should succeed)'
UPDATE documents SET extracted = '{"company":"Acme"}', extraction_status = 'pending_review' WHERE storage_key = 'k3';

\echo '8 invalid run trigger (should fail)'
SAVEPOINT t; INSERT INTO screening_runs (organisation_id, case_id, trigger) VALUES
  ('11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'whenever'); ROLLBACK TO t;

\echo '9 run for each case (should succeed)'
INSERT INTO screening_runs (id, organisation_id, case_id, trigger) VALUES
  ('f1f1f1f1-f1f1-f1f1-f1f1-f1f1f1f1f1f1', '11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'submission'),
  ('f2f2f2f2-f2f2-f2f2-f2f2-f2f2f2f2f2f2', '11111111-1111-1111-1111-111111111111', 'c2c2c2c2-c2c2-c2c2-c2c2-c2c2c2c2c2c2', 'submission');

\echo '10 sanctions result for run 1 (should succeed)'
INSERT INTO check_results (organisation_id, case_id, run_id, check_type, outcome) VALUES
  ('11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'f1f1f1f1-f1f1-f1f1-f1f1-f1f1f1f1f1f1', 'sanctions', 'clear');

\echo '11 the same check delivered twice with ON CONFLICT DO NOTHING (should say INSERT 0 0)'
INSERT INTO check_results (organisation_id, case_id, run_id, check_type, outcome) VALUES
  ('11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'f1f1f1f1-f1f1-f1f1-f1f1-f1f1f1f1f1f1', 'sanctions', 'clear')
ON CONFLICT (run_id, check_type) DO NOTHING;

\echo '12 result for case 1 but using the run of case 2 (should fail)'
SAVEPOINT t; INSERT INTO check_results (organisation_id, case_id, run_id, check_type, outcome) VALUES
  ('11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'f2f2f2f2-f2f2-f2f2-f2f2-f2f2f2f2f2f2', 'documents', 'clear'); ROLLBACK TO t;

\echo '13 invalid outcome (should fail)'
SAVEPOINT t; INSERT INTO check_results (organisation_id, case_id, run_id, check_type, outcome) VALUES
  ('11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'f1f1f1f1-f1f1-f1f1-f1f1-f1f1f1f1f1f1', 'documents', 'maybe'); ROLLBACK TO t;

\echo '14 score above 100 (should fail)'
SAVEPOINT t; INSERT INTO risk_scores (organisation_id, case_id, run_id, score, level, reasons) VALUES
  ('11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'f1f1f1f1-f1f1-f1f1-f1f1-f1f1f1f1f1f1', 101, 'high', '[]'); ROLLBACK TO t;

\echo '15 reasons that are not a list (should fail)'
SAVEPOINT t; INSERT INTO risk_scores (organisation_id, case_id, run_id, score, level, reasons) VALUES
  ('11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'f1f1f1f1-f1f1-f1f1-f1f1-f1f1f1f1f1f1', 50, 'medium', '"because"'); ROLLBACK TO t;

\echo '16 first score for run 1 (should succeed)'
INSERT INTO risk_scores (organisation_id, case_id, run_id, score, level, reasons) VALUES
  ('11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'f1f1f1f1-f1f1-f1f1-f1f1-f1f1f1f1f1f1', 20, 'low', '["no sanctions match"]');

\echo '17 second score for the same run (should fail)'
SAVEPOINT t; INSERT INTO risk_scores (organisation_id, case_id, run_id, score, level, reasons) VALUES
  ('11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'f1f1f1f1-f1f1-f1f1-f1f1-f1f1f1f1f1f1', 30, 'low', '[]'); ROLLBACK TO t;

ROLLBACK;
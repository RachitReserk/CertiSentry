-- Rule checks for the audit and messaging schema. Nothing is saved: the script ends with ROLLBACK.
\set ON_ERROR_STOP off
BEGIN;

INSERT INTO organisations (id, name) VALUES
  ('11111111-1111-1111-1111-111111111111', 'Infosys'),
  ('22222222-2222-2222-2222-222222222222', 'Wipro');
INSERT INTO users (id, email, password_hash) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'asha@infosys.test', 'x');
INSERT INTO vendors (id, organisation_id, legal_name, contact_email, added_by) VALUES
  ('b1b1b1b1-b1b1-b1b1-b1b1-b1b1b1b1b1b1', '11111111-1111-1111-1111-111111111111', 'Acme', 'a@acme.test', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
INSERT INTO workflow_templates (id, organisation_id, name, steps) VALUES
  ('e1e1e1e1-e1e1-e1e1-e1e1-e1e1e1e1e1e1', '11111111-1111-1111-1111-111111111111', 'default', '[]');
INSERT INTO cases (id, organisation_id, vendor_id, workflow_template_id) VALUES
  ('c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', '11111111-1111-1111-1111-111111111111', 'b1b1b1b1-b1b1-b1b1-b1b1-b1b1b1b1b1b1', 'e1e1e1e1-e1e1-e1e1-e1e1-e1e1e1e1e1e1');

\echo '1 audit entries, one with a case and one without (should succeed)'
INSERT INTO audit_log (organisation_id, case_id, actor_user_id, action) VALUES
  ('11111111-1111-1111-1111-111111111111', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'case.created'),
  ('11111111-1111-1111-1111-111111111111', NULL, 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'vendor.invited');

\echo '2 Wipro audit entry pointing at an Infosys case (should fail)'
SAVEPOINT t; INSERT INTO audit_log (organisation_id, case_id, action) VALUES
  ('22222222-2222-2222-2222-222222222222', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'case.created'); ROLLBACK TO t;

\echo '3 empty action (should fail)'
SAVEPOINT t; INSERT INTO audit_log (organisation_id, action) VALUES
  ('11111111-1111-1111-1111-111111111111', ''); ROLLBACK TO t;

\echo '4 UPDATE of the audit log (should fail)'
SAVEPOINT t; UPDATE audit_log SET action = 'edited'; ROLLBACK TO t;

\echo '5 DELETE from the audit log (should fail)'
SAVEPOINT t; DELETE FROM audit_log; ROLLBACK TO t;

\echo '6 TRUNCATE of the audit log (should fail)'
SAVEPOINT t; TRUNCATE audit_log; ROLLBACK TO t;

\echo '7 outbox event (should succeed)'
INSERT INTO outbox_events (topic, key, payload) VALUES ('case.submitted', 'c1c1c1c1', '{"case_id":"c1c1c1c1"}');

\echo '8 outbox event with an empty topic (should fail)'
SAVEPOINT t; INSERT INTO outbox_events (topic, key, payload) VALUES ('', 'k', '{}'); ROLLBACK TO t;

\echo '9 outbox payload that is not an object (should fail)'
SAVEPOINT t; INSERT INTO outbox_events (topic, key, payload) VALUES ('t', 'k', '[1,2]'); ROLLBACK TO t;

\echo '10 event and data change in one transaction: the data change fails, so the event must vanish (count should be 0)'
SAVEPOINT t;
INSERT INTO outbox_events (topic, key, payload) VALUES ('demo.atomic', 'k', '{}');
INSERT INTO cases (organisation_id, vendor_id, workflow_template_id) VALUES
  ('11111111-1111-1111-1111-111111111111', 'b1b1b1b1-b1b1-b1b1-b1b1-b1b1b1b1b1b1', 'e1e1e1e1-e1e1-e1e1-e1e1-e1e1e1e1e1e1');
ROLLBACK TO t;
SELECT count(*) AS demo_events_left FROM outbox_events WHERE topic = 'demo.atomic';

\echo '11 a consumer claims an event: first claim returns a row, redelivery returns nothing'
INSERT INTO processed_events (consumer, event_id) VALUES ('screening', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee')
  ON CONFLICT DO NOTHING RETURNING event_id;
INSERT INTO processed_events (consumer, event_id) VALUES ('screening', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee')
  ON CONFLICT DO NOTHING RETURNING event_id;

\echo '12 a different consumer may process the same event (should succeed)'
INSERT INTO processed_events (consumer, event_id) VALUES ('webhooks', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee')
  ON CONFLICT DO NOTHING RETURNING event_id;

ROLLBACK;
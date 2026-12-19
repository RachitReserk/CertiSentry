-- Rule checks for the identity schema. Nothing is saved: the script ends with ROLLBACK.
-- Lines marked "should fail" must print an ERROR. Lines marked "should succeed" must not.
\set ON_ERROR_STOP off
BEGIN;

INSERT INTO organisations (id, name) VALUES
  ('11111111-1111-1111-1111-111111111111', 'Infosys'),
  ('22222222-2222-2222-2222-222222222222', 'Wipro');
INSERT INTO users (id, email, password_hash) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'asha@infosys.test', 'x');
INSERT INTO vendors (id, organisation_id, legal_name, contact_email, added_by) VALUES
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '11111111-1111-1111-1111-111111111111',
   'Acme', 'a@acme.test', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
INSERT INTO memberships (organisation_id, user_id, role) VALUES
  ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'admin');

\echo '1 same email in a different case (should fail)'
SAVEPOINT t; INSERT INTO users (email, password_hash) VALUES ('ASHA@Infosys.test', 'x'); ROLLBACK TO t;

\echo '2 user with no way to log in (should fail)'
SAVEPOINT t; INSERT INTO users (email) VALUES ('nobody@x.test'); ROLLBACK TO t;

\echo '3 second role for the same user in the same organisation (should fail)'
SAVEPOINT t; INSERT INTO memberships (organisation_id, user_id, role) VALUES
  ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'reviewer'); ROLLBACK TO t;

\echo '4 invalid role (should fail)'
SAVEPOINT t; INSERT INTO memberships (organisation_id, user_id, role) VALUES
  ('22222222-2222-2222-2222-222222222222', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'boss'); ROLLBACK TO t;

\echo '5 vendor role without a vendor (should fail)'
SAVEPOINT t; INSERT INTO memberships (organisation_id, user_id, role) VALUES
  ('22222222-2222-2222-2222-222222222222', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'vendor'); ROLLBACK TO t;

\echo '6 admin role with a vendor attached (should fail)'
SAVEPOINT t; INSERT INTO memberships (organisation_id, user_id, role, vendor_id) VALUES
  ('22222222-2222-2222-2222-222222222222', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'admin',
   'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'); ROLLBACK TO t;

\echo '7 Wipro membership pointing at an Infosys vendor (should fail)'
SAVEPOINT t; INSERT INTO memberships (organisation_id, user_id, role, vendor_id) VALUES
  ('22222222-2222-2222-2222-222222222222', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'vendor',
   'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'); ROLLBACK TO t;

\echo '8 first invitation (should succeed)'
INSERT INTO invitations (organisation_id, email, role, token_hash, expires_at, sent_by) VALUES
  ('11111111-1111-1111-1111-111111111111', 'n@x.test', 'reviewer', 'tok1',
   now() + interval '7 days', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

\echo '9 second invitation with the same token (should fail)'
SAVEPOINT t; INSERT INTO invitations (organisation_id, email, role, token_hash, expires_at, sent_by) VALUES
  ('11111111-1111-1111-1111-111111111111', 'm@x.test', 'reviewer', 'tok1',
   now() + interval '7 days', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'); ROLLBACK TO t;

\echo '10 one consultant, two organisations (should succeed, 2 rows)'
INSERT INTO users (id, email, password_hash) VALUES ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'sam@consult.test', 'x');
INSERT INTO memberships (organisation_id, user_id, role) VALUES
  ('11111111-1111-1111-1111-111111111111', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'reviewer'),
  ('22222222-2222-2222-2222-222222222222', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'admin');
SELECT o.name, m.role FROM memberships m JOIN organisations o ON o.id = m.organisation_id
WHERE m.user_id = 'cccccccc-cccc-cccc-cccc-cccccccccccc' ORDER BY o.name;

ROLLBACK;
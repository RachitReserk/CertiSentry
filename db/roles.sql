\set ON_ERROR_STOP on
\getenv owner_password OWNER_PASSWORD
\getenv app_password APP_PASSWORD

BEGIN;

CREATE ROLE certisentry_owner LOGIN PASSWORD :'owner_password';
CREATE ROLE certisentry_app LOGIN PASSWORD :'app_password';

REVOKE ALL ON DATABASE certisentry FROM PUBLIC;
GRANT CONNECT ON DATABASE certisentry TO certisentry_owner, certisentry_app;

CREATE SCHEMA app AUTHORIZATION certisentry_owner;
GRANT USAGE ON SCHEMA app TO certisentry_app;

ALTER DEFAULT PRIVILEGES FOR ROLE certisentry_owner IN SCHEMA app
    GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO certisentry_app;
ALTER DEFAULT PRIVILEGES FOR ROLE certisentry_owner IN SCHEMA app
    GRANT USAGE, SELECT ON SEQUENCES TO certisentry_app;

ALTER ROLE certisentry_owner IN DATABASE certisentry SET search_path = app;
ALTER ROLE certisentry_app   IN DATABASE certisentry SET search_path = app;

COMMIT;
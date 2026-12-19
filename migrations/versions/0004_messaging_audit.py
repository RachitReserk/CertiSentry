"""messaging and audit: audit_log, outbox_events, processed_events"""
from alembic import op

revision = "0004"
down_revision = "0003"


def upgrade() -> None:
    op.execute("""
    CREATE TABLE audit_log (
        id               bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
        organisation_id  uuid NOT NULL REFERENCES organisations (id),
        case_id          uuid,
        actor_user_id    uuid REFERENCES users (id),
        action           text NOT NULL,
        details          jsonb NOT NULL DEFAULT '{}',
        created_at       timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT audit_log_action_not_empty CHECK (length(action) > 0),
        FOREIGN KEY (organisation_id, case_id) REFERENCES cases (organisation_id, id)
    );
    CREATE INDEX audit_log_case_idx ON audit_log (case_id, id);
    CREATE INDEX audit_log_org_idx ON audit_log (organisation_id, id);

    -- Append-only: the application role may not change history, and a trigger
    -- blocks changes from any other role too (the table owner can still disable it).
    REVOKE UPDATE, DELETE ON audit_log FROM certisentry_app;

    CREATE FUNCTION forbid_audit_change() RETURNS trigger LANGUAGE plpgsql AS $$
    BEGIN
        RAISE EXCEPTION 'audit_log is append-only';
    END $$;
    CREATE TRIGGER audit_log_append_only
        BEFORE UPDATE OR DELETE OR TRUNCATE ON audit_log
        FOR EACH STATEMENT EXECUTE FUNCTION forbid_audit_change();

    CREATE TABLE outbox_events (
        id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        seq           bigint GENERATED ALWAYS AS IDENTITY UNIQUE,
        topic         text NOT NULL,
        key           text NOT NULL,
        payload       jsonb NOT NULL,
        created_at    timestamptz NOT NULL DEFAULT now(),
        published_at  timestamptz,
        CONSTRAINT outbox_events_topic_not_empty CHECK (length(topic) > 0),
        CONSTRAINT outbox_events_key_not_empty CHECK (length(key) > 0),
        CONSTRAINT outbox_events_payload_is_object CHECK (jsonb_typeof(payload) = 'object')
    );
    CREATE INDEX outbox_events_unpublished_idx ON outbox_events (seq)
        WHERE published_at IS NULL;

    CREATE TABLE processed_events (
        consumer      text NOT NULL,
        event_id      uuid NOT NULL,
        processed_at  timestamptz NOT NULL DEFAULT now(),
        PRIMARY KEY (consumer, event_id)
    );
    """)


def downgrade() -> None:
    op.execute("""
    DROP TABLE processed_events;
    DROP TABLE outbox_events;
    DROP TABLE audit_log;
    DROP FUNCTION forbid_audit_change();
    """)
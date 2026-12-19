"""cases: workflow_templates, cases, case_steps"""
from alembic import op

revision = "0002"
down_revision = "0001"


def upgrade() -> None:
    op.execute("""
    CREATE TABLE workflow_templates (
        id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organisation_id  uuid NOT NULL REFERENCES organisations (id),
        name             text NOT NULL,
        version          integer NOT NULL DEFAULT 1,
        steps            jsonb NOT NULL,
        created_at       timestamptz NOT NULL DEFAULT now(),
        UNIQUE (organisation_id, id),
        UNIQUE (organisation_id, name, version),
        CONSTRAINT workflow_templates_steps_is_array CHECK (jsonb_typeof(steps) = 'array'),
        CONSTRAINT workflow_templates_version_positive CHECK (version >= 1)
    );

    CREATE TABLE cases (
        id                    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organisation_id       uuid NOT NULL REFERENCES organisations (id),
        vendor_id             uuid NOT NULL,
        workflow_template_id  uuid NOT NULL,
        status                text NOT NULL DEFAULT 'invited',
        submission            jsonb,
        version               integer NOT NULL DEFAULT 1,
        decided_by            uuid,
        decided_at            timestamptz,
        created_at            timestamptz NOT NULL DEFAULT now(),
        updated_at            timestamptz NOT NULL DEFAULT now(),
        UNIQUE (organisation_id, id),
        CONSTRAINT cases_status_valid CHECK (
            status IN ('invited', 'submitted', 'screening', 'in_review', 'approved', 'rejected')),
        CONSTRAINT cases_decision_pair CHECK ((decided_by IS NULL) = (decided_at IS NULL)),
        CONSTRAINT cases_decision_matches_status CHECK (
            (status IN ('approved', 'rejected')) = (decided_by IS NOT NULL)),
        FOREIGN KEY (organisation_id, vendor_id)
            REFERENCES vendors (organisation_id, id),
        FOREIGN KEY (organisation_id, workflow_template_id)
            REFERENCES workflow_templates (organisation_id, id),
        FOREIGN KEY (organisation_id, decided_by)
            REFERENCES memberships (organisation_id, user_id)
    );
    CREATE UNIQUE INDEX cases_one_open_per_vendor_key ON cases (vendor_id)
        WHERE status NOT IN ('approved', 'rejected');
    CREATE INDEX cases_org_status_created_idx ON cases (organisation_id, status, created_at);

    CREATE TABLE case_steps (
        id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organisation_id  uuid NOT NULL REFERENCES organisations (id),
        case_id          uuid NOT NULL,
        position         integer NOT NULL,
        name             text NOT NULL,
        status           text NOT NULL DEFAULT 'pending',
        UNIQUE (case_id, position),
        CONSTRAINT case_steps_position_positive CHECK (position >= 1),
        CONSTRAINT case_steps_status_valid CHECK (status IN ('pending', 'done', 'skipped')),
        FOREIGN KEY (organisation_id, case_id) REFERENCES cases (organisation_id, id)
    );
    """)


def downgrade() -> None:
    op.execute("""
    DROP TABLE case_steps;
    DROP TABLE cases;
    DROP TABLE workflow_templates;
    """)
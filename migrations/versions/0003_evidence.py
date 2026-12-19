"""evidence: screening_runs, documents, check_results, risk_scores"""
from alembic import op

revision = "0003"
down_revision = "0002"


def upgrade() -> None:
    op.execute("""
    CREATE TABLE screening_runs (
        id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organisation_id  uuid NOT NULL REFERENCES organisations (id),
        case_id          uuid NOT NULL,
        trigger          text NOT NULL,
        created_at       timestamptz NOT NULL DEFAULT now(),
        completed_at     timestamptz,
        UNIQUE (case_id, id),
        CONSTRAINT screening_runs_trigger_valid CHECK (trigger IN ('submission', 'scheduled', 'manual')),
        FOREIGN KEY (organisation_id, case_id) REFERENCES cases (organisation_id, id)
    );
    CREATE INDEX screening_runs_case_created_idx ON screening_runs (case_id, created_at);

    CREATE TABLE documents (
        id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organisation_id    uuid NOT NULL REFERENCES organisations (id),
        case_id            uuid NOT NULL,
        uploaded_by        uuid NOT NULL REFERENCES users (id),
        filename           text NOT NULL,
        storage_key        text NOT NULL UNIQUE,
        content_type       text NOT NULL,
        size_bytes         bigint NOT NULL,
        sha256             text NOT NULL,
        extracted          jsonb,
        extraction_status  text NOT NULL DEFAULT 'none',
        created_at         timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT documents_size_positive CHECK (size_bytes > 0),
        CONSTRAINT documents_sha256_format CHECK (sha256 ~ '^[0-9a-f]{64}$'),
        CONSTRAINT documents_extraction_status_valid CHECK (
            extraction_status IN ('none', 'pending_review', 'confirmed', 'rejected')),
        CONSTRAINT documents_extraction_matches_data CHECK (
            (extraction_status = 'none') = (extracted IS NULL)),
        FOREIGN KEY (organisation_id, case_id) REFERENCES cases (organisation_id, id)
    );
    CREATE INDEX documents_case_idx ON documents (case_id);

    CREATE TABLE check_results (
        id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organisation_id  uuid NOT NULL REFERENCES organisations (id),
        case_id          uuid NOT NULL,
        run_id           uuid NOT NULL,
        check_type       text NOT NULL,
        outcome          text NOT NULL,
        details          jsonb NOT NULL DEFAULT '{}',
        created_at       timestamptz NOT NULL DEFAULT now(),
        UNIQUE (run_id, check_type),
        CONSTRAINT check_results_type_valid CHECK (check_type IN ('sanctions', 'documents')),
        CONSTRAINT check_results_outcome_valid CHECK (outcome IN ('clear', 'match', 'error')),
        FOREIGN KEY (organisation_id, case_id) REFERENCES cases (organisation_id, id),
        FOREIGN KEY (case_id, run_id) REFERENCES screening_runs (case_id, id)
    );

    CREATE TABLE risk_scores (
        id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organisation_id  uuid NOT NULL REFERENCES organisations (id),
        case_id          uuid NOT NULL,
        run_id           uuid NOT NULL UNIQUE,
        score            integer NOT NULL,
        level            text NOT NULL,
        reasons          jsonb NOT NULL,
        created_at       timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT risk_scores_score_range CHECK (score BETWEEN 0 AND 100),
        CONSTRAINT risk_scores_level_valid CHECK (level IN ('low', 'medium', 'high')),
        CONSTRAINT risk_scores_reasons_is_array CHECK (jsonb_typeof(reasons) = 'array'),
        FOREIGN KEY (organisation_id, case_id) REFERENCES cases (organisation_id, id),
        FOREIGN KEY (case_id, run_id) REFERENCES screening_runs (case_id, id)
    );
    CREATE INDEX risk_scores_case_created_idx ON risk_scores (case_id, created_at);
    """)


def downgrade() -> None:
    op.execute("""
    DROP TABLE risk_scores;
    DROP TABLE check_results;
    DROP TABLE documents;
    DROP TABLE screening_runs;
    """)
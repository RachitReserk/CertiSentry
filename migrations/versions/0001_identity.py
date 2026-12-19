"""identity: organisations, users, vendors, memberships, invitations"""
from alembic import op

revision = "0001"
down_revision = None


def upgrade() -> None:
    op.execute("""
    CREATE TABLE organisations (
        id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        name        text NOT NULL,
        created_at  timestamptz NOT NULL DEFAULT now()
    );

    CREATE TABLE users (
        id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        email           text NOT NULL,
        password_hash   text,
        google_sub      text UNIQUE,
        is_super_admin  boolean NOT NULL DEFAULT false,
        created_at      timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT users_has_login CHECK (password_hash IS NOT NULL OR google_sub IS NOT NULL)
    );
    CREATE UNIQUE INDEX users_email_lower_key ON users (lower(email));

    CREATE TABLE vendors (
        id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organisation_id  uuid NOT NULL REFERENCES organisations (id),
        legal_name       text NOT NULL,
        country          text,
        contact_email    text NOT NULL,
        added_by         uuid NOT NULL REFERENCES users (id),
        created_at       timestamptz NOT NULL DEFAULT now(),
        UNIQUE (organisation_id, id)
    );
    CREATE INDEX vendors_org_created_idx ON vendors (organisation_id, created_at);

    CREATE TABLE memberships (
        organisation_id  uuid NOT NULL REFERENCES organisations (id),
        user_id          uuid NOT NULL REFERENCES users (id),
        role             text NOT NULL,
        vendor_id        uuid,
        created_at       timestamptz NOT NULL DEFAULT now(),
        PRIMARY KEY (organisation_id, user_id),
        CONSTRAINT memberships_role_valid CHECK (role IN ('admin', 'reviewer', 'vendor')),
        CONSTRAINT memberships_vendor_link CHECK ((role = 'vendor') = (vendor_id IS NOT NULL)),
        FOREIGN KEY (organisation_id, vendor_id) REFERENCES vendors (organisation_id, id)
    );
    CREATE INDEX memberships_user_idx ON memberships (user_id);

    CREATE TABLE invitations (
        id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        organisation_id  uuid NOT NULL REFERENCES organisations (id),
        email            text NOT NULL,
        role             text NOT NULL,
        vendor_id        uuid,
        token_hash       text NOT NULL UNIQUE,
        expires_at       timestamptz NOT NULL,
        accepted_at      timestamptz,
        sent_by          uuid NOT NULL REFERENCES users (id),
        created_at       timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT invitations_role_valid CHECK (role IN ('admin', 'reviewer', 'vendor')),
        CONSTRAINT invitations_vendor_link CHECK ((role = 'vendor') = (vendor_id IS NOT NULL)),
        FOREIGN KEY (organisation_id, vendor_id) REFERENCES vendors (organisation_id, id)
    );
    """)


def downgrade() -> None:
    op.execute("""
    DROP TABLE invitations;
    DROP TABLE memberships;
    DROP TABLE vendors;
    DROP TABLE users;
    DROP TABLE organisations;
    """)
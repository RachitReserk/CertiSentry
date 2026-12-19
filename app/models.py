"""SQLAlchemy models. The SQL migrations are the source of truth for the schema;
tests/test_schema_drift.py fails if these classes and the migrated database disagree.

Not repeated here, because the database enforces them and db/checks/ tests them:
check constraints, unique constraints, indexes and triggers.
"""
import uuid
from datetime import datetime

from sqlalchemy import (
    BigInteger, DateTime, ForeignKey, ForeignKeyConstraint, Identity, Text, Uuid, func, text,
)
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column


class Base(DeclarativeBase):
    type_annotation_map = {
        str: Text,
        uuid.UUID: Uuid,
        datetime: DateTime(timezone=True),
        dict: JSONB,
        list: JSONB,
    }


def uuid_pk():
    return mapped_column(primary_key=True, server_default=text("gen_random_uuid()"))


def created_at():
    return mapped_column(server_default=func.now())


def org_fk():
    return mapped_column(ForeignKey("organisations.id"))


# ---------- identity ----------

class Organisation(Base):
    __tablename__ = "organisations"
    id: Mapped[uuid.UUID] = uuid_pk()
    name: Mapped[str]
    created_at: Mapped[datetime] = created_at()


class User(Base):
    __tablename__ = "users"
    id: Mapped[uuid.UUID] = uuid_pk()
    email: Mapped[str]
    password_hash: Mapped[str | None]
    google_sub: Mapped[str | None]
    is_super_admin: Mapped[bool] = mapped_column(server_default=text("false"))
    created_at: Mapped[datetime] = created_at()


class Vendor(Base):
    __tablename__ = "vendors"
    id: Mapped[uuid.UUID] = uuid_pk()
    organisation_id: Mapped[uuid.UUID] = org_fk()
    legal_name: Mapped[str]
    country: Mapped[str | None]
    contact_email: Mapped[str]
    added_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    created_at: Mapped[datetime] = created_at()


class Membership(Base):
    __tablename__ = "memberships"
    organisation_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("organisations.id"), primary_key=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"), primary_key=True)
    role: Mapped[str]
    vendor_id: Mapped[uuid.UUID | None]
    created_at: Mapped[datetime] = created_at()
    __table_args__ = (
        ForeignKeyConstraint(["organisation_id", "vendor_id"],
                             ["vendors.organisation_id", "vendors.id"]),
    )


class Invitation(Base):
    __tablename__ = "invitations"
    id: Mapped[uuid.UUID] = uuid_pk()
    organisation_id: Mapped[uuid.UUID] = org_fk()
    email: Mapped[str]
    role: Mapped[str]
    vendor_id: Mapped[uuid.UUID | None]
    token_hash: Mapped[str]
    expires_at: Mapped[datetime]
    accepted_at: Mapped[datetime | None]
    sent_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    created_at: Mapped[datetime] = created_at()
    __table_args__ = (
        ForeignKeyConstraint(["organisation_id", "vendor_id"],
                             ["vendors.organisation_id", "vendors.id"]),
    )


# ---------- workflow ----------

class WorkflowTemplate(Base):
    __tablename__ = "workflow_templates"
    id: Mapped[uuid.UUID] = uuid_pk()
    organisation_id: Mapped[uuid.UUID] = org_fk()
    name: Mapped[str]
    version: Mapped[int] = mapped_column(server_default=text("1"))
    steps: Mapped[list]
    created_at: Mapped[datetime] = created_at()


class Case(Base):
    __tablename__ = "cases"
    id: Mapped[uuid.UUID] = uuid_pk()
    organisation_id: Mapped[uuid.UUID] = org_fk()
    vendor_id: Mapped[uuid.UUID]
    workflow_template_id: Mapped[uuid.UUID]
    status: Mapped[str] = mapped_column(server_default=text("'invited'"))
    submission: Mapped[dict | None]
    version: Mapped[int] = mapped_column(server_default=text("1"))
    decided_by: Mapped[uuid.UUID | None]
    decided_at: Mapped[datetime | None]
    created_at: Mapped[datetime] = created_at()
    updated_at: Mapped[datetime] = mapped_column(server_default=func.now())
    # Optimistic locking: an UPDATE only succeeds if the version is unchanged,
    # otherwise SQLAlchemy raises StaleDataError (the API turns this into a 409).
    __mapper_args__ = {"version_id_col": version}
    __table_args__ = (
        ForeignKeyConstraint(["organisation_id", "vendor_id"],
                             ["vendors.organisation_id", "vendors.id"]),
        ForeignKeyConstraint(["organisation_id", "workflow_template_id"],
                             ["workflow_templates.organisation_id", "workflow_templates.id"]),
        ForeignKeyConstraint(["organisation_id", "decided_by"],
                             ["memberships.organisation_id", "memberships.user_id"]),
    )


class CaseStep(Base):
    __tablename__ = "case_steps"
    id: Mapped[uuid.UUID] = uuid_pk()
    organisation_id: Mapped[uuid.UUID] = org_fk()
    case_id: Mapped[uuid.UUID]
    position: Mapped[int]
    name: Mapped[str]
    status: Mapped[str] = mapped_column(server_default=text("'pending'"))
    __table_args__ = (
        ForeignKeyConstraint(["organisation_id", "case_id"],
                             ["cases.organisation_id", "cases.id"]),
    )


# ---------- evidence ----------

class ScreeningRun(Base):
    __tablename__ = "screening_runs"
    id: Mapped[uuid.UUID] = uuid_pk()
    organisation_id: Mapped[uuid.UUID] = org_fk()
    case_id: Mapped[uuid.UUID]
    trigger: Mapped[str]
    created_at: Mapped[datetime] = created_at()
    completed_at: Mapped[datetime | None]
    __table_args__ = (
        ForeignKeyConstraint(["organisation_id", "case_id"],
                             ["cases.organisation_id", "cases.id"]),
    )


class Document(Base):
    __tablename__ = "documents"
    id: Mapped[uuid.UUID] = uuid_pk()
    organisation_id: Mapped[uuid.UUID] = org_fk()
    case_id: Mapped[uuid.UUID]
    uploaded_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    filename: Mapped[str]
    storage_key: Mapped[str]
    content_type: Mapped[str]
    size_bytes: Mapped[int] = mapped_column(BigInteger)
    sha256: Mapped[str]
    extracted: Mapped[dict | None]
    extraction_status: Mapped[str] = mapped_column(server_default=text("'none'"))
    created_at: Mapped[datetime] = created_at()
    __table_args__ = (
        ForeignKeyConstraint(["organisation_id", "case_id"],
                             ["cases.organisation_id", "cases.id"]),
    )


class CheckResult(Base):
    __tablename__ = "check_results"
    id: Mapped[uuid.UUID] = uuid_pk()
    organisation_id: Mapped[uuid.UUID] = org_fk()
    case_id: Mapped[uuid.UUID]
    run_id: Mapped[uuid.UUID]
    check_type: Mapped[str]
    outcome: Mapped[str]
    details: Mapped[dict] = mapped_column(server_default=text("'{}'"))
    created_at: Mapped[datetime] = created_at()
    __table_args__ = (
        ForeignKeyConstraint(["organisation_id", "case_id"],
                             ["cases.organisation_id", "cases.id"]),
        ForeignKeyConstraint(["case_id", "run_id"],
                             ["screening_runs.case_id", "screening_runs.id"]),
    )


class RiskScore(Base):
    __tablename__ = "risk_scores"
    id: Mapped[uuid.UUID] = uuid_pk()
    organisation_id: Mapped[uuid.UUID] = org_fk()
    case_id: Mapped[uuid.UUID]
    run_id: Mapped[uuid.UUID]
    score: Mapped[int]
    level: Mapped[str]
    reasons: Mapped[list]
    created_at: Mapped[datetime] = created_at()
    __table_args__ = (
        ForeignKeyConstraint(["organisation_id", "case_id"],
                             ["cases.organisation_id", "cases.id"]),
        ForeignKeyConstraint(["case_id", "run_id"],
                             ["screening_runs.case_id", "screening_runs.id"]),
    )


# ---------- audit and messaging ----------

class AuditLog(Base):
    __tablename__ = "audit_log"
    id: Mapped[int] = mapped_column(BigInteger, Identity(always=True), primary_key=True)
    organisation_id: Mapped[uuid.UUID] = org_fk()
    case_id: Mapped[uuid.UUID | None]
    actor_user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    action: Mapped[str]
    details: Mapped[dict] = mapped_column(server_default=text("'{}'"))
    created_at: Mapped[datetime] = created_at()
    __table_args__ = (
        ForeignKeyConstraint(["organisation_id", "case_id"],
                             ["cases.organisation_id", "cases.id"]),
    )


class OutboxEvent(Base):
    __tablename__ = "outbox_events"
    id: Mapped[uuid.UUID] = uuid_pk()
    seq: Mapped[int] = mapped_column(BigInteger, Identity(always=True))
    topic: Mapped[str]
    key: Mapped[str]
    payload: Mapped[dict]
    created_at: Mapped[datetime] = created_at()
    published_at: Mapped[datetime | None]


class ProcessedEvent(Base):
    __tablename__ = "processed_events"
    consumer: Mapped[str] = mapped_column(primary_key=True)
    event_id: Mapped[uuid.UUID] = mapped_column(primary_key=True)
    processed_at: Mapped[datetime] = created_at()
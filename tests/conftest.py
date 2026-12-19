import os

import pytest
from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.models import (
    Case, Membership, Organisation, User, Vendor, WorkflowTemplate,
)


@pytest.fixture(scope="session")
def engine():
    engine = create_engine(os.environ["APP_DATABASE_URL"])
    yield engine
    engine.dispose()


@pytest.fixture
def connection(engine):
    """One connection whose transaction is rolled back after each test."""
    with engine.connect() as conn:
        outer = conn.begin()
        yield conn
        outer.rollback()


@pytest.fixture
def session(connection):
    """A session inside the test transaction; commit() only releases a savepoint."""
    with Session(bind=connection, join_transaction_mode="create_savepoint") as s:
        yield s


@pytest.fixture
def make_case(session):
    """Builds an organisation, a reviewer, a vendor, a template and one case."""
    def make(suffix="a"):
        org = Organisation(name=f"org-{suffix}")
        user = User(email=f"reviewer-{suffix}@example.test", password_hash="x")
        session.add_all([org, user])
        session.flush()
        session.add(Membership(organisation_id=org.id, user_id=user.id, role="reviewer"))
        vendor = Vendor(organisation_id=org.id, legal_name="Acme",
                        contact_email="a@acme.test", added_by=user.id)
        template = WorkflowTemplate(organisation_id=org.id, name="default", steps=[])
        session.add_all([vendor, template])
        session.flush()
        case = Case(organisation_id=org.id, vendor_id=vendor.id, workflow_template_id=template.id)
        session.add(case)
        session.flush()
        return org, user, vendor, template, case
    return make
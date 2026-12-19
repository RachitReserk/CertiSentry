import pytest
from sqlalchemy import func, select, text, update
from sqlalchemy.exc import DBAPIError, IntegrityError
from sqlalchemy.orm.exc import StaleDataError

from app.models import AuditLog, Case, OutboxEvent


def test_a_case_can_be_saved_and_read_back(session, make_case):
    org, _, vendor, _, case = make_case()
    found = session.scalars(select(Case).where(Case.organisation_id == org.id)).one()
    assert found.id == case.id
    assert found.vendor_id == vendor.id
    assert found.status == "invited"     # default set by the database
    assert found.version == 1


def test_second_reviewer_cannot_overwrite_the_first(session, make_case):
    _, _, _, _, case = make_case()
    loaded = session.get(Case, case.id)            # reviewer B opens the case at version 1
    session.execute(text(                          # reviewer A saves a change first
        "UPDATE cases SET status = 'screening', version = version + 1 WHERE id = :id"),
        {"id": case.id})
    loaded.status = "in_review"                    # reviewer B saves using the old version
    with pytest.raises(StaleDataError):
        session.flush()


def test_one_open_case_per_vendor_is_enforced_through_the_orm(session, make_case):
    org, _, vendor, template, _ = make_case()
    with pytest.raises(IntegrityError):
        session.add(Case(organisation_id=org.id, vendor_id=vendor.id,
                         workflow_template_id=template.id))
        session.flush()


def test_event_is_discarded_when_the_data_change_fails(session, make_case):
    org, _, vendor, template, _ = make_case()
    with pytest.raises(IntegrityError):
        with session.begin_nested():            # one atomic unit
            session.add(OutboxEvent(topic="demo.atomic", key="k", payload={}))
            session.add(Case(organisation_id=org.id, vendor_id=vendor.id,
                             workflow_template_id=template.id))   # second open case: fails
            session.flush()
    left = session.scalar(select(func.count()).select_from(OutboxEvent)
                          .where(OutboxEvent.topic == "demo.atomic"))
    assert left == 0


def test_the_app_role_can_add_but_not_change_audit_entries(session, make_case):
    org, user, _, _, case = make_case()
    session.add(AuditLog(organisation_id=org.id, case_id=case.id,
                         actor_user_id=user.id, action="case.created"))
    session.flush()
    with pytest.raises(DBAPIError, match="permission denied"):
        with session.begin_nested():
            session.execute(update(AuditLog).values(action="edited"))
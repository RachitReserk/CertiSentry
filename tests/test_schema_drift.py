"""Fails if app/models.py and the migrated database describe different tables."""
from alembic.autogenerate import compare_metadata
from alembic.migration import MigrationContext
from sqlalchemy import Column, MetaData, Text

from app.models import Base


def ignore(obj, name, type_, reflected, compare_to):
    if type_ == "table" and name == "alembic_version":
        return False
    # Indexes and unique constraints are enforced by the migrations and tested in db/checks/.
    return type_ not in ("index", "unique_constraint")


def differences(connection, metadata):
    context = MigrationContext.configure(
        connection, opts={"compare_type": True, "include_object": ignore})
    return compare_metadata(context, metadata)


def test_models_match_the_migrated_database(connection):
    assert differences(connection, Base.metadata) == []


def test_the_check_really_notices_a_difference(connection):
    """Guards the guard: add a column that does not exist and expect it to be reported."""
    copy = MetaData()
    for table in Base.metadata.sorted_tables:
        table.to_metadata(copy)
    copy.tables["organisations"].append_column(Column("ghost", Text))
    assert any(change[0] == "add_column" for change in differences(connection, copy))
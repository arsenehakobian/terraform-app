"""Database connection: one engine for the app, one session per request."""

from collections.abc import Iterator
from typing import Annotated

from fastapi import Depends
from sqlmodel import Session, create_engine

from config import Settings

# The engine holds a pool of open connections, so create it only once.
# pool_pre_ping tests a connection before using it, so a database restart
# doesn't cause errors afterwards.
engine = create_engine(Settings().database_url, pool_pre_ping=True)


def get_session() -> Iterator[Session]:
    """Open a session for one request and close it when the request ends."""
    with Session(engine) as session:
        yield session


SessionDep = Annotated[Session, Depends(get_session)]

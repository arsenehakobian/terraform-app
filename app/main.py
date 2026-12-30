"""Uptime monitor API.

The API only stores monitors and reads results. The worker does the checking.

The endpoints use plain `def` because the database driver is synchronous.
FastAPI runs them in threads. Inside `async def`, every query would block the
event loop, and with it all other requests.
"""

from typing import Annotated

from fastapi import FastAPI, HTTPException, Query
from sqlmodel import SQLModel, col, select

from db import SessionDep
from models import Check, Monitor, MonitorCreate

app = FastAPI(title="Uptime Monitor")


class MonitorStatus(SQLModel):
    """A monitor with its most recent check, or None if it has none yet."""

    monitor: Monitor
    latest_check: Check | None


@app.get("/health")
def health() -> dict[str, str]:
    """Answer the load balancer. Skips the database on purpose: a database
    outage shouldn't make ECS replace healthy containers."""
    return {"status": "ok"}


@app.post("/monitors", status_code=201)
def create_monitor(data: MonitorCreate, session: SessionDep) -> Monitor:
    """Save a URL to watch. An invalid URL gets a 422 from FastAPI."""
    monitor = Monitor(url=str(data.url))  # HttpUrl -> plain string for Postgres
    session.add(monitor)
    session.commit()
    session.refresh(monitor)  # loads the id that Postgres created
    return monitor


@app.get("/monitors")
def list_monitors(session: SessionDep) -> list[MonitorStatus]:
    """List all monitors with their latest check, in a single query.

    DISTINCT ON keeps the first row for each monitor_id. Rows are sorted newest
    first, so that's the latest check. The outer join keeps monitors that have
    no checks yet.
    """
    latest = (
        select(Check.id)
        .distinct(Check.monitor_id)
        .order_by(col(Check.monitor_id), col(Check.checked_at).desc())
    )
    query = (
        select(Monitor, Check)
        .join(
            Check,
            (col(Check.monitor_id) == col(Monitor.id)) & col(Check.id).in_(latest),
            isouter=True,
        )
        .order_by(col(Monitor.id))
    )
    return [
        MonitorStatus(monitor=monitor, latest_check=check)
        for monitor, check in session.exec(query)
    ]


@app.get("/monitors/{monitor_id}/checks")
def list_checks(
    monitor_id: int,
    session: SessionDep,
    limit: Annotated[int, Query(ge=1, le=100)] = 50,
) -> list[Check]:
    """Return a monitor's checks, newest first. Uses the two-column index."""
    if session.get(Monitor, monitor_id) is None:
        raise HTTPException(status_code=404, detail="Monitor not found")
    query = (
        select(Check)
        .where(Check.monitor_id == monitor_id)
        .order_by(col(Check.checked_at).desc())
        .limit(limit)
    )
    return list(session.exec(query))

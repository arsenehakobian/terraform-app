from datetime import datetime, timezone

from pydantic import HttpUrl
from sqlalchemy import DateTime, Index
from sqlmodel import SQLModel, Field


class MonitorCreate(SQLModel):
    url: HttpUrl


class Monitor(SQLModel, table=True):
    __tablename__ = "monitors"

    id: int | None = Field(default=None, primary_key=True)
    url: str
    created_at: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc),
        sa_type=DateTime(timezone=True),
    )


class Check(SQLModel, table=True):
    __tablename__ = "checks"
    __table_args__ = (Index("monitor_check_ix", "monitor_id", "checked_at"),)

    id: int | None = Field(default=None, primary_key=True)
    monitor_id: int = Field(foreign_key="monitors.id")
    checked_at: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc),
        sa_type=DateTime(timezone=True),
    )
    status_code: int | None = None
    response_ms: int | None = None
    error: str | None = None

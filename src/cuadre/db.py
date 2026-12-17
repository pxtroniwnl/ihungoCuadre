"""Read-only connection pool to the ihungo_dw warehouse."""

import os

from dotenv import load_dotenv
from psycopg.rows import dict_row
from psycopg.types.numeric import FloatLoader
from psycopg_pool import ConnectionPool

load_dotenv()

_pool: ConnectionPool | None = None


def pool() -> ConnectionPool:
    global _pool
    if _pool is None:
        _pool = ConnectionPool(
            os.environ["DATABASE_URL"],
            min_size=1,
            # numeric -> float: values are display-only and JSON then carries numbers, not strings.
            configure=lambda conn: conn.adapters.register_loader("numeric", FloatLoader),
            max_size=5,
            # Belt and braces on top of the analista role: the dashboard never writes.
            kwargs={
                "row_factory": dict_row,
                "options": "-c default_transaction_read_only=on -c statement_timeout=20000",
            },
        )
    return _pool


def query(sql: str, params: dict) -> list[dict]:
    with pool().connection() as conn:
        return conn.execute(sql, params).fetchall()

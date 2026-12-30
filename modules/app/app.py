"""Lesson 5 demo app: proves that the container can reach the private database.

Routes:
    /health   Answers 200 "ok" without touching the database.
              The load balancer calls this to decide whether to send traffic.
    /         Connects to Postgres and returns its version.

Environment variables, set by the task definition in ecs.tf:
    DB_HOST       Database hostname. Not secret, so it's a plain variable.
    DB_PASSWORD   Fetched from Secrets Manager by ECS before the app starts.
"""

import os
import psycopg
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


class Handler(BaseHTTPRequestHandler):
    """Handles each incoming HTTP request."""

    def do_GET(self):
        """Answer GET requests for /health and every other path.

        /health skips the database on purpose. If it queried the database, an
        outage there would make healthy containers look broken, and ECS would
        keep replacing them without fixing anything.
        """
        status, body = 200, "ok"
        if self.path != "/health":
            try:
                with psycopg.connect(
                    host=os.environ["DB_HOST"],
                    dbname="app",
                    user="app",
                    password=os.environ["DB_PASSWORD"],
                    connect_timeout=5,  # fail fast if a rule or route is wrong
                ) as conn:
                    body = conn.execute("select version()").fetchone()[0]
            except Exception as e:
                # Details go to the logs, never to the visitor.
                print(e, flush=True)
                status, body = 500, "database error, see logs"
        self.send_response(status)
        self.end_headers()
        self.wfile.write(body.encode())


# "" = listen on every network interface. "localhost" would accept connections
# only from inside the container, so the load balancer couldn't reach it.
ThreadingHTTPServer(("", 8000), Handler).serve_forever()
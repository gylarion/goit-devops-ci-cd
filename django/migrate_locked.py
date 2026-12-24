"""Виконує міграції послідовно між репліками; PostgreSQL знімає блокування після роз’єднання."""
import os
import subprocess
import sys
import time
import psycopg

for attempt in range(60):
    try:
        connection = psycopg.connect(
            dbname=os.environ["POSTGRES_DB"], user=os.environ["POSTGRES_USER"],
            password=os.environ["POSTGRES_PASSWORD"], host=os.environ["POSTGRES_HOST"],
            port=os.environ["POSTGRES_PORT"], connect_timeout=3, autocommit=True,
            **{key: os.environ[env] for key, env in (("sslmode", "POSTGRES_SSLMODE"), ("sslrootcert", "POSTGRES_SSLROOTCERT")) if os.environ.get(env)},
        )
        break
    except psycopg.OperationalError:
        if attempt == 59:
            raise
        time.sleep(2)
with connection:
    connection.execute("SELECT pg_advisory_lock(20261207)")
    subprocess.run([sys.executable, "manage.py", "migrate", "--noinput"], check=True)

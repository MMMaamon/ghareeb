"""Optional PostgreSQL 16+ concurrency test. Disposable authenticated loopback fixture."""
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
import ctypes as c
import ctypes.util
import os
import secrets
import socket
from pathlib import Path
import subprocess
import tempfile
from threading import Barrier

ROOT = Path(__file__).resolve().parents[1]
PG = Path(os.environ.get("PGBIN", ""))
env = {k: v for k, v in os.environ.items() if not k.startswith("PG")}
# Use libpq directly so the test also runs with a minimal PostgreSQL bundle.
library = ctypes.util.find_library("pq") or str(PG.parent / "lib" / "libpq.so.5")
pq = c.CDLL(library)


def bind(name, result, *args):
    f = getattr(pq, name)
    f.argtypes = args
    f.restype = result
    return f


ptr, string, number = c.c_void_p, c.c_char_p, c.c_int
connect = bind("PQconnectdb", ptr, string)
finish = bind("PQfinish", None, ptr)
error = bind("PQerrorMessage", string, ptr)
execute = bind("PQexec", ptr, ptr, string)
status = bind("PQresultStatus", number, ptr)
count = bind("PQntuples", number, ptr)
value = bind("PQgetvalue", string, ptr, number, number)
clear = bind("PQclear", None, ptr)


def query(db, sql):
    result = execute(db, sql.encode("utf-8"))
    try:
        if not result or status(result) not in (1, 2):
            raise RuntimeError(error(db).decode("utf-8"))
        return value(result, 0, 0).decode("utf-8") if count(result) else None
    finally:
        clear(result)


@contextmanager
def cluster():
    # No inherited PGHOST, service file or remote database URL.
    with tempfile.TemporaryDirectory(prefix="gh-race-") as temp:
        data = f"{temp}/data"

        def run(cmd, *args):
            subprocess.run(
                [str(PG / cmd), "-D", data, *args], env=env,
                check=True, stdout=subprocess.DEVNULL, timeout=30,
            )

        # Use a fresh random SCRAM credential even on the loopback interface.
        password = secrets.token_hex(32)
        pwfile = Path(temp, "password")
        pwfile.write_text(password)
        run("initdb", "-E", "UTF8", "--no-locale", "-U", "postgres", "-A",
            "scram-sha-256", "--pwfile", str(pwfile), "--no-sync")
        pwfile.unlink()
        with socket.socket() as reserve:
            reserve.bind(("127.0.0.1", 0))
            port = reserve.getsockname()[1]
        try:
            run("pg_ctl", "-w", "-l", f"{temp}/log", "-o",
                f"-c unix_socket_directories= -h 127.0.0.1 -p {port}", "start")
        except subprocess.CalledProcessError:
            print(Path(temp, "log").read_text())
            raise
        try:
            yield (f"host=127.0.0.1 port={port} user=postgres dbname=postgres "
                   f"password={password} connect_timeout=5 sslmode=disable").encode()
        finally:
            run("pg_ctl", "-m", "immediate", "-w", "stop")


@contextmanager
def connection(dsn):
    db = connect(dsn)
    if not db:
        raise RuntimeError("Local PostgreSQL unavailable")
    try:
        query(db, "set statement_timeout='8s'; set lock_timeout='5s'")
        yield db
    finally:
        finish(db)


def role(n):
    return f"""set role authenticated;
    set request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000{n}';
    """


def fixture(db):
    files = [
        ROOT / "local_tests/auth_stub.sql", *sorted((ROOT / "migrations").glob("*.sql")),
        ROOT / "pilot/closed_test.sql", ROOT / "pilot/appeals.sql",
    ]
    query(db, "\n".join(f.read_text(encoding="utf-8") for f in files))
    query(db, """
        update gh_private.pilot_switch set enabled=true;
        insert into auth.users(id,phone,phone_confirmed_at) values
          ('00000000-0000-0000-0000-000000000001','12025550111',now()),
          ('00000000-0000-0000-0000-000000000002','12025550112',now());
    """)
    for n in (1, 2):
        query(db, role(n) + """
            select public.gh_join('1995-04-16',2,'قط هادئ');
            select public.gh_discovery(true);
            reset role;
        """)
    query(db, """
        insert into gh_private.answers(day_id,author_id,option_id)
          select d.day_id,m.id,sc.choices[1]
          from generate_series(1,3) n
          cross join lateral (select (now() at time zone 'UTC')::date - n as day_id) d
          join gh_private.scenarios sc on sc.slot = gh_private.scenario_slot(d.day_id)
          cross join gh_private.members m;
    """)
    query(db, role(1) + """
        select public.gh_invite((public.gh_board() #>> '{suggestions,0,member_id}')::uuid);
        reset role;
    """)
    return query(db, "select id from gh_private.invitations")


def appeal_race(dsn, db, invite):
    """Two eligible reviewers issue opposing verdicts on a single case."""
    query(db, """
        insert into auth.users(id,phone,phone_confirmed_at)
          select ('00000000-0000-0000-0000-00000000000'||n)::uuid,
                 '1202555011'||n,now() from generate_series(3,5) n;
    """)
    for n in (3, 4, 5):
        query(db, role(n) + """
            select public.gh_join('1995-04-16',2,'قط هادئ');
            reset role;
            insert into gh_private.moderators(member_id)
                select id from gh_private.members where account_id=auth.uid();
        """)
    query(db, role(1) + f"""
        select public.gh_send('{invite}','محادثة الاختبار');
        reset role;
    """)
    query(db, role(2) + f"""
        select public.gh_report_message((public.gh_thread('{invite}')#>>'{{0,id}}')::uuid,'بلاغ');
        reset role;
    """)
    query(db, role(3) + """
        select public.gh_review((public.gh_board()#>>'{reports,0,id}')::uuid,'hide');
        reset role;
    """)
    query(db, role(1) + """
        select public.gh_appeal((public.gh_my_cases()#>>'{0,id}')::uuid,'طلب مراجعة');
        reset role;
    """)
    ticket = query(db, 'select id from gh_private.appeal_cases')
    ready = Barrier(2, timeout=10)

    def decide(n, verdict):
        with connection(dsn) as reviewer:
            query(reviewer, role(n))
            ready.wait()
            try:
                query(reviewer, f"""begin;
                    select public.gh_decide_appeal('{ticket}','{verdict}');
                    select pg_sleep(0.1);
                    commit;
                """)
            except RuntimeError as exc:
                if "gh_missing" not in str(exc):
                    raise
                return 0
            return 1

    with ThreadPoolExecutor(max_workers=2) as workers:
        attempts = [workers.submit(decide, 4, 'uphold'), workers.submit(decide, 5, 'overturn')]
        if sum(a.result() for a in attempts) != 1:
            raise RuntimeError("Expected exactly one accepted verdict")
    if query(db, """
        select count(*)=1 and bool_and(c.reason is null and
              (m.hidden_at is null)=(o.outcome='overturned'))
          from gh_private.appeal_cases c
          join gh_private.appeal_outcomes o using (report_id)
          join gh_private.reports r on r.id=c.report_id
          join gh_private.messages m on m.id=r.message_id
    """) != "t":
        raise RuntimeError("Verdict and visibility diverged")
    print("GHAREEB_CONCURRENT_APPEAL_PASS")


def run_race():
    with cluster() as dsn, connection(dsn) as db:
        invite = fixture(db)
        both_ready = Barrier(2, timeout=5)

        def accept():
            with connection(dsn) as member:
                query(member, role(2))
                both_ready.wait()
                query(member, f"""begin;
                    select public.gh_respond('{invite}', 'accept');
                    select pg_sleep(0.1);
                    commit;
                """)

        with ThreadPoolExecutor(max_workers=2) as workers:
            attempts = [workers.submit(accept) for _ in range(2)]
            for attempt in attempts:
                attempt.result()
        if query(db, "select count(*) = 1 and bool_and(status='accepted') from gh_private.invitations") != "t":
            raise RuntimeError("Concurrent acceptance created duplicate or missing threads")
        print("GHAREEB_CONCURRENT_ACCEPT_PASS")
        appeal_race(dsn, db, invite)


if __name__ == "__main__":
    # Libpq reads the caller environment, unlike the isolated subprocesses.
    for key in tuple(os.environ):
        if key.startswith("PG"):
            del os.environ[key]
    run_race()

"""Pipe-only RPC fixture for test/adapter_lab_test.dart, never a web server."""
from contextlib import ExitStack
import ctypes as c
import json
import os
import sys

from pilot_race import (
    ROOT, bind, clear, cluster, connection, number, ptr, query, role,
    status, string, value,
)

params = bind("PQexecParams", ptr, ptr, string, number, ptr,
              c.POINTER(string), ptr, ptr, number)
field = bind("PQresultErrorField", string, ptr, number)

# Only these constants can contribute identifiers to SQL. Named arguments
# also catch a renamed SQL parameter when the client still uses its old name.
RPC = {}
for name, keys in {
    "gh_join": "p_birth p_avatar p_alias",
    "gh_board": "",
    "gh_answer_scenario": "p_day p_option p_note",
    "gh_discovery": "p_enabled",
    "gh_inbox": "",
    "gh_invite": "p_member",
    "gh_respond": "p_invitation p_action",
    "gh_thread": "p_invitation",
    "gh_send": "p_invitation p_body",
    "gh_report_message": "p_message p_reason",
    "gh_review": "p_report p_action",
    "gh_my_cases": "",
    "gh_appeal": "p_case p_reason",
    "gh_appeal_queue": "",
    "gh_decide_appeal": "p_case p_decision",
    "gh_block": "p_member p_blocked",
    "gh_create_challenge": "p_day p_option p_consent",
    "gh_preview_challenge": "p_token",
    "gh_guess_challenge": "p_token p_guess",
    "gh_revoke_challenge": "p_token",
}.items():
    labels = keys.split()
    args = ", ".join(f"{label} => ${i}" for i, label in enumerate(labels, 1))
    call = f"public.{name}({args})"
    if name == "gh_create_challenge":
        call = f"to_json({call})"  # uuid scalar, as returned by PostgREST
    RPC[name] = (f"select {call}".encode(), labels)


def dispatch(db, rpc, body):
    sql, labels = RPC[rpc]
    if set(body) != set(labels):
        raise ValueError(f"Wrong argument names for {rpc}")
    values = (string * len(labels))()
    for i, key in enumerate(labels):
        item = body[key]
        if not isinstance(item, (str, int)) or "\0" in str(item):
            raise ValueError("Expected text, integer or boolean")
        values[i] = str(item).encode("utf-8")
    result = params(db, sql, len(labels), None, values, None, None, 0)
    try:
        if not result:
            raise RuntimeError("No PostgreSQL result")
        if status(result) != 2:
            return {"error": {"code": field(result, ord("C")).decode(),
                              "message": field(result, ord("M")).decode()}}
        data = value(result, 0, 0)
        return {"data": json.loads(data) if data else None}
    finally:
        clear(result)


def prepare(owner):
    files = [
        ROOT / "local_tests/auth_stub.sql",
        *sorted((ROOT / "migrations").glob("*.sql")),
        ROOT / "pilot/closed_test.sql",
        ROOT / "pilot/appeals.sql",
        ROOT / "pilot/safety.sql",
    ]
    for file in files:
        query(owner, file.read_text(encoding="utf-8"))
    # Only this install on the newly created loopback cluster sees the marker.
    query(owner, "set local ghareeb.disposable_cluster = 'yes';\n" +
          (ROOT / "pilot/challenges.sql").read_text(encoding="utf-8"))
    query(owner, """
        insert into auth.users(id,phone,phone_confirmed_at)
            select ('00000000-0000-0000-0000-00000000000'||n)::uuid,
                   '1202555012'||n,now() from generate_series(1,4) n;
    """)


def serve():
    for key in tuple(os.environ):
        if key.startswith("PG"):
            del os.environ[key]
    with cluster() as dsn, connection(dsn) as owner, ExitStack() as stack:
        prepare(owner)
        sessions = {}
        for n in range(1, 5):
            db = stack.enter_context(connection(dsn))
            query(db, role(n))
            sessions[f"Bearer lab-{n}"] = db
        print('{"ready":true}', flush=True)
        for line in sys.stdin:
            request = json.loads(line)
            # Test harness controls are separate from the HTTP mock. No
            # request from a Supabase client can switch into the owner role.
            if request == {"fixture": "history"}:
                query(owner, """
                    insert into gh_private.moderators(member_id)
                      select id from gh_private.members where account_id in
                        ('00000000-0000-0000-0000-000000000003',
                         '00000000-0000-0000-0000-000000000004');
                    insert into gh_private.answers(day_id,author_id,option_id)
                      select d.day_id,m.id,sc.choices[1]
                      from generate_series(1,3) n
                      cross join lateral
                        (select (now() at time zone 'UTC')::date - n as day_id) d
                      join gh_private.scenarios sc
                        on sc.slot=gh_private.scenario_slot(d.day_id)
                      cross join gh_private.members m
                      where not exists (select 1 from gh_private.moderators
                                        where member_id=m.id);
                    update gh_private.pilot_switch set enabled=true;
                """)
                response = {"ok": True}
            elif request == {"fixture": "enable_challenges"}:
                query(owner, "update gh_private.challenge_switch set enabled=true")
                response = {"ok": True}
            elif request == {"fixture": "expire_challenges"}:
                query(owner, """update gh_private.challenges
                    set created_at=clock_timestamp() - interval '24 hours'""")
                response = {"ok": True}
            elif request == {"fixture": "pause"}:
                query(owner, "select gh_private.safety_stop('age')")
                response = {"ok": True}
            elif request == {"fixture": "resume"}:
                # Synthetic exercise only. All three attestations are simulated.
                query(owner, """select gh_private.safety_resume(
                    (select safety_id from gh_private.safety_status),true,true,true)""")
                response = {"ok": True}
            else:
                response = dispatch(sessions[request["authorization"]],
                                    request["rpc"], request["body"])
            print(json.dumps(response), flush=True)


if __name__ == "__main__":
    serve()

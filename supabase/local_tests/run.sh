#!/usr/bin/env bash
# Standalone PostgreSQL only. No connection string, network or Supabase credentials.
set -euo pipefail
cd "$(dirname "$0")"
if [[ -n "${PGBIN:-}" ]]; then PATH="$PGBIN:$PATH"; fi
command -v initdb >/dev/null && command -v postgres >/dev/null ||
  { echo 'Set PGBIN to a PostgreSQL 16+ installation bin directory.' >&2; exit 1; }
scratch="$(mktemp -d)"
trap 'rm -rf -- "$scratch"' EXIT
initdb -D "$scratch/data" -E UTF8 --no-locale -U postgres -A trust --no-sync > /dev/null

# In --single -j mode a blank line terminates a command. Submit one batch
# so the auth fixture, migrations and all scenarios roll back together.
run_batch() {
  sed '/^[[:space:]]*$/d' > "$scratch/batch.sql"
  printf '\n' >> "$scratch/batch.sql"
  postgres --single -D "$scratch/data" -j -c log_min_error_statement=panic postgres \
    < "$scratch/batch.sql" > "$scratch/result" 2>&1
}

# A fresh, unrelated database must reject the marker-only migration.
cat ../migrations/*_ghareeb_instance.sql | run_batch
if ! grep -q 'ERROR:  gh_community_required' "$scratch/result"; then
  tail -40 "$scratch/result" >&2
  exit 1
fi

# API v2 also requires the existing Ghareeb installation marker.
cat ../migrations/*_ghareeb_participation.sql | run_batch
if ! grep -q 'ERROR:  gh_instance_required' "$scratch/result"; then
  tail -40 "$scratch/result" >&2
  exit 1
fi

# API 3 must leave an unrelated cluster unchanged.
cat ../migrations/*_ghareeb_fortnight.sql | run_batch
if ! grep -q 'ERROR:  gh_instance_required' "$scratch/result"; then
  tail -40 "$scratch/result" >&2
  exit 1
fi

# Optional language support needs a marked Ghareeb API 3 installation.
cat ../migrations/*_ghareeb_languages.sql | run_batch
if ! grep -q 'ERROR:  gh_instance_required' "$scratch/result"; then
  tail -40 "$scratch/result" >&2
  exit 1
fi
{
  echo 'begin;'
  cat auth_stub.sql ../migrations/*_ghareeb_community.sql ../migrations/*_ghareeb_instance.sql
  cat ../migrations/*_ghareeb_participation.sql ../migrations/*_ghareeb_languages.sql
  echo 'rollback;'
} | run_batch
if ! grep -q 'ERROR:  gh_instance_required' "$scratch/result"; then
  tail -40 "$scratch/result" >&2
  exit 1
fi

# Local-only extensions must not run in a bare PostgreSQL cluster.
cat ../pilot/appeals.sql | run_batch
if ! grep -q 'ERROR:  gh_pilot_required' "$scratch/result"; then
  tail -40 "$scratch/result" >&2
  exit 1
fi

cat ../pilot/safety.sql | run_batch
if ! grep -q 'ERROR:  gh_appeals_required' "$scratch/result"; then
  tail -40 "$scratch/result" >&2
  exit 1
fi

cat ../pilot/challenges.sql | run_batch
if ! grep -q 'ERROR:  gh_pilot_required' "$scratch/result"; then
  tail -40 "$scratch/result" >&2
  exit 1
fi

# Never provision on top of tables or people from an unrelated application.
for sample in 'create table public.sample(id integer);' 'insert into auth.users default values;'; do
  {
    echo 'begin;'
    cat auth_stub.sql
    echo "$sample"
    cat ../migrations/*_ghareeb_community.sql
    echo 'rollback;'
  } | run_batch
  if ! grep -q 'ERROR:  gh_requires_empty_project' "$scratch/result"; then
    echo 'Refusal on a nonempty project was not confirmed.' >&2
    exit 1
  fi
done

# Two independent installations should never share a generated marker.
for installation in 1 2; do
  {
    echo 'begin;'
    cat auth_stub.sql ../migrations/*_ghareeb_community.sql ../migrations/*_ghareeb_instance.sql
    cat instance.sql community.sql
    cat ../migrations/*_ghareeb_participation.sql participation.sql
    cat ../migrations/*_ghareeb_fortnight.sql fortnight.sql
    echo "create temporary table original_checker as select oid, proowner, proacl, proconfig
      from pg_proc where oid = 'gh_private.checked_text(text,integer)'::regprocedure;"
    cat ../migrations/*_ghareeb_languages.sql languages.sql
    echo "set local ghareeb.disposable_cluster = 'yes';"
    cat ../pilot/closed_test.sql pilot.sql
    cat ../pilot/appeals.sql appeals.sql
    cat ../pilot/safety.sql safety.sql
    cat ../pilot/challenges.sql challenges.sql
    echo "select public.gh_instance()->>'instance_id' as install_id;"
    echo 'rollback;'
  } | run_batch
  if grep -Eq '(ERROR|FATAL|PANIC):' "$scratch/result" ||
     ! grep -q 'GHAREEB_INSTANCE_PASS' "$scratch/result" ||
     ! grep -q 'GHAREEB_DELETION_ROLLBACK_PASS' "$scratch/result" ||
     ! grep -q 'GHAREEB_FORTNIGHT_PASS' "$scratch/result" ||
     ! grep -q 'GHAREEB_LANGUAGES_PASS' "$scratch/result" ||
     ! grep -q 'GHAREEB_SAFETY_PASS' "$scratch/result" ||
     ! grep -q 'GHAREEB_CHALLENGES_PASS' "$scratch/result" ||
     ! grep -q 'GHAREEB_APPEALS_PASS' "$scratch/result" ||
     ! grep -q 'GHAREEB_PILOT_PASS' "$scratch/result" ||
     ! grep -q 'GHAREEB_PARTICIPATION_PASS' "$scratch/result" ||
     ! grep -q 'GHAREEB_COMMUNITY_PASS' "$scratch/result"; then
    tail -40 "$scratch/result" >&2
    exit 1
  fi
  grep 'install_id = "' "$scratch/result" >> "$scratch/markers"
done
if [[ "$(sort -u "$scratch/markers" | wc -l)" -ne 2 ]]; then
  echo 'Independent installations returned the same marker.' >&2
  exit 1
fi
postgres --version
echo 'GHAREEB_EMPTY_PROJECT_GUARD_PASS'
echo 'GHAREEB_INSTANCE_PASS'
echo 'GHAREEB_COMMUNITY_PASS'
echo 'GHAREEB_PARTICIPATION_PASS'
echo 'GHAREEB_FORTNIGHT_PASS'
echo 'GHAREEB_LANGUAGES_PASS'
echo 'GHAREEB_PILOT_PASS'
echo 'GHAREEB_APPEALS_PASS'
echo 'GHAREEB_SAFETY_PASS'
echo 'GHAREEB_CHALLENGES_PASS'
echo 'GHAREEB_DELETION_ROLLBACK_PASS'

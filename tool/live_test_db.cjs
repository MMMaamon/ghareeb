// Isolated integration tests only. No network connection or persistent state.
const assert = require('node:assert/strict');
const { DatabaseSync } = require('node:sqlite');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');

// Implement the D1 methods used by the Worker. Execute its actual SQL including
// migration constraints, batched transactions, conflict clauses and RETURNING.
function database(t, ...extraMigrations) {
  const sql = new DatabaseSync(':memory:');
  t.after(() => sql.close());
  sql.exec('PRAGMA foreign_keys = ON');
  const migrations = new Set([
    'drizzle/0000_ghareeb.sql', ...extraMigrations,
    'drizzle/0002_watch.sql', 'drizzle/0003_accounts.sql', 'drizzle/0004_vault.sql',
    'drizzle/0005_links.sql', 'drizzle/0006_thanks.sql',
    ...(extraMigrations.includes('drizzle/0001_direct.sql') ? ['drizzle/0007_community.sql','drizzle/0008_push.sql','drizzle/0009_groups.sql','drizzle/0010_meets.sql'] : []),
  ]);
  for (const path of migrations) {
    sql.exec(readFileSync(join(__dirname, '..', path), 'utf8'));
  }
  const changes = sql.prepare('SELECT total_changes() AS n');
  function prepare(query, args = []) {
    const statement = sql.prepare(query);
    assert.equal(statement.sourceSQL.trim(), query.trim(), 'One statement per D1 prepare');
    return {
      bind: (...params) => prepare(query, params),
      async first(column) {
        const row = statement.get(...args);
        if (!row) return null;
        return column == null ? { ...row } : row[column];
      },
      execute() {
        const before = changes.get().n;
        const results = statement.all(...args).map(row => ({ ...row }));
        return { results, success: true, meta: { changes: changes.get().n - before } };
      },
      async all() { return this.execute(); },
      async run() { return this.execute(); },
    };
  }
  return {
    prepare,
    async batch(queries) {
      sql.exec('BEGIN');
      try {
        const result = queries.map(query => query.execute());
        sql.exec('COMMIT');
        return result;
      } catch (error) {
        sql.exec('ROLLBACK');
        throw error;
      }
    },
  };
}

module.exports = { database };

// Turn an encrypted backup into SQL for an empty database that already has the
// migrations in drizzle/. Nothing is uploaded, and the file is only read.
//
//   GHAREEB_BACKUP_PASSWORD='…' node tool/restore86.cjs backup.ghareeb restore.sql
//
// The new site also needs the same GHAREEB_PEPPER. Without it nobody can sign in.
const { readFileSync, writeFileSync } = require('node:fs');
require('../web/gh-vault-49.js');

async function open(file, password) {
  const data = JSON.parse(await globalThis.ghUnarchive86(password, file));
  if (data.format !== 1 || !Array.isArray(data.tables)) throw new Error('Unknown backup format');
  return data;
}

const literal = value => value === null ? 'NULL'
  : typeof value === 'number' ? String(value) : "'" + String(value).replaceAll("'", "''") + "'";

/** One INSERT for each row, parents before children. */
function* statements(data) {
  for (const { name, rows } of data.tables) {
    if (!/^g[0-9]{2}_[a-z_]+$/.test(name)) throw new Error('Unexpected table');
    for (const row of rows) {
      const columns = Object.keys(row);
      if (!columns.every(c => /^[a-z_]+$/.test(c))) throw new Error('Unexpected column');
      yield `INSERT INTO ${name}(${columns.join(',')}) VALUES(${columns.map(c => literal(row[c])).join(',')});`;
    }
  }
}

module.exports = { open, statements };

if (require.main === module) {
  (async () => {
    const [source, target] = process.argv.slice(2);
    const password = process.env.GHAREEB_BACKUP_PASSWORD;
    if (!source || !password) throw new Error('Usage: GHAREEB_BACKUP_PASSWORD=… node tool/restore86.cjs <backup> [output.sql]');
    const data = await open(readFileSync(source, 'utf8'), password);
    console.log('Backup made ' + data.made);
    for (const { name, rows } of data.tables) console.log(String(rows.length).padStart(8) + '  ' + name);
    if (target) {
      writeFileSync(target, 'PRAGMA defer_foreign_keys=ON;\n' + [...statements(data)].join('\n') + '\n', { mode: 0o600 });
      console.log('Wrote ' + target);
    }
  })().catch(error => { console.error(error.message === 'gh_vault' ? 'Wrong password or damaged file' : error.message); process.exitCode = 1; });
}

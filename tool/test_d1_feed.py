"""Check the actual community query with the hosted compound SELECT limit."""
import json
from pathlib import Path
import sqlite3
import subprocess
import unittest

ROOT = Path(__file__).resolve().parent.parent


class FeedLimitTest(unittest.TestCase):
    def test_community_queries_fit_d1(self):
        # Read the assembled SQL, including every interpolated filter and CTE.
        script = """
            import {readFileSync} from 'node:fs';
            const code = readFileSync('edge/social.js','utf8') +
                '\\nexport {ghFeed, ghPeople, ghReceived, ghThankUpdate, ghSameMove, ghInsertMove, ghSameEcho, ghInsertEcho, ghSameEffect, ghInsertEffect, ghInsertPractice};';
            const {ghFeed,ghPeople,ghReceived,ghThankUpdate,ghSameMove,ghInsertMove,ghSameEcho,ghInsertEcho,ghSameEffect,ghInsertEffect,ghInsertPractice} = await import(
                'data:text/javascript;base64,'+Buffer.from(code).toString('base64'));
            console.log(JSON.stringify([ghFeed,ghPeople,ghReceived,ghThankUpdate,ghSameMove,ghInsertMove,ghSameEcho,ghInsertEcho,ghSameEffect,ghInsertEffect,ghInsertPractice]));
        """
        queries = json.loads(subprocess.check_output(
            ['node', '--input-type=module', '-e', script], cwd=ROOT, text=True))
        db = sqlite3.connect(':memory:')
        self.addCleanup(db.close)
        db.setlimit(sqlite3.SQLITE_LIMIT_COMPOUND_SELECT, 5)
        db.setlimit(sqlite3.SQLITE_LIMIT_EXPR_DEPTH, 100)
        db.setlimit(sqlite3.SQLITE_LIMIT_SQL_LENGTH, 100_000)
        db.setlimit(sqlite3.SQLITE_LIMIT_VARIABLE_NUMBER, 100)
        for migration in sorted((ROOT / 'drizzle').glob('*.sql')):
            db.executescript(migration.read_text(encoding='utf8'))
        move = ('viewer', 'life', 'هسمع منه الأول', 'moveHear', 'root', None)
        echo = ('viewer', 'life', 'قصدك أسمع للآخر؟', 'echoCheck', 'root', None)
        effect = ('viewer', 'life', 'حسيت إني مفهوم', 'effectUnderstood', 'root', None)
        bindings = [('viewer', None, None, '[]'), ('viewer', None, '[]'), ('viewer',),
                    (1, 42, 'example-reaction', 'viewer'), move,
                    move + ('test-id', 10, 'viewer', 0, 180),
                    echo, echo + ('check-id', 10, 'viewer', 0, 180),
                    effect, effect + ('effect-id', 10, 'viewer', 0, 180),
                    ('viewer', 'story', 'life', 'كلمته لوحده\n\nفهمت اللي مضايقه', 'didTry',
                     12, 'step', 'كلمته لوحده', 'فهمت اللي مضايقه', 'viewer', 0, 45)]
        plans = []
        for query, args in zip(queries, bindings, strict=True):
            self.assertEqual(db.execute(query, args).fetchall(), [])
            plans.append(' '.join(row[3] for row in db.execute('EXPLAIN QUERY PLAN ' + query, args)))
        # A normal refresh performs indexed lookups even when no thanks exist.
        self.assertIn('g53_thanks', plans[0])
        self.assertIn('g52_stories', plans[0])
        self.assertIn('g52_by_source', plans[0])
        self.assertIn('SEARCH src USING INDEX', plans[-1])
        self.assertIn('g47_reactions', plans[2])
        self.assertIn('g53_impact_id', plans[3])
        for plan in plans[4:]:
            self.assertIn('g47_author_entries', plan)

    def test_thanks_migration_preserves_existing_reactions(self):
        directory = ROOT / 'drizzle'
        journal = json.loads((directory / 'meta/_journal.json').read_text())['entries']
        db = sqlite3.connect(':memory:')
        self.addCleanup(db.close)
        db.execute('PRAGMA foreign_keys = ON')
        for entry in journal[:6]:
            db.executescript((directory / (entry['tag'] + '.sql')).read_text())
        db.execute("INSERT INTO g47_members(id,account_key,avatar,tag,created_at) "
                   "VALUES ('author','old-account',2,301234,1), ('reader','previous',4,377777,1)")
        db.execute("INSERT INTO g47_entries(id,author_id,topic,kind,body,created_at) "
                   "VALUES ('story','author','life','story','first',2)")
        db.execute("INSERT INTO g47_impacts(id,actor,post,kind,created_at) "
                   "VALUES ('old-id','reader','story','support',3)")
        self.assertEqual((journal[6]['idx'], journal[6]['tag']), (6, '0006_thanks'))
        for statement in (directory / '0006_thanks.sql').read_text().split('--> statement-breakpoint'):
            db.execute(statement)
        self.assertEqual(db.execute(
            "SELECT id,actor,post,kind,created_at,thanked_at FROM g47_impacts"
        ).fetchall(), [('old-id', 'reader', 'story', 'support', 3, None)])
        with self.assertRaises(sqlite3.IntegrityError):
            db.execute("INSERT INTO g47_impacts(id,actor,post,kind,created_at) "
                       "VALUES ('old-id','author','story','support',5)")
        self.assertEqual(db.execute("PRAGMA foreign_key_check").fetchall(), [])

    def test_story_links_migration_preserves_existing_threads(self):
        directory = ROOT / 'drizzle'
        journal = json.loads((directory / 'meta/_journal.json').read_text())['entries']
        db = sqlite3.connect(':memory:')
        self.addCleanup(db.close)
        db.execute('PRAGMA foreign_keys = ON')
        for entry in journal[:5]:
            db.executescript((directory / (entry['tag'] + '.sql')).read_text())
        db.execute("INSERT INTO g47_members(id,account_key,avatar,tag,created_at) "
                   "VALUES ('author','old-account',2,301234,1)")
        db.execute("INSERT INTO g47_entries(id,author_id,topic,kind,body,created_at) "
                   "VALUES ('story','author','life','story','first',2)")
        db.execute("INSERT INTO g47_entries(id,author_id,topic,kind,body,parent_id,created_at) "
                   "VALUES ('reply','author','life','reply','second','story',3)")
        self.assertEqual((journal[5]['idx'], journal[5]['tag']), (5, '0005_links'))
        for statement in (directory / '0005_links.sql').read_text().split('--> statement-breakpoint'):
            db.execute(statement)
        self.assertEqual(db.execute(
            "SELECT body,parent_id,quote_id,quote_hidden FROM g47_entries ORDER BY created_at"
        ).fetchall(), [('first', None, None, 0), ('second', 'story', None, 0)])
        with self.assertRaises(sqlite3.IntegrityError):
            db.execute("UPDATE g47_entries SET quote_id='missing' WHERE id='story'")
        self.assertEqual(db.execute("PRAGMA foreign_key_check").fetchall(), [])

CREATE TABLE g88_cards (
  member text PRIMARY KEY NOT NULL REFERENCES g47_members(id) ON DELETE CASCADE,
  open integer NOT NULL DEFAULT 0,
  met integer NOT NULL DEFAULT 0,
  met_at integer NOT NULL DEFAULT 0
);
--> statement-breakpoint
CREATE INDEX g88_open ON g88_cards (open,met,met_at);
--> statement-breakpoint
CREATE TABLE g88_picks (
  member text NOT NULL REFERENCES g47_members(id) ON DELETE CASCADE,
  scene text NOT NULL,
  vote integer NOT NULL CHECK (vote IN (0,1,2)),
  why text,
  at integer NOT NULL,
  PRIMARY KEY (member,scene)
);
--> statement-breakpoint
CREATE TABLE g88_meets (
  id text PRIMARY KEY NOT NULL,
  guest text NOT NULL REFERENCES g47_members(id) ON DELETE CASCADE,
  host text NOT NULL REFERENCES g47_members(id) ON DELETE CASCADE,
  scenes text NOT NULL,
  truth text NOT NULL,
  mine text NOT NULL DEFAULT '[]',
  guess text NOT NULL DEFAULT '[]',
  step integer NOT NULL DEFAULT 0,
  started_at integer NOT NULL,
  done_at integer,
  hello text,
  asked_at integer,
  passed integer NOT NULL DEFAULT 0,
  answer text,
  answered_at integer,
  seen_guest integer NOT NULL DEFAULT 0,
  seen_host integer NOT NULL DEFAULT 0
);
--> statement-breakpoint
CREATE UNIQUE INDEX g88_pair ON g88_meets (guest,host);
--> statement-breakpoint
CREATE INDEX g88_guest ON g88_meets (guest,started_at);
--> statement-breakpoint
CREATE INDEX g88_host ON g88_meets (host,done_at);
--> statement-breakpoint
CREATE INDEX g88_waiting ON g88_meets (host) WHERE hello IS NOT NULL AND answered_at IS NULL AND passed=0;
--> statement-breakpoint
CREATE INDEX g88_told ON g88_meets (guest) WHERE answered_at IS NOT NULL AND seen_guest=0;
--> statement-breakpoint
CREATE INDEX g88_new ON g88_meets (host) WHERE done_at IS NOT NULL AND seen_host=0;
--> statement-breakpoint
CREATE TABLE g88_talks (
  a text NOT NULL REFERENCES g47_members(id) ON DELETE CASCADE,
  b text NOT NULL REFERENCES g47_members(id) ON DELETE CASCADE,
  channel text NOT NULL,
  meet text NOT NULL,
  at integer NOT NULL,
  PRIMARY KEY (a,b),
  CHECK (a<b)
);
--> statement-breakpoint
CREATE INDEX g88_talk_b ON g88_talks (b);

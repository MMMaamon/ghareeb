CREATE TABLE g87_groups (
  id text PRIMARY KEY NOT NULL,
  owner text NOT NULL REFERENCES g47_members(id) ON DELETE CASCADE,
  name text NOT NULL,
  about text NOT NULL,
  rules text,
  topic text NOT NULL,
  mark integer NOT NULL DEFAULT 0,
  entry text NOT NULL DEFAULT 'open' CHECK (entry IN ('open','ask')),
  status text NOT NULL DEFAULT 'open' CHECK (status IN ('open','stopped')),
  people integer NOT NULL DEFAULT 1,
  lines integer NOT NULL DEFAULT 0,
  version integer NOT NULL DEFAULT 1,
  cleared integer NOT NULL DEFAULT 0,
  last_at integer NOT NULL,
  created_at integer NOT NULL
);
--> statement-breakpoint
CREATE INDEX g87_recent ON g87_groups (status,last_at);
--> statement-breakpoint
CREATE TABLE g87_people (
  room text NOT NULL REFERENCES g87_groups(id) ON DELETE CASCADE,
  member text NOT NULL REFERENCES g47_members(id) ON DELETE CASCADE,
  role text NOT NULL CHECK (role IN ('owner','helper','member','asked','out')),
  spoke integer NOT NULL DEFAULT 0,
  quiet integer NOT NULL DEFAULT 0,
  read_to integer NOT NULL DEFAULT 0,
  joined_at integer NOT NULL,
  PRIMARY KEY (room,member)
);
--> statement-breakpoint
CREATE INDEX g87_mine ON g87_people (member,role);
--> statement-breakpoint
CREATE INDEX g87_roles ON g87_people (room,role);
--> statement-breakpoint
CREATE TABLE g87_lines (
  id text PRIMARY KEY NOT NULL,
  room text NOT NULL REFERENCES g87_groups(id) ON DELETE CASCADE,
  author text NOT NULL REFERENCES g47_members(id) ON DELETE CASCADE,
  body text NOT NULL,
  reply_to text,
  opening integer NOT NULL DEFAULT 0,
  moderated integer NOT NULL DEFAULT 0,
  created_at integer NOT NULL
);
--> statement-breakpoint
CREATE INDEX g87_talk ON g87_lines (room,created_at);
--> statement-breakpoint
CREATE INDEX g87_author ON g87_lines (author,created_at);

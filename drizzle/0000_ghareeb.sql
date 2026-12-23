CREATE TABLE g47_members (
  id text NOT NULL,
  account_key text NOT NULL,
  avatar integer NOT NULL,
  tag integer NOT NULL,
  created_at integer NOT NULL,
  seen_at integer,
  PRIMARY KEY (id)
);
--> statement-breakpoint
CREATE UNIQUE INDEX g47_account ON g47_members (account_key);
--> statement-breakpoint
CREATE UNIQUE INDEX g47_alias ON g47_members (tag);
--> statement-breakpoint
CREATE TABLE g47_entries (
  id text NOT NULL,
  author_id text NOT NULL,
  topic text NOT NULL,
  kind text NOT NULL,
  body text,
  intent text,
  parent_id text,
  reply_to text,
  created_at integer NOT NULL,
  PRIMARY KEY (id),
  FOREIGN KEY (author_id) REFERENCES g47_members (id),
  FOREIGN KEY (parent_id) REFERENCES g47_entries (id),
  FOREIGN KEY (reply_to) REFERENCES g47_entries (id)
);
--> statement-breakpoint
CREATE INDEX g47_author_entries ON g47_entries (author_id, created_at);
--> statement-breakpoint
CREATE INDEX g47_thread ON g47_entries (parent_id, created_at);
--> statement-breakpoint
CREATE INDEX g47_addressed ON g47_entries (reply_to, created_at);
--> statement-breakpoint
CREATE TABLE g47_follows (
  id text NOT NULL,
  actor text NOT NULL,
  target text NOT NULL,
  created_at integer NOT NULL,
  PRIMARY KEY (actor, target),
  FOREIGN KEY (actor) REFERENCES g47_members (id),
  FOREIGN KEY (target) REFERENCES g47_members (id)
);
--> statement-breakpoint
CREATE INDEX g47_followers ON g47_follows (target, created_at);
--> statement-breakpoint
CREATE TABLE g47_blocks (
  actor text NOT NULL,
  target text NOT NULL,
  PRIMARY KEY (actor, target),
  FOREIGN KEY (actor) REFERENCES g47_members (id),
  FOREIGN KEY (target) REFERENCES g47_members (id)
);
--> statement-breakpoint
CREATE INDEX g47_blocked_by ON g47_blocks (target);
--> statement-breakpoint
CREATE TABLE g47_saved (
  actor text NOT NULL,
  post text NOT NULL,
  created_at integer NOT NULL,
  PRIMARY KEY (actor, post),
  FOREIGN KEY (actor) REFERENCES g47_members (id),
  FOREIGN KEY (post) REFERENCES g47_entries (id)
);
--> statement-breakpoint
CREATE TABLE g47_impacts (
  id text NOT NULL,
  actor text NOT NULL,
  post text NOT NULL,
  kind text NOT NULL,
  created_at integer NOT NULL,
  PRIMARY KEY (actor, post),
  FOREIGN KEY (actor) REFERENCES g47_members (id),
  FOREIGN KEY (post) REFERENCES g47_entries (id)
);
--> statement-breakpoint
CREATE INDEX g47_reactions ON g47_impacts (post, created_at);
--> statement-breakpoint
CREATE TABLE g47_reports (
  actor text NOT NULL,
  post text NOT NULL,
  reason text NOT NULL,
  created_at integer NOT NULL,
  PRIMARY KEY (actor, post),
  FOREIGN KEY (actor) REFERENCES g47_members (id),
  FOREIGN KEY (post) REFERENCES g47_entries (id)
);
--> statement-breakpoint
CREATE INDEX g47_moderation ON g47_reports (post, created_at);

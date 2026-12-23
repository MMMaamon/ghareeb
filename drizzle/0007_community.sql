CREATE TABLE g72_items (
  kind text NOT NULL,
  id text NOT NULL,
  actor text NOT NULL,
  target text,
  scope text,
  parent text,
  data text NOT NULL,
  created_at integer NOT NULL,
  updated_at integer NOT NULL,
  PRIMARY KEY (kind,id),
  FOREIGN KEY (actor) REFERENCES g47_members(id) ON DELETE CASCADE
);
--> statement-breakpoint
CREATE INDEX g72_actors ON g72_items (actor,kind);
--> statement-breakpoint
CREATE INDEX g72_scope ON g72_items (scope,kind);
--> statement-breakpoint
CREATE INDEX g72_recipient ON g72_items (target,kind);
--> statement-breakpoint
CREATE TABLE g72_versions (
  id text PRIMARY KEY NOT NULL,
  version integer NOT NULL
);
--> statement-breakpoint
CREATE TABLE g72_signals (
  member text PRIMARY KEY NOT NULL,
  social text,
  direct text,
  FOREIGN KEY (member) REFERENCES g47_members(id) ON DELETE CASCADE
);
--> statement-breakpoint
CREATE TABLE g72_dm_meta (
  message text PRIMARY KEY NOT NULL REFERENCES g47_direct(id) ON DELETE CASCADE,
  reply_to text REFERENCES g47_direct(id) ON DELETE SET NULL,
  care text,
  private_read integer NOT NULL DEFAULT 0
);
--> statement-breakpoint
CREATE TABLE g72_dm_prefs (
  actor text NOT NULL,
  target text NOT NULL,
  channel text NOT NULL,
  private_reads integer NOT NULL DEFAULT 0,
  pause_until integer NOT NULL DEFAULT 0,
  share_presence integer NOT NULL DEFAULT 0,
  typing_until integer NOT NULL DEFAULT 0,
  active_until integer NOT NULL DEFAULT 0,
  PRIMARY KEY (actor,target),
  FOREIGN KEY (actor,target) REFERENCES g47_follows(actor,target) ON DELETE CASCADE
);
--> statement-breakpoint
ALTER TABLE g47_entries ADD COLUMN moderated integer NOT NULL DEFAULT 0;

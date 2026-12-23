CREATE TABLE g47_direct (
  id text NOT NULL,
  channel text NOT NULL,
  sender text NOT NULL,
  recipient text NOT NULL,
  body text,
  created_at integer NOT NULL,
  seen_at integer,
  PRIMARY KEY (id),
  FOREIGN KEY (sender) REFERENCES g47_members (id),
  FOREIGN KEY (recipient) REFERENCES g47_members (id)
);
--> statement-breakpoint
CREATE UNIQUE INDEX g47_direct_thread ON g47_direct (channel, created_at);
--> statement-breakpoint
CREATE INDEX g47_direct_limit ON g47_direct (sender, created_at);
--> statement-breakpoint
CREATE INDEX g47_direct_inbox ON g47_direct (channel, recipient, seen_at);
--> statement-breakpoint
CREATE TABLE g47_direct_reports (
  actor text NOT NULL,
  message text NOT NULL,
  reason text NOT NULL,
  created_at integer NOT NULL,
  PRIMARY KEY (actor, message),
  FOREIGN KEY (actor) REFERENCES g47_members (id),
  FOREIGN KEY (message) REFERENCES g47_direct (id)
);

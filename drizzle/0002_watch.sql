CREATE TABLE g48_watch (
  actor text NOT NULL,
  post text NOT NULL,
  after_entry integer NOT NULL,
  PRIMARY KEY (actor, post),
  FOREIGN KEY (actor) REFERENCES g47_members (id),
  FOREIGN KEY (post) REFERENCES g47_entries (id)
);
--> statement-breakpoint
CREATE INDEX g48_watch_post ON g48_watch (post);

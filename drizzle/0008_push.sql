CREATE TABLE g73_devices (
  id text PRIMARY KEY NOT NULL,
  member text NOT NULL REFERENCES g47_members(id) ON DELETE CASCADE,
  session text NOT NULL REFERENCES g48_sessions(fingerprint) ON DELETE CASCADE,
  sealed text NOT NULL,
  activity integer NOT NULL DEFAULT 1,
  messages integer NOT NULL DEFAULT 1,
  linked_at integer NOT NULL,
  last_test integer NOT NULL DEFAULT 0,
  last_try integer NOT NULL DEFAULT 0,
  last_ok integer NOT NULL DEFAULT 0,
  retry_at integer NOT NULL DEFAULT 0,
  failures integer NOT NULL DEFAULT 0
);
--> statement-breakpoint
CREATE INDEX g73_device_owner ON g73_devices (member,session);
--> statement-breakpoint
CREATE INDEX g73_session ON g73_devices (session);
--> statement-breakpoint
CREATE TABLE g73_delivery (
  device text NOT NULL REFERENCES g73_devices(id) ON DELETE CASCADE,
  event text NOT NULL,
  stamp integer NOT NULL,
  PRIMARY KEY (device,event)
);
--> statement-breakpoint
CREATE INDEX g73_delivery_date ON g73_delivery (stamp);

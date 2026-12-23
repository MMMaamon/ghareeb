CREATE TABLE g48_accounts (
  id text PRIMARY KEY NOT NULL,
  login_key text NOT NULL,
  salt text NOT NULL,
  verifier text NOT NULL,
  rounds integer NOT NULL,
  created_at integer NOT NULL
);
--> statement-breakpoint
CREATE UNIQUE INDEX g48_account_lookup ON g48_accounts (login_key);
--> statement-breakpoint
CREATE TABLE g48_sessions (
  fingerprint text PRIMARY KEY NOT NULL,
  account_id text NOT NULL,
  expires_at integer NOT NULL,
  FOREIGN KEY (account_id) REFERENCES g48_accounts (id)
);
--> statement-breakpoint
CREATE INDEX g48_sessions_owner ON g48_sessions (account_id, expires_at);
--> statement-breakpoint
CREATE INDEX g48_sessions_expiry ON g48_sessions (expires_at);
--> statement-breakpoint
CREATE TABLE g48_quota (
  bucket text PRIMARY KEY NOT NULL,
  hits integer NOT NULL,
  until_at integer NOT NULL
);
--> statement-breakpoint
CREATE INDEX g48_quota_expiry ON g48_quota (until_at);

ALTER TABLE g47_entries ADD COLUMN quote_id text REFERENCES g47_entries (id);
--> statement-breakpoint
ALTER TABLE g47_entries ADD COLUMN quote_hidden integer NOT NULL DEFAULT 0;
--> statement-breakpoint
CREATE INDEX g52_by_source ON g47_entries (quote_id, created_at) WHERE quote_id IS NOT NULL;
--> statement-breakpoint
CREATE INDEX g52_stories ON g47_entries (created_at) WHERE quote_id IS NOT NULL AND quote_hidden = 0 AND body IS NOT NULL;
--> statement-breakpoint
CREATE INDEX g52_updates ON g47_entries (created_at) WHERE kind = 'reply' AND intent IN ('tried', 'repaired', 'changed') AND body IS NOT NULL;

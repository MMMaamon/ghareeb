ALTER TABLE g47_impacts ADD COLUMN thanked_at integer;
--> statement-breakpoint
CREATE UNIQUE INDEX g53_impact_id ON g47_impacts (id);
--> statement-breakpoint
CREATE INDEX g53_thanks ON g47_impacts (actor, thanked_at) WHERE thanked_at IS NOT NULL;

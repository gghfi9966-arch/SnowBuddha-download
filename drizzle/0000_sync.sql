CREATE TABLE pairs (a TEXT PRIMARY KEY, b TEXT UNIQUE, invite TEXT UNIQUE, expiry INTEGER);
--> statement-breakpoint
CREATE TABLE cards (pair TEXT REFERENCES pairs(a) ON DELETE CASCADE, sender TEXT, id TEXT, created INTEGER, image TEXT, PRIMARY KEY(pair,sender));
--> statement-breakpoint
CREATE TABLE limits (k TEXT PRIMARY KEY, until INTEGER, count INTEGER);
--> statement-breakpoint
CREATE INDEX expiry_index ON pairs(expiry);

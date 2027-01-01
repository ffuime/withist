CREATE TABLE groups (
  id TEXT PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  rev INTEGER NOT NULL DEFAULT 0,
  created INTEGER NOT NULL
);

CREATE TABLE members (
  group_id TEXT NOT NULL,
  id TEXT NOT NULL,
  token TEXT NOT NULL UNIQUE,   -- SHA-256。元の値は保存しない
  name TEXT NOT NULL,
  icon TEXT NOT NULL,
  tint TEXT NOT NULL,
  joined INTEGER NOT NULL,
  PRIMARY KEY (group_id, id)
) WITHOUT ROWID;

-- data が NULL の行は、削除されたことを伝えるために残す
CREATE TABLE records (
  group_id TEXT NOT NULL,
  id TEXT NOT NULL,
  type TEXT NOT NULL,
  rev INTEGER NOT NULL,
  data TEXT,
  PRIMARY KEY (group_id, id)
) WITHOUT ROWID;
CREATE INDEX records_rev ON records (group_id, rev);

-- data は base64。数値の配列に直す手間がかからないよう、文字のまま出し入れする
CREATE TABLE photos (
  group_id TEXT NOT NULL,
  hash TEXT NOT NULL,
  used INTEGER NOT NULL,
  data TEXT NOT NULL,
  PRIMARY KEY (group_id, hash)
);

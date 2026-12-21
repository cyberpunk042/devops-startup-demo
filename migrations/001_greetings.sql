-- One table, so the migration and integration test steps have something real to check.
CREATE TABLE greetings (
  id serial PRIMARY KEY,
  message text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

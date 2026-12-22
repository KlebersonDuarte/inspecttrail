#!/bin/sh
set -eu

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
  -v owner_password="$OWNER_PASSWORD" -v app_password="$APP_PASSWORD" <<'SQL'
CREATE ROLE inspecttrail_owner LOGIN PASSWORD :'owner_password';
CREATE ROLE inspecttrail_app LOGIN PASSWORD :'app_password';

CREATE DATABASE inspecttrail OWNER inspecttrail_owner;
REVOKE ALL ON DATABASE inspecttrail FROM PUBLIC;
GRANT CONNECT ON DATABASE inspecttrail TO inspecttrail_app;

\connect inspecttrail
ALTER SCHEMA public OWNER TO inspecttrail_owner;
GRANT USAGE ON SCHEMA public TO inspecttrail_app;
ALTER DEFAULT PRIVILEGES FOR ROLE inspecttrail_owner IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE ON TABLES TO inspecttrail_app;
ALTER DEFAULT PRIVILEGES FOR ROLE inspecttrail_owner IN SCHEMA public
  GRANT USAGE ON SEQUENCES TO inspecttrail_app;
SQL

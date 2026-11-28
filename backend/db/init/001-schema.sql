CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE IF NOT EXISTS users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  username VARCHAR(30) NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Precise coordinates are encrypted by the application. This table is private
-- and is never joined into public map responses.
CREATE TABLE IF NOT EXISTS private_user_locations (
  user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  point_ciphertext BYTEA NOT NULL,
  city_name VARCHAR(120) NOT NULL,
  state_code VARCHAR(12) NOT NULL,
  consented_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS anonymous_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  sender_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  recipient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  message_ciphertext BYTEA NOT NULL,
  is_anonymous BOOLEAN NOT NULL DEFAULT TRUE,
  status VARCHAR(20) NOT NULL DEFAULT 'in_transit',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  opened_at TIMESTAMPTZ,
  CHECK (status IN ('in_transit', 'arriving', 'delivered', 'replied'))
);
CREATE INDEX IF NOT EXISTS anonymous_messages_recipient_created_idx
  ON anonymous_messages(recipient_id, created_at DESC);
CREATE INDEX IF NOT EXISTS anonymous_messages_status_idx
  ON anonymous_messages(status);

-- Only the clipped, public street segment is stored as a PostGIS geometry.
-- Exact user points and the full Mapbox geometry are never persisted here.
CREATE TABLE IF NOT EXISTS delivery_routes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  message_id UUID NOT NULL UNIQUE REFERENCES anonymous_messages(id) ON DELETE CASCADE,
  public_id UUID NOT NULL UNIQUE DEFAULT gen_random_uuid(),
  origin_city VARCHAR(120) NOT NULL,
  origin_state VARCHAR(12) NOT NULL,
  destination_city VARCHAR(120) NOT NULL,
  destination_state VARCHAR(12) NOT NULL,
  journey_stops JSONB NOT NULL DEFAULT '[]'::jsonb,
  public_path geometry(LineString, 4326) NOT NULL,
  distance_meters INTEGER NOT NULL,
  animation_seconds INTEGER NOT NULL,
  started_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS delivery_routes_active_idx
  ON delivery_routes(started_at);
CREATE INDEX IF NOT EXISTS delivery_routes_public_path_gix
  ON delivery_routes USING GIST(public_path);

CREATE TABLE IF NOT EXISTS message_reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  message_id UUID NOT NULL REFERENCES anonymous_messages(id) ON DELETE CASCADE,
  reporter_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  reason VARCHAR(40) NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(message_id, reporter_id)
);

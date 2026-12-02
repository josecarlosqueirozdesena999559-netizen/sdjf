CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- Unified GIRO Users Table (Stores, Cyclists/Drivers, Admin — PII encrypted via AES-256-GCM + salted SHA-256)
CREATE TABLE IF NOT EXISTS users (
  id SERIAL PRIMARY KEY,
  role VARCHAR(20) NOT NULL CHECK (role IN ('user', 'driver', 'cyclist', 'store', 'admin')),
  full_name VARCHAR(160) NOT NULL,
  store_name VARCHAR(160),
  store_address TEXT,
  cpf_masked VARCHAR(24),
  document_hash VARCHAR(64) UNIQUE NOT NULL,
  document_encrypted TEXT NOT NULL DEFAULT '',
  contact VARCHAR(160),
  email VARCHAR(180) UNIQUE NOT NULL,
  phone VARCHAR(32),
  password_hash TEXT NOT NULL,
  transport_type VARCHAR(40) DEFAULT 'Bicicleta',
  bike_type VARCHAR(80),
  bike_color VARCHAR(60),
  bike_model VARCHAR(120) DEFAULT 'Bicicleta urbana',
  facial_photo_base64 TEXT,
  transport_photo_base64 TEXT,
  verification_status VARCHAR(20) NOT NULL DEFAULT 'aprovado' CHECK (verification_status IN ('em_analise', 'aprovado', 'reprovado')),
  rejection_reason TEXT,
  blocked_until TIMESTAMPTZ,
  decided_at TIMESTAMPTZ,
  avatar_url TEXT,
  rating NUMERIC(3,2) DEFAULT 4.95,
  lgpd_consent_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  lgpd_consent_ip VARCHAR(64),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_users_role ON users(role);
CREATE INDEX IF NOT EXISTS idx_users_email_active ON users(email) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_users_doc_hash ON users(document_hash);
CREATE INDEX IF NOT EXISTS idx_users_verification ON users(verification_status) WHERE deleted_at IS NULL;

-- Real-time Cyclist / Driver Spatial Locations (PostGIS)
CREATE TABLE IF NOT EXISTS driver_locations (
  driver_id INT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  transport_type VARCHAR(40) NOT NULL DEFAULT 'Bicicleta',
  lat DOUBLE PRECISION NOT NULL,
  lng DOUBLE PRECISION NOT NULL,
  geom GEOGRAPHY(POINT, 4326),
  is_online BOOLEAN DEFAULT TRUE,
  is_available BOOLEAN DEFAULT TRUE,
  plate_code VARCHAR(30) NOT NULL DEFAULT 'BIKE-100',
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Deliveries (Real-time Dispatch & History)
CREATE TABLE IF NOT EXISTS deliveries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  confirmation_code VARCHAR(4) NOT NULL,
  store_id INT REFERENCES users(id) ON DELETE SET NULL,
  driver_id INT REFERENCES users(id) ON DELETE SET NULL,
  store_name VARCHAR(160) NOT NULL,
  client_name VARCHAR(160) NOT NULL,
  client_whatsapp VARCHAR(32),
  pickup_address TEXT,
  pickup_lat DOUBLE PRECISION NOT NULL,
  pickup_lng DOUBLE PRECISION NOT NULL,
  dropoff_address TEXT NOT NULL,
  dropoff_lat DOUBLE PRECISION NOT NULL,
  dropoff_lng DOUBLE PRECISION NOT NULL,
  distance_km NUMERIC(6, 2) NOT NULL DEFAULT 1.0,
  fare_brl NUMERIC(8, 2) NOT NULL DEFAULT 5.00,
  payment_method VARCHAR(24) NOT NULL DEFAULT 'Pix',
  status VARCHAR(32) NOT NULL DEFAULT 'searching'
    CHECK (status IN ('searching', 'accepted', 'arrived', 'out_for_delivery', 'delivered', 'cancelled_by_user', 'cancelled_by_driver')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_deliveries_status ON deliveries(status);
CREATE INDEX IF NOT EXISTS idx_deliveries_store ON deliveries(store_id);
CREATE INDEX IF NOT EXISTS idx_deliveries_driver ON deliveries(driver_id);

-- Driver Ratings (Server-side average)
CREATE TABLE IF NOT EXISTS driver_ratings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  delivery_id UUID REFERENCES deliveries(id) ON DELETE SET NULL,
  driver_id VARCHAR(80) NOT NULL,
  stars SMALLINT NOT NULL CHECK (stars BETWEEN 1 AND 5),
  note VARCHAR(200),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ratings_driver ON driver_ratings(driver_id);

-- LGPD Audit Trail (Art. 18 & Art. 37 LGPD)
CREATE TABLE IF NOT EXISTS lgpd_audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id INT,
  action VARCHAR(64) NOT NULL,
  ip_address VARCHAR(64),
  metadata JSONB DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

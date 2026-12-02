CREATE EXTENSION IF NOT EXISTS postgis;

CREATE TABLE IF NOT EXISTS users (
  id SERIAL PRIMARY KEY,
  role VARCHAR(20) NOT NULL CHECK (role IN ('user', 'driver', 'store')),
  full_name VARCHAR(160) NOT NULL,
  store_name VARCHAR(160),
  store_address TEXT,
  cpf VARCHAR(20) NOT NULL,
  contact VARCHAR(160),
  email VARCHAR(160) UNIQUE NOT NULL,
  password_hash TEXT NOT NULL,
  transport_type VARCHAR(40) DEFAULT 'Bicicleta',
  bike_type VARCHAR(80),
  bike_color VARCHAR(60),
  facial_photo_base64 TEXT,
  transport_photo_base64 TEXT,
  verification_status VARCHAR(20) NOT NULL DEFAULT 'aprovado' CHECK (verification_status IN ('em_analise', 'aprovado', 'reprovado')),
  rejection_reason TEXT,
  blocked_until TIMESTAMPTZ,
  decided_at TIMESTAMPTZ,
  rating NUMERIC(3,2) DEFAULT 4.95,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS fuel_prices (
  id SERIAL PRIMARY KEY,
  region VARCHAR(80) NOT NULL DEFAULT 'Brasil',
  fuel_type VARCHAR(40) NOT NULL DEFAULT 'Gasolina Comum',
  price_per_liter NUMERIC(6,2) NOT NULL,
  source VARCHAR(120) NOT NULL DEFAULT 'ANP Observado',
  observed_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS h3_hexagons (
  h3_index VARCHAR(24) PRIMARY KEY,
  resolution INT NOT NULL DEFAULT 8,
  demand_score NUMERIC(4,2) NOT NULL DEFAULT 1.00,
  active_drivers INT NOT NULL DEFAULT 0,
  surge_multiplier NUMERIC(4,2) NOT NULL DEFAULT 1.00,
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS driver_locations (
  driver_id INT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  transport_type VARCHAR(20) NOT NULL CHECK (transport_type IN ('Bicicleta', 'Moto')),
  lat DOUBLE PRECISION NOT NULL,
  lng DOUBLE PRECISION NOT NULL,
  geom GEOGRAPHY(POINT, 4326),
  h3_index VARCHAR(24) NOT NULL,
  is_online BOOLEAN DEFAULT TRUE,
  is_available BOOLEAN DEFAULT TRUE,
  plate_code VARCHAR(30) NOT NULL DEFAULT 'EL-100',
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS partner_stores (
  id SERIAL PRIMARY KEY,
  name VARCHAR(140) NOT NULL,
  category VARCHAR(80) NOT NULL,
  street VARCHAR(160) NOT NULL,
  house_number VARCHAR(20) NOT NULL,
  lat DOUBLE PRECISION NOT NULL,
  lng DOUBLE PRECISION NOT NULL,
  geom GEOGRAPHY(POINT, 4326),
  h3_index VARCHAR(24) NOT NULL,
  eta_minutes INT NOT NULL DEFAULT 15,
  icon VARCHAR(60) NOT NULL DEFAULT 'storefront'
);

CREATE TABLE IF NOT EXISTS orders (
  id SERIAL PRIMARY KEY,
  user_id INT REFERENCES users(id) ON DELETE SET NULL,
  driver_id INT REFERENCES users(id) ON DELETE SET NULL,
  partner_store_id INT REFERENCES partner_stores(id) ON DELETE SET NULL,
  origin_address VARCHAR(200) NOT NULL,
  origin_lat DOUBLE PRECISION NOT NULL,
  origin_lng DOUBLE PRECISION NOT NULL,
  origin_h3 VARCHAR(24) NOT NULL,
  dest_address VARCHAR(200) NOT NULL,
  dest_lat DOUBLE PRECISION NOT NULL,
  dest_lng DOUBLE PRECISION NOT NULL,
  dest_h3 VARCHAR(24) NOT NULL,
  transport_type VARCHAR(20) NOT NULL,
  distance_km NUMERIC(6,2) NOT NULL,
  eta_minutes INT NOT NULL,
  fuel_price_used NUMERIC(6,2) NOT NULL,
  price_brl NUMERIC(8,2) NOT NULL,
  payment_method VARCHAR(40) NOT NULL DEFAULT 'Apple Pay',
  confirmation_code VARCHAR(6) NOT NULL DEFAULT '4829',
  status VARCHAR(30) NOT NULL DEFAULT 'searching',
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS order_events (
  id SERIAL PRIMARY KEY,
  order_id INT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  status VARCHAR(30) NOT NULL,
  note TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Seed preço observado da gasolina
INSERT INTO fuel_prices (region, fuel_type, price_per_liter, source)
SELECT 'Brasil', 'Gasolina Comum', 6.19, 'ANP Observado'
WHERE NOT EXISTS (SELECT 1 FROM fuel_prices);

-- Seed entregadores reais (Bike e Moto disponíveis no mapa)
INSERT INTO users (id, role, full_name, cpf, email, password_hash, transport_type, rating)
VALUES
  (1, 'driver', 'Lucas Ferreira', '111.222.333-44', 'lucas.bike@entregaleve.app', '$2a$10$placeholderhash0000000000000000000000000000000000', 'Bicicleta', 4.96),
  (2, 'driver', 'Mariana Alves', '222.333.444-55', 'mariana.bike@entregaleve.app', '$2a$10$placeholderhash0000000000000000000000000000000000', 'Bicicleta', 4.92),
  (3, 'driver', 'Rafael Costa', '333.444.555-66', 'rafael.moto@entregaleve.app', '$2a$10$placeholderhash0000000000000000000000000000000000', 'Moto', 4.90),
  (4, 'driver', 'Bruno Silva', '444.555.666-77', 'bruno.moto@entregaleve.app', '$2a$10$placeholderhash0000000000000000000000000000000000', 'Moto', 4.88)
ON CONFLICT (email) DO NOTHING;

SELECT setval('users_id_seq', GREATEST((SELECT MAX(id) FROM users), 10));

INSERT INTO driver_locations (driver_id, transport_type, lat, lng, geom, h3_index, is_online, is_available, plate_code)
VALUES
  (1, 'Bicicleta', -3.7885, -38.4845, ST_SetSRID(ST_MakePoint(-38.4845, -3.7885), 4326)::geography, '8880102881fffff', TRUE, TRUE, 'BIKE-204'),
  (2, 'Bicicleta', -3.7840, -38.4890, ST_SetSRID(ST_MakePoint(-38.4890, -3.7840), 4326)::geography, '8880102883fffff', TRUE, TRUE, 'BIKE-318'),
  (3, 'Moto',      -3.7810, -38.4815, ST_SetSRID(ST_MakePoint(-38.4815, -3.7810), 4326)::geography, '8880102885fffff', TRUE, TRUE, 'MOTO-881'),
  (4, 'Moto',      -3.7925, -38.4880, ST_SetSRID(ST_MakePoint(-38.4880, -3.7925), 4326)::geography, '8880102887fffff', TRUE, TRUE, 'MOTO-412')
ON CONFLICT (driver_id) DO NOTHING;

-- Seed lojas parceiras com endereço limpo (rua e número)
INSERT INTO partner_stores (id, name, category, street, house_number, lat, lng, geom, h3_index, eta_minutes, icon)
VALUES
  (1, 'Farmácia Central', 'Medicamentos', 'Av. Washington Soares', '420', -3.7790, -38.4820, ST_SetSRID(ST_MakePoint(-38.4820, -3.7790), 4326)::geography, '8880102881fffff', 15, 'cross.case.fill'),
  (2, 'Padaria Bom Dia', 'Padaria & Café', 'Rua João Regino', '510', -3.7820, -38.4875, ST_SetSRID(ST_MakePoint(-38.4875, -3.7820), 4326)::geography, '8880102883fffff', 12, 'cup.and.saucer.fill'),
  (3, 'Mercado São José', 'Mercearia', 'Rua Garcia Fortunato', '120', -3.7740, -38.4910, ST_SetSRID(ST_MakePoint(-38.4910, -3.7740), 4326)::geography, '8880102885fffff', 20, 'basket.fill'),
  (4, 'Pet Shop Amigo', 'Pet & Rações', 'Av. Eng. Santana Jr.', '980', -3.7685, -38.4840, ST_SetSRID(ST_MakePoint(-38.4840, -3.7685), 4326)::geography, '8880102887fffff', 18, 'pawprint.fill')
ON CONFLICT (id) DO NOTHING;

SELECT setval('partner_stores_id_seq', GREATEST((SELECT MAX(id) FROM partner_stores), 10));

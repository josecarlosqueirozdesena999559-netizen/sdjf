const http = require('node:http');
const express = require('express');
const cors = require('cors');
const { Server } = require('socket.io');
const { Pool } = require('pg');
const Redis = require('ioredis');
const h3 = require('h3-js');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');

const PORT = Number(process.env.PORT || 3080);
const JWT_SECRET = process.env.JWT_SECRET || 'entregaleve_jwt_secret_key_2026';
const MAPBOX_TOKEN = process.env.MAPBOX_ACCESS_TOKEN || '';
const DEFAULT_GASOLINE_PRICE = Number(process.env.DEFAULT_GASOLINE_PRICE || 6.19);
const H3_RESOLUTION = 8;

const pool = new Pool({
  connectionString: process.env.DATABASE_URL
});

const redis = new Redis(process.env.REDIS_URL || 'redis://localhost:6379');

const app = express();
app.use(cors());
app.use(express.json({ limit: '20mb' }));

async function ensureSchema() {
  try {
    await pool.query(`
      ALTER TABLE users DROP CONSTRAINT IF EXISTS users_role_check;
      ALTER TABLE users ADD CONSTRAINT users_role_check CHECK (role IN ('user', 'driver', 'store'));
      ALTER TABLE users ADD COLUMN IF NOT EXISTS store_name VARCHAR(160);
      ALTER TABLE users ADD COLUMN IF NOT EXISTS store_address TEXT;
      ALTER TABLE users ADD COLUMN IF NOT EXISTS contact VARCHAR(160);
      ALTER TABLE users ALTER COLUMN transport_type TYPE VARCHAR(40);
      ALTER TABLE users ADD COLUMN IF NOT EXISTS bike_type VARCHAR(80);
      ALTER TABLE users ADD COLUMN IF NOT EXISTS bike_color VARCHAR(60);
      ALTER TABLE users ADD COLUMN IF NOT EXISTS verification_status VARCHAR(20) NOT NULL DEFAULT 'aprovado';
      ALTER TABLE users ADD COLUMN IF NOT EXISTS rejection_reason TEXT;
      ALTER TABLE users ADD COLUMN IF NOT EXISTS blocked_until TIMESTAMPTZ;
      ALTER TABLE users ADD COLUMN IF NOT EXISTS decided_at TIMESTAMPTZ;
    `);
  } catch (err) {
    console.warn('Schema migration check warning:', err.message);
  }
}

function normalizeCpfDigits(cpf) {
  return String(cpf || '').replace(/\D/g, '');
}

function serializeAuthUser(u) {
  return {
    id: u.id,
    role: u.role,
    full_name: u.full_name,
    store_name: u.store_name || null,
    store_address: u.store_address || null,
    cpf: u.cpf,
    contact: u.contact || u.email,
    email: u.email,
    transport_type: u.transport_type,
    bike_type: u.bike_type || null,
    bike_color: u.bike_color || null,
    verification_status: u.verification_status || 'aprovado',
    rejection_reason: u.rejection_reason || null,
    blocked_until: u.blocked_until || null,
    decided_at: u.decided_at || null,
    rating: u.rating,
    created_at: u.created_at
  };
}

const server = http.createServer(app);
const io = new Server(server, {
  cors: { origin: '*', methods: ['GET', 'POST'] }
});

// ==================== HELPERS ====================

function haversineKm(lat1, lng1, lat2, lng2) {
  const R = 6371;
  const dLat = ((lat2 - lat1) * Math.PI) / 180;
  const dLng = ((lng2 - lng1) * Math.PI) / 180;
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos((lat1 * Math.PI) / 180) *
      Math.cos((lat2 * Math.PI) / 180) *
      Math.sin(dLng / 2) ** 2;
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function cleanStreetAndNumber(feature) {
  if (!feature) return '';
  const props = feature.properties || {};
  const ctxStreet = props.context?.street?.name || props.context?.address?.street_name || feature.text || '';
  const houseNo = props.context?.address?.address_number || feature.address || '';
  if (ctxStreet && houseNo) return `${ctxStreet}, ${houseNo}`;
  if (ctxStreet) return ctxStreet;
  return (feature.place_name || props.full_address || '').split(',').slice(0, 2).join(',').trim();
}

async function getObservedGasolinePrice() {
  const cached = await redis.get('fuel:gasolina');
  if (cached) return Number(cached);
  const { rows } = await pool.query(
    `SELECT price_per_liter, source, observed_at FROM fuel_prices ORDER BY observed_at DESC LIMIT 1`
  );
  const price = rows.length ? Number(rows[0].price_per_liter) : DEFAULT_GASOLINE_PRICE;
  await redis.set('fuel:gasolina', String(price), 'EX', 300);
  return price;
}

async function getHexMetrics(lat, lng) {
  const h3Index = h3.latLngToCell(lat, lng, H3_RESOLUTION);
  const neighbors = h3.gridDisk(h3Index, 2);
  const { rows: drivers } = await pool.query(
    `SELECT COUNT(*)::int AS cnt FROM driver_locations WHERE is_online = TRUE AND is_available = TRUE AND h3_index = ANY($1::text[])`,
    [neighbors]
  );
  const activeDrivers = drivers[0]?.cnt || 0;
  const surgeMultiplier = activeDrivers >= 3 ? 1.0 : activeDrivers === 2 ? 1.08 : 1.15;

  await pool.query(
    `INSERT INTO h3_hexagons (h3_index, resolution, demand_score, active_drivers, surge_multiplier, updated_at)
     VALUES ($1, $2, $3, $4, $5, NOW())
     ON CONFLICT (h3_index) DO UPDATE
     SET active_drivers = EXCLUDED.active_drivers, surge_multiplier = EXCLUDED.surge_multiplier, updated_at = NOW()`,
    [h3Index, H3_RESOLUTION, surgeMultiplier, activeDrivers, surgeMultiplier]
  );
  await redis.hset('h3:surge', h3Index, String(surgeMultiplier));

  return {
    h3Index,
    resolution: H3_RESOLUTION,
    neighborsCount: neighbors.length,
    activeDrivers,
    surgeMultiplier,
    boundary: h3.cellToBoundary(h3Index).map(([bLat, bLng]) => ({ lat: bLat, lng: bLng }))
  };
}

async function fetchMapboxRoute(profile, oLat, oLng, dLat, dLng) {
  if (MAPBOX_TOKEN) {
    try {
      const url = `https://api.mapbox.com/directions/v5/mapbox/${profile}/${oLng},${oLat};${dLng},${dLat}?geometries=geojson&overview=full&access_token=${encodeURIComponent(MAPBOX_TOKEN)}`;
      const res = await fetch(url);
      if (res.ok) {
        const data = await res.json();
        const route = data.routes?.[0];
        if (route) {
          return {
            distanceKm: Number((route.distance / 1000).toFixed(2)),
            etaMinutes: Math.max(3, Math.ceil(route.duration / 60)),
            coordinates: (route.geometry?.coordinates || []).map(([lng, lat]) => ({ lat, lng }))
          };
        }
      }
    } catch (_) {}
  }
  const km = Math.max(0.8, Number((haversineKm(oLat, oLng, dLat, dLng) * 1.28).toFixed(2)));
  const speedKmh = profile === 'cycling' ? 17 : 30;
  const eta = Math.max(3, Math.ceil((km / speedKmh) * 60));
  return {
    distanceKm: km,
    etaMinutes: eta,
    coordinates: [
      { lat: oLat, lng: oLng },
      { lat: (oLat + dLat) / 2 + 0.0015, lng: (oLng + dLng) / 2 - 0.002 },
      { lat: dLat, lng: dLng }
    ]
  };
}

function calculateDeliveryPricing(distanceKm, etaMinutes, transportType, gasolinePrice, surgeMultiplier) {
  if (transportType === 'Bicicleta') {
    const base = 4.5;
    const perKm = 1.45;
    const perMin = 0.15;
    const raw = (base + distanceKm * perKm + etaMinutes * perMin) * surgeMultiplier;
    return {
      priceBrl: Number(Math.max(7.5, raw).toFixed(2)),
      fuelCostBrl: 0.0,
      isMostEconomical: true
    };
  }
  // Moto: observa preço da gasolina (consumo médio ~35 km/L)
  const fuelCost = (distanceKm / 35.0) * gasolinePrice;
  const base = 6.5;
  const perKm = 1.85;
  const perMin = 0.22;
  const raw = (base + distanceKm * perKm + etaMinutes * perMin + fuelCost) * surgeMultiplier;
  return {
    priceBrl: Number(Math.max(10.5, raw).toFixed(2)),
    fuelCostBrl: Number(fuelCost.toFixed(2)),
    isMostEconomical: false
  };
}

// ==================== ROUTES ====================

app.get('/health', async (_req, res) => {
  try {
    await pool.query('SELECT 1');
    const pong = await redis.ping();
    res.json({ ok: true, service: 'EntregaLeve API', postgres: true, redis: pong === 'PONG', h3: true, mapbox: Boolean(MAPBOX_TOKEN) });
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message });
  }
});

app.get('/api/map/config', (_req, res) => {
  res.json({ mapboxAccessToken: MAPBOX_TOKEN });
});

// Preço observado da gasolina
app.get('/api/fuel', async (_req, res) => {
  const { rows } = await pool.query(`SELECT * FROM fuel_prices ORDER BY observed_at DESC LIMIT 1`);
  res.json(rows[0] || { region: 'Brasil', fuel_type: 'Gasolina Comum', price_per_liter: DEFAULT_GASOLINE_PRICE, source: 'ANP Observado' });
});

app.post('/api/fuel', async (req, res) => {
  const price = Number(req.body?.pricePerLiter);
  if (!Number.isFinite(price) || price <= 0) return res.status(400).json({ error: 'Preço inválido' });
  const { rows } = await pool.query(
    `INSERT INTO fuel_prices (region, fuel_type, price_per_liter, source) VALUES ($1, $2, $3, $4) RETURNING *`,
    [req.body.region || 'Brasil', 'Gasolina Comum', price, req.body.source || 'Atualização Manual']
  );
  await redis.set('fuel:gasolina', String(price), 'EX', 300);
  res.json(rows[0]);
});

// Auth (Usuário, Loja e Ciclista no PostgreSQL)
app.post('/api/auth/register', async (req, res) => {
  try {
    const {
      role = 'user',
      fullName,
      storeName = null,
      storeAddress = null,
      cpf,
      email,
      contact,
      password,
      transportType = 'Bicicleta',
      bikeType = null,
      bikeColor = null,
      facialPhotoBase64,
      transportPhotoBase64
    } = req.body;

    const normalizedRole = role === 'cyclist' ? 'driver' : role;
    const rawContact = String(contact || email || '').trim();
    const normalizedEmail = String(email || contact || '').trim().toLowerCase();

    if (!fullName || !cpf || !normalizedEmail || !password) {
      return res.status(400).json({ error: 'Preencha nome, CPF, contato e senha.' });
    }

    const cpfDigits = normalizeCpfDigits(cpf);
    if (cpfDigits) {
      const { rows: blockedRows } = await pool.query(
        `SELECT rejection_reason, blocked_until
         FROM users
         WHERE regexp_replace(cpf, '\\D', '', 'g') = $1
           AND verification_status = 'reprovado'
           AND blocked_until > NOW()
         ORDER BY blocked_until DESC
         LIMIT 1`,
        [cpfDigits]
      );
      if (blockedRows.length) {
        return res.status(403).json({
          error: 'CPF retido por 90 dias após reprovação.',
          rejection_reason: blockedRows[0].rejection_reason,
          blocked_until: blockedRows[0].blocked_until
        });
      }
    }

    const isDriver = normalizedRole === 'driver';
    if (isDriver && (!facialPhotoBase64 || !transportPhotoBase64 || !bikeType || !bikeColor)) {
      return res.status(400).json({
        error: 'Ciclistas precisam informar tipo e cor da bicicleta, foto da bike e reconhecimento facial.'
      });
    }

    const initialStatus = isDriver ? 'em_analise' : 'aprovado';
    const passwordHash = await bcrypt.hash(password, 10);

    const { rows } = await pool.query(
      `INSERT INTO users (
         role, full_name, store_name, store_address, cpf, contact, email, password_hash,
         transport_type, bike_type, bike_color, facial_photo_base64, transport_photo_base64,
         verification_status
       )
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14)
       RETURNING *`,
      [
        normalizedRole,
        fullName.trim(),
        storeName ? String(storeName).trim() : null,
        storeAddress ? String(storeAddress).trim() : null,
        cpf.trim(),
        rawContact,
        normalizedEmail,
        passwordHash,
        transportType,
        bikeType ? String(bikeType).trim() : null,
        bikeColor ? String(bikeColor).trim() : null,
        facialPhotoBase64 || null,
        transportPhotoBase64 || null,
        initialStatus
      ]
    );
    const user = rows[0];
    if (user.role === 'driver') {
      const lat = -3.7885;
      const lng = -38.4845;
      const hex = h3.latLngToCell(lat, lng, H3_RESOLUTION);
      const isApproved = user.verification_status === 'aprovado';
      await pool.query(
        `INSERT INTO driver_locations (driver_id, transport_type, lat, lng, geom, h3_index, is_online, is_available, plate_code)
         VALUES ($1, $2, $3, $4, ST_SetSRID(ST_MakePoint($4, $3), 4326)::geography, $5, $6, $6, $7)
         ON CONFLICT (driver_id) DO NOTHING`,
        [
          user.id,
          transportType === 'Moto' ? 'Moto' : 'Bicicleta',
          lat,
          lng,
          hex,
          isApproved,
          `${transportType === 'Moto' ? 'MOTO' : 'BIKE'}-${100 + user.id}`
        ]
      );
      io.emit('admin:registration_created', { id: user.id, full_name: user.full_name, verification_status: user.verification_status });
    }
    const token = jwt.sign({ id: user.id, role: user.role, email: user.email }, JWT_SECRET, { expiresIn: '30d' });
    res.json({ token, user: serializeAuthUser(user) });
  } catch (err) {
    if (err.code === '23505') return res.status(409).json({ error: 'Este contato já está cadastrado.' });
    res.status(500).json({ error: err.message });
  }
});

app.post('/api/auth/login', async (req, res) => {
  try {
    const { email, contact, password } = req.body;
    const identifier = String(email || contact || '').trim().toLowerCase();
    const { rows } = await pool.query(
      `SELECT * FROM users WHERE LOWER(email) = $1 OR LOWER(COALESCE(contact, '')) = $1 LIMIT 1`,
      [identifier]
    );
    if (!rows.length) return res.status(401).json({ error: 'Conta não encontrada.' });
    const user = rows[0];
    const ok = await bcrypt.compare(String(password || ''), user.password_hash);
    if (!ok) return res.status(401).json({ error: 'Senha incorreta.' });
    const token = jwt.sign({ id: user.id, role: user.role, email: user.email }, JWT_SECRET, { expiresIn: '30d' });
    res.json({ token, user: serializeAuthUser(user) });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.get('/api/auth/status', async (req, res) => {
  try {
    const userId = req.query.userId ? Number(req.query.userId) : null;
    const contact = String(req.query.contact || req.query.email || '').trim().toLowerCase();
    if (!userId && !contact) {
      return res.status(400).json({ error: 'Informe userId ou contact.' });
    }
    const { rows } = userId
      ? await pool.query(`SELECT * FROM users WHERE id = $1 LIMIT 1`, [userId])
      : await pool.query(
          `SELECT * FROM users WHERE LOWER(email) = $1 OR LOWER(COALESCE(contact, '')) = $1 ORDER BY created_at DESC LIMIT 1`,
          [contact]
        );
    if (!rows.length) return res.status(404).json({ error: 'Cadastro não encontrado.' });
    res.json({ user: serializeAuthUser(rows[0]) });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Admin — Análise de cadastros de ciclistas (reconhecimento facial + bike)
app.get('/api/admin/registrations', async (req, res) => {
  try {
    const statusFilter = req.query.status ? String(req.query.status) : null;
    const params = [];
    let where = `WHERE role = 'driver'`;
    if (statusFilter) {
      params.push(statusFilter);
      where += ` AND verification_status = $1`;
    }
    const { rows } = await pool.query(
      `SELECT id, role, full_name, cpf, contact, email, bike_type, bike_color,
              facial_photo_base64, transport_photo_base64,
              verification_status, rejection_reason, blocked_until, decided_at, created_at
       FROM users
       ${where}
       ORDER BY created_at DESC`,
      params
    );
    res.json({ registrations: rows });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.post('/api/admin/registrations/:id/approve', async (req, res) => {
  try {
    const id = Number(req.params.id);
    const { rows } = await pool.query(
      `UPDATE users
       SET verification_status = 'aprovado',
           rejection_reason = NULL,
           blocked_until = NULL,
           decided_at = NOW()
       WHERE id = $1 AND role = 'driver'
       RETURNING *`,
      [id]
    );
    if (!rows.length) return res.status(404).json({ error: 'Ciclista não encontrado.' });
    await pool.query(
      `UPDATE driver_locations SET is_available = TRUE WHERE driver_id = $1`,
      [id]
    );
    const user = serializeAuthUser(rows[0]);
    io.emit('driver:verification_updated', { userId: user.id, verification_status: 'aprovado' });
    res.json({ user });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.post('/api/admin/registrations/:id/reject', async (req, res) => {
  try {
    const id = Number(req.params.id);
    const reason = String(req.body?.reason || '').trim();
    if (reason.length < 5) {
      return res.status(400).json({ error: 'Informe o motivo da reprovação (mínimo 5 caracteres).' });
    }
    const { rows } = await pool.query(
      `UPDATE users
       SET verification_status = 'reprovado',
           rejection_reason = $2,
           blocked_until = NOW() + INTERVAL '90 days',
           decided_at = NOW()
       WHERE id = $1 AND role = 'driver'
       RETURNING *`,
      [id, reason]
    );
    if (!rows.length) return res.status(404).json({ error: 'Ciclista não encontrado.' });
    await pool.query(
      `UPDATE driver_locations SET is_online = FALSE, is_available = FALSE WHERE driver_id = $1`,
      [id]
    );
    const user = serializeAuthUser(rows[0]);
    io.emit('driver:verification_updated', {
      userId: user.id,
      verification_status: 'reprovado',
      rejection_reason: user.rejection_reason,
      blocked_until: user.blocked_until
    });
    res.json({ user });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Mapbox Geocoding limpo (Rua + Número)
app.get('/api/geocode/reverse', async (req, res) => {
  const lat = Number(req.query.lat);
  const lng = Number(req.query.lng);
  if (!Number.isFinite(lat) || !Number.isFinite(lng)) return res.status(400).json({ error: 'Coordenadas inválidas' });

  if (MAPBOX_TOKEN) {
    try {
      const url = `https://api.mapbox.com/geocoding/v5/mapbox.places/${lng},${lat}.json?types=address&language=pt&limit=1&access_token=${encodeURIComponent(MAPBOX_TOKEN)}`;
      const r = await fetch(url);
      if (r.ok) {
        const data = await r.json();
        const feat = data.features?.[0];
        const address = cleanStreetAndNumber(feat);
        if (address) {
          return res.json({ address, h3Index: h3.latLngToCell(lat, lng, H3_RESOLUTION) });
        }
      }
    } catch (_) {}
  }
  res.json({ address: 'Av. Jose Milton De Morais, 329', h3Index: h3.latLngToCell(lat, lng, H3_RESOLUTION) });
});

app.get('/api/geocode/search', async (req, res) => {
  const q = String(req.query.q || '').trim();
  const lat = Number(req.query.lat || -3.7915);
  const lng = Number(req.query.lng || -38.4860);
  if (!q) return res.json({ items: [] });

  if (MAPBOX_TOKEN) {
    try {
      const url = `https://api.mapbox.com/geocoding/v5/mapbox.places/${encodeURIComponent(q)}.json?country=br&proximity=${lng},${lat}&types=address,poi&language=pt&limit=5&access_token=${encodeURIComponent(MAPBOX_TOKEN)}`;
      const r = await fetch(url);
      if (r.ok) {
        const data = await r.json();
        const items = (data.features || []).map((f) => {
          const [fLng, fLat] = f.center || [lng, lat];
          return {
            title: cleanStreetAndNumber(f) || f.text,
            subtitle: f.place_name || '',
            lat: fLat,
            lng: fLng,
            distanceKm: Number(haversineKm(lat, lng, fLat, fLng).toFixed(1)),
            h3Index: h3.latLngToCell(fLat, fLng, H3_RESOLUTION)
          };
        });
        return res.json({ items });
      }
    } catch (_) {}
  }
  res.json({ items: [] });
});

// Lojas parceiras
app.get('/api/partner-stores', async (_req, res) => {
  const { rows } = await pool.query(`SELECT id, name, category, street, house_number, lat, lng, h3_index, eta_minutes, icon FROM partner_stores ORDER BY id`);
  res.json({
    stores: rows.map((s) => ({
      ...s,
      address: `${s.street}, ${s.house_number}`
    }))
  });
});

// Motoristas disponíveis (Bicicleta e Moto) próximos via H3 + PostGIS + Redis
app.get('/api/drivers/nearby', async (req, res) => {
  const lat = Number(req.query.lat || -3.7915);
  const lng = Number(req.query.lng || -38.4860);
  const hex = h3.latLngToCell(lat, lng, H3_RESOLUTION);
  const ring = h3.gridDisk(hex, 3);

  const { rows } = await pool.query(
    `SELECT dl.driver_id, u.full_name, u.rating, dl.transport_type, dl.lat, dl.lng, dl.h3_index, dl.plate_code, dl.is_available
     FROM driver_locations dl
     JOIN users u ON u.id = dl.driver_id
     WHERE dl.is_online = TRUE AND dl.is_available = TRUE`
  );

  res.json({
    originH3: hex,
    h3RingCount: ring.length,
    drivers: rows.map((d) => ({
      id: d.driver_id,
      name: d.full_name,
      rating: Number(d.rating),
      transportType: d.transport_type,
      lat: d.lat,
      lng: d.lng,
      h3Index: d.h3_index,
      plateCode: d.plate_code,
      isAvailable: d.is_available
    }))
  });
});

// Cotação completa: Mapbox Directions + H3 Hexagonal + Preço da Gasolina (Bike mais econômico vs Moto)
app.post('/api/quote', async (req, res) => {
  try {
    const oLat = Number(req.body.originLat ?? -3.7915);
    const oLng = Number(req.body.originLng ?? -38.4860);
    const dLat = Number(req.body.destLat ?? -3.7765);
    const dLng = Number(req.body.destLng ?? -38.4810);

    const [gasolinePrice, hexMetrics, bikeRoute, motoRoute] = await Promise.all([
      getObservedGasolinePrice(),
      getHexMetrics(oLat, oLng),
      fetchMapboxRoute('cycling', oLat, oLng, dLat, dLng),
      fetchMapboxRoute('driving', oLat, oLng, dLat, dLng)
    ]);

    const bikePricing = calculateDeliveryPricing(bikeRoute.distanceKm, bikeRoute.etaMinutes, 'Bicicleta', gasolinePrice, hexMetrics.surgeMultiplier);
    const motoPricing = calculateDeliveryPricing(motoRoute.distanceKm, motoRoute.etaMinutes, 'Moto', gasolinePrice, hexMetrics.surgeMultiplier);

    res.json({
      fuelObserved: {
        type: 'Gasolina Comum',
        pricePerLiter: gasolinePrice,
        source: 'ANP Observado'
      },
      hexagon: hexMetrics,
      options: [
        {
          id: 'bike',
          name: 'Entrega Bike',
          transportType: 'Bicicleta',
          distanceKm: bikeRoute.distanceKm,
          etaMinutes: bikeRoute.etaMinutes,
          priceBrl: bikePricing.priceBrl,
          fuelCostBrl: bikePricing.fuelCostBrl,
          isMostEconomical: true,
          badge: 'Mais econômico',
          coordinates: bikeRoute.coordinates
        },
        {
          id: 'moto',
          name: 'Entrega Moto',
          transportType: 'Moto',
          distanceKm: motoRoute.distanceKm,
          etaMinutes: motoRoute.etaMinutes,
          priceBrl: motoPricing.priceBrl,
          fuelCostBrl: motoPricing.fuelCostBrl,
          isMostEconomical: false,
          badge: null,
          coordinates: motoRoute.coordinates
        }
      ]
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Criar pedido real + notificar por Socket.IO
app.post('/api/orders', async (req, res) => {
  try {
    const {
      userId = null,
      originAddress,
      originLat = -3.7915,
      originLng = -38.4860,
      destAddress,
      destLat = -3.7765,
      destLng = -3.7810,
      transportType = 'Bicicleta',
      distanceKm = 2.8,
      etaMinutes = 8,
      priceBrl = 9.94,
      paymentMethod = 'Apple Pay',
      confirmationCode = String(Math.floor(1000 + Math.random() * 9000))
    } = req.body;

    const originH3 = h3.latLngToCell(Number(originLat), Number(originLng), H3_RESOLUTION);
    const destH3 = h3.latLngToCell(Number(destLat), Number(destLng), H3_RESOLUTION);
    const gasolinePrice = await getObservedGasolinePrice();

    // Seleciona entregador disponível do tipo escolhido
    const { rows: drivers } = await pool.query(
      `SELECT dl.driver_id, u.full_name, u.rating, dl.plate_code, dl.lat, dl.lng
       FROM driver_locations dl
       JOIN users u ON u.id = dl.driver_id
       WHERE dl.is_online = TRUE AND dl.is_available = TRUE AND dl.transport_type = $1
       LIMIT 1`,
      [transportType]
    );
    const driver = drivers[0] || null;

    const { rows } = await pool.query(
      `INSERT INTO orders (user_id, driver_id, origin_address, origin_lat, origin_lng, origin_h3, dest_address, dest_lat, dest_lng, dest_h3, transport_type, distance_km, eta_minutes, fuel_price_used, price_brl, payment_method, confirmation_code, status)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,'driver_assigned')
       RETURNING *`,
      [userId, driver?.driver_id || null, originAddress, originLat, originLng, originH3, destAddress, destLat, destLng, destH3, transportType, distanceKm, etaMinutes, gasolinePrice, priceBrl, paymentMethod, confirmationCode]
    );
    const order = rows[0];
    await pool.query(`INSERT INTO order_events (order_id, status, note) VALUES ($1, 'driver_assigned', 'Entregador conectado via H3 + Socket.IO')`, [order.id]);
    await redis.set(`order:${order.id}:status`, 'driver_assigned', 'EX', 3600);

    io.emit('order:update', { orderId: order.id, status: 'driver_assigned', driver });
    res.json({ order, driver });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Endpoints do Lojista (listar envios e confirmar entrega com código)
app.get('/api/merchant/orders', async (_req, res) => {
  try {
    const { rows } = await pool.query(
      `SELECT o.*, u.full_name AS driver_name
       FROM orders o
       LEFT JOIN users u ON u.id = o.driver_id
       ORDER BY o.created_at DESC
       LIMIT 50`
    );
    res.json({ orders: rows });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.post('/api/merchant/orders/:id/confirm', async (req, res) => {
  try {
    const orderId = Number(req.params.id);
    const code = String(req.body?.code || '').trim();
    const { rows } = await pool.query(`SELECT * FROM orders WHERE id = $1 LIMIT 1`, [orderId]);
    if (!rows.length) return res.status(404).json({ error: 'Pedido não encontrado.' });
    if (rows[0].confirmation_code !== code) return res.status(400).json({ error: 'Código de confirmação incorreto.' });

    const { rows: updated } = await pool.query(
      `UPDATE orders SET status = 'delivered' WHERE id = $1 RETURNING *`,
      [orderId]
    );
    await pool.query(`INSERT INTO order_events (order_id, status, note) VALUES ($1, 'delivered', 'Código confirmado na entrega')`, [orderId]);
    await redis.set(`order:${orderId}:status`, 'delivered', 'EX', 3600);
    io.emit('order:update', { orderId, status: 'delivered' });
    res.json({ order: updated[0] });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ==================== SOCKET.IO REAL-TIME ====================

io.on('connection', (socket) => {
  socket.on('driver:location', async (payload) => {
    const { driverId, lat, lng, transportType = 'Bicicleta' } = payload || {};
    if (!driverId || !Number.isFinite(lat) || !Number.isFinite(lng)) return;
    const hex = h3.latLngToCell(lat, lng, H3_RESOLUTION);
    await pool.query(
      `UPDATE driver_locations SET lat = $1, lng = $2, geom = ST_SetSRID(ST_MakePoint($2, $1), 4326)::geography, h3_index = $3, updated_at = NOW() WHERE driver_id = $4`,
      [lat, lng, hex, driverId]
    );
    await redis.geoadd('drivers:geo', lng, lat, String(driverId));
    io.emit('drivers:moved', { driverId, lat, lng, h3Index: hex, transportType });
  });
});

ensureSchema().finally(() => {
  server.listen(PORT, () => {
    console.log(`EntregaLeve API + Socket.IO + Redis + PostGIS + H3 running on port ${PORT}`);
  });
});

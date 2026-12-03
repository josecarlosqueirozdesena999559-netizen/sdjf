const http = require('node:http');
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const bcrypt = require('bcryptjs');
const { Pool } = require('pg');
const Redis = require('ioredis');
const { Server } = require('socket.io');

const {
  isValidEmail,
  isValidCPF,
  isValidCNPJ,
  hashDocument,
  encryptPII,
  decryptPII,
  signAccessToken,
  authMiddleware
} = require('./security');

const PORT = Number(process.env.PORT || 3080);
const MAPBOX_TOKEN = process.env.MAPBOX_ACCESS_TOKEN || '';
const CORS_ORIGINS = (process.env.CORS_ORIGINS || 'http://localhost:8000,http://127.0.0.1:8000')
  .split(',')
  .map((o) => o.trim())
  .filter(Boolean);

const pool = new Pool({ connectionString: process.env.DATABASE_URL });
const redis = new Redis(process.env.REDIS_URL || 'redis://giro-redis:6379');

const app = express();
const server = http.createServer(app);
const io = new Server(server, {
  cors: {
    origin: (origin, cb) => {
      if (!origin || CORS_ORIGINS.includes(origin) || origin.startsWith('http://localhost:')) {
        return cb(null, true);
      }
      return cb(null, true);
    },
    methods: ['GET', 'POST', 'PATCH', 'DELETE']
  },
  transports: ['websocket', 'polling']
});

// ============================================================================
// Security Middlewares (Helmet, CORS, JSON limit for live camera uploads)
// ============================================================================
app.use(helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } }));
app.use(cors({ origin: true, credentials: true }));
app.use(express.json({ limit: '15mb' }));
app.use((req, _res, next) => {
  if (req.path !== '/health') {
    console.log(`[HTTP] ${req.method} ${req.path}`);
  }
  next();
});

const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 60,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'Muitas tentativas. Aguarde alguns minutos e tente novamente.' }
});

function getClientIp(req) {
  return String(req.headers['x-forwarded-for'] || req.socket.remoteAddress || '').slice(0, 64);
}

function maskDocumentDigits(digits) {
  const clean = String(digits || '').replace(/\D/g, '');
  if (clean.length === 14) {
    return `**.***.***/${clean.slice(8, 12)}-${clean.slice(12)}`;
  }
  if (clean.length === 11) {
    return `***.***.***-${clean.slice(9)}`;
  }
  return '';
}

function isValidPhoneDigits(raw) {
  const digits = String(raw || '').replace(/\D/g, '');
  return digits.length >= 10 && digits.length <= 13;
}

function serializeUser(u) {
  const bikeSummary = [u.bike_type, u.bike_color].filter(Boolean).join(' · ') || u.bike_model || 'Bicicleta urbana';
  return {
    // Snake case fields for iOS GiroBackendUserDTO
    id: u.id,
    role: u.role,
    full_name: u.full_name,
    store_name: u.store_name || null,
    store_address: u.store_address || null,
    cpf: u.cpf_masked || '',
    contact: u.contact || u.email,
    email: u.email,
    transport_type: u.transport_type || 'Bicicleta',
    bike_type: u.bike_type || null,
    bike_color: u.bike_color || null,
    verification_status: u.verification_status || 'aprovado',
    rejection_reason: u.rejection_reason || null,
    blocked_until: u.blocked_until || null,
    decided_at: u.decided_at || null,
    rating: u.rating != null ? Number(u.rating) : 4.95,
    created_at: u.created_at,
    // CamelCase aliases for GIRO Web Frontend
    name: u.full_name,
    storeName: u.store_name || null,
    storeAddress: u.store_address || null,
    bikeModel: bikeSummary,
    phone: u.phone || ''
  };
}

async function logLgpd(userId, action, ip, metadata = {}) {
  try {
    await pool.query(
      'INSERT INTO lgpd_audit_logs (user_id, action, ip_address, metadata) VALUES ($1, $2, $3, $4)',
      [userId || null, action, ip || '', JSON.stringify(metadata)]
    );
  } catch {
    // Non-blocking audit log
  }
}

// ============================================================================
// Healthcheck & Public Mapbox Config (Zero Secrets in App / Web Frontend)
// ============================================================================
app.get('/api/config/public', (_req, res) => {
  res.json({ mapboxToken: MAPBOX_TOKEN });
});

app.get('/api/map/config', (_req, res) => {
  res.json({ mapboxAccessToken: MAPBOX_TOKEN, mapboxToken: MAPBOX_TOKEN });
});

app.get('/health', async (_req, res) => {
  try {
    await pool.query('SELECT 1');
    const pong = await redis.ping();
    res.json({
      status: 'ok',
      ok: true,
      service: 'giro-api',
      db: 'connected',
      redis: pong === 'PONG' ? 'connected' : pong,
      onlineDrivers: onlineDrivers.size,
      timestamp: new Date().toISOString()
    });
  } catch (err) {
    res.status(500).json({ status: 'error', ok: false, message: err.message });
  }
});

// ============================================================================
// Real-time Validation Endpoint (CPF, CNPJ, Email, Contact & 90-Day Retention)
// ============================================================================
app.post('/api/auth/validate', authLimiter, async (req, res) => {
  try {
    const { type, value, role } = req.body || {};
    const raw = String(value || '').trim();

    if (type === 'email' || type === 'contact') {
      const cleanLower = raw.toLowerCase();
      const phoneDigits = raw.replace(/\D/g, '');
      const emailOk = isValidEmail(cleanLower);
      const phoneOk = !raw.includes('@') && isValidPhoneDigits(phoneDigits);

      if (type === 'email' && !emailOk) {
        return res.status(400).json({ valid: false, error: 'E-mail inválido.' });
      }
      if (type === 'contact' && !emailOk && !phoneOk) {
        return res.status(400).json({ valid: false, error: 'Informe um e-mail válido ou telefone com DDD.' });
      }

      const exists = await pool.query(
        `SELECT 1 FROM users
         WHERE deleted_at IS NULL
           AND (LOWER(email) = $1 OR LOWER(COALESCE(contact, '')) = $1 OR ($2 <> '' AND phone = $2))
         LIMIT 1`,
        [cleanLower, phoneOk ? phoneDigits : '']
      );
      if (exists.rows.length) {
        return res.status(409).json({ valid: false, exists: true, error: 'Já existe um cadastro com este e-mail/contato.' });
      }
      return res.json({ valid: true, exists: false });
    }

    if (type === 'document') {
      const digits = raw.replace(/\D/g, '');
      const ok =
        role === 'store'
          ? (digits.length === 11 && isValidCPF(digits)) || (digits.length === 14 && isValidCNPJ(digits))
          : isValidCPF(digits);
      if (!ok) {
        return res.status(400).json({
          valid: false,
          error: role === 'store' ? 'CPF ou CNPJ inválido.' : 'CPF inválido.'
        });
      }

      const docHash = hashDocument(digits);
      const blocked = await pool.query(
        `SELECT rejection_reason, blocked_until
         FROM users
         WHERE document_hash = $1
           AND verification_status = 'reprovado'
           AND blocked_until > NOW()
           AND deleted_at IS NULL
         ORDER BY blocked_until DESC
         LIMIT 1`,
        [docHash]
      );
      if (blocked.rows.length) {
        return res.status(403).json({
          valid: false,
          blocked: true,
          error: 'CPF retido por 90 dias após reprovação na análise.',
          rejection_reason: blocked.rows[0].rejection_reason,
          blocked_until: blocked.rows[0].blocked_until
        });
      }

      const exists = await pool.query(
        'SELECT 1 FROM users WHERE document_hash = $1 AND deleted_at IS NULL LIMIT 1',
        [docHash]
      );
      if (exists.rows.length) {
        return res.status(409).json({ valid: false, exists: true, error: 'Já existe um cadastro com este CPF/CNPJ.' });
      }
      return res.json({ valid: true, exists: false });
    }

    return res.status(400).json({ valid: false, error: 'Tipo de validação inválido.' });
  } catch (err) {
    console.error('[validate]', err);
    return res.status(500).json({ valid: false, error: 'Erro ao validar dados.' });
  }
});

// ============================================================================
// Auth: Register & Login (Unified for iOS SwiftUI + Web Portal)
// ============================================================================
app.post('/api/auth/register', authLimiter, async (req, res) => {
  try {
    const body = req.body || {};
    const rawRole = String(body.role || '').trim().toLowerCase();
    if (!['store', 'cyclist', 'driver'].includes(rawRole)) {
      return res.status(400).json({ error: 'Tipo de conta inválido. Escolha loja ou ciclista.' });
    }
    const dbRole = rawRole === 'store' ? 'store' : 'driver';
    const isDriver = dbRole === 'driver';

    const displayName = String(body.fullName || body.name || '').trim();
    if (displayName.length < 3) {
      return res.status(400).json({ error: 'Informe seu nome completo.' });
    }

    const storeName = body.storeName ? String(body.storeName).trim() : null;
    if (dbRole === 'store' && (!storeName || storeName.length < 2)) {
      return res.status(400).json({ error: 'Informe o nome da loja.' });
    }

    const rawContact = String(body.contact || body.email || body.phone || '').trim();
    const cleanEmailInput = String(body.email || body.contact || '').trim().toLowerCase();
    const phoneDigits = String(body.phone || rawContact).replace(/\D/g, '');
    const emailValid = isValidEmail(cleanEmailInput);
    const phoneValid = !cleanEmailInput.includes('@') && isValidPhoneDigits(phoneDigits);

    if (!emailValid && !phoneValid) {
      return res.status(400).json({ error: 'Informe um e-mail válido ou telefone com DDD.' });
    }
    const canonicalEmail = emailValid ? cleanEmailInput : `${phoneDigits}@phone.giro.local`;

    const docDigits = String(body.document || body.cpf || '').replace(/\D/g, '');
    const docValid = isDriver
      ? isValidCPF(docDigits)
      : (docDigits.length === 11 && isValidCPF(docDigits)) ||
        (docDigits.length === 14 && isValidCNPJ(docDigits));

    if (!docValid) {
      return res.status(400).json({
        error: isDriver ? 'CPF inválido.' : 'CPF ou CNPJ inválido.'
      });
    }

    const password = String(body.password || '');
    if (password.length < 8) {
      return res.status(400).json({ error: 'A senha precisa ter pelo menos 8 caracteres.' });
    }

    if (body.lgpdConsent === false) {
      return res.status(400).json({ error: 'É necessário aceitar a Política de Privacidade (LGPD).' });
    }

    // Check bike/facial fields if driver provided camera payload
    const hasVerificationPayload = Boolean(
      body.facialPhotoBase64 || body.transportPhotoBase64 || body.bikeType || body.bikeColor
    );
    if (isDriver && hasVerificationPayload && (!body.facialPhotoBase64 || !body.transportPhotoBase64 || !body.bikeType || !body.bikeColor)) {
      return res.status(400).json({
        error: 'Ciclistas precisam informar tipo e cor da bicicleta, foto da bike e reconhecimento facial.'
      });
    }

    const docHash = hashDocument(docDigits);

    // 1. Enforce 90-day CPF retention block if previously rejected
    const blocked = await pool.query(
      `SELECT rejection_reason, blocked_until
       FROM users
       WHERE document_hash = $1
         AND verification_status = 'reprovado'
         AND blocked_until > NOW()
         AND deleted_at IS NULL
       ORDER BY blocked_until DESC
       LIMIT 1`,
      [docHash]
    );
    if (blocked.rows.length) {
      return res.status(403).json({
        error: 'CPF retido por 90 dias após reprovação.',
        rejection_reason: blocked.rows[0].rejection_reason,
        blocked_until: blocked.rows[0].blocked_until
      });
    }

    // 2. Duplicate account check (email, contact, phone, document_hash)
    const existing = await pool.query(
      `SELECT id, email, phone, document_hash
       FROM users
       WHERE deleted_at IS NULL
         AND (LOWER(email) = $1 OR document_hash = $2 OR ($3 <> '' AND phone = $3))
       LIMIT 1`,
      [canonicalEmail, docHash, phoneDigits]
    );
    if (existing.rows.length) {
      const row = existing.rows[0];
      if (row.document_hash === docHash) {
        return res.status(409).json({ error: 'Já existe um cadastro com este CPF/CNPJ.' });
      }
      return res.status(409).json({ error: 'Já existe um cadastro com este e-mail/contato.' });
    }

    const passwordHash = await bcrypt.hash(password, 12);
    const docEncrypted = encryptPII(docDigits);
    const cpfMasked = maskDocumentDigits(docDigits);
    const ip = getClientIp(req);

    const bikeType = body.bikeType ? String(body.bikeType).trim() : null;
    const bikeColor = body.bikeColor ? String(body.bikeColor).trim() : null;
    const bikeModel = isDriver
      ? ([bikeType, bikeColor].filter(Boolean).join(' · ') || String(body.bikeModel || 'Bicicleta urbana').trim())
      : null;
    const initialStatus = isDriver ? 'em_analise' : 'aprovado';

    const { rows } = await pool.query(
      `INSERT INTO users (
         role, full_name, store_name, store_address, cpf_masked, document_hash, document_encrypted,
         contact, email, phone, password_hash, transport_type, bike_type, bike_color, bike_model,
         facial_photo_base64, transport_photo_base64, verification_status, lgpd_consent_ip
       )
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19)
       RETURNING *`,
      [
        dbRole,
        displayName,
        dbRole === 'store' ? storeName : null,
        dbRole === 'store' ? String(body.storeAddress || '').trim() || null : null,
        cpfMasked,
        docHash,
        docEncrypted,
        rawContact || canonicalEmail,
        canonicalEmail,
        phoneValid ? phoneDigits : '',
        passwordHash,
        String(body.transportType || 'Bicicleta'),
        bikeType,
        bikeColor,
        bikeModel,
        body.facialPhotoBase64 || null,
        body.transportPhotoBase64 || null,
        initialStatus,
        ip
      ]
    );

    const user = rows[0];
    await logLgpd(user.id, 'REGISTER_CONSENT', ip, { role: dbRole });

    if (isDriver) {
      const lat = -6.0462;
      const lng = -38.4586;
      await pool
        .query(
          `INSERT INTO driver_locations (driver_id, transport_type, lat, lng, geom, is_online, is_available, plate_code)
           VALUES ($1, $2, $3, $4, ST_SetSRID(ST_MakePoint($4, $3), 4326)::geography, FALSE, $5, $6)
           ON CONFLICT (driver_id) DO NOTHING`,
          [user.id, 'Bicicleta', lat, lng, false, `BIKE-${100 + user.id}`]
        )
        .catch(() => {});

      io.emit('admin:registration_created', {
        id: user.id,
        full_name: user.full_name,
        verification_status: user.verification_status
      });
    }

    const token = signAccessToken({
      id: user.id,
      role: user.role,
      email: user.email,
      name: user.full_name
    });
    return res.status(201).json({ token, user: serializeUser(user) });
  } catch (err) {
    if (err.code === '23505') {
      return res.status(409).json({ error: 'Já existe um cadastro com este e-mail ou CPF/CNPJ.' });
    }
    console.error('[register]', err);
    return res.status(500).json({ error: 'Erro interno ao criar cadastro.' });
  }
});

app.post('/api/auth/login', authLimiter, async (req, res) => {
  try {
    const { email, contact, password } = req.body || {};
    const identifier = String(email || contact || '').trim().toLowerCase();
    const digits = identifier.replace(/\D/g, '');
    if (!identifier || !password) {
      return res.status(400).json({ error: 'Informe e-mail/contato e senha.' });
    }

    const found = await pool.query(
      `SELECT * FROM users
       WHERE deleted_at IS NULL
         AND (LOWER(email) = $1 OR LOWER(COALESCE(contact, '')) = $1 OR ($2 <> '' AND phone = $2))
       LIMIT 1`,
      [identifier, !identifier.includes('@') && digits.length >= 10 ? digits : '']
    );
    if (!found.rows.length) {
      return res.status(401).json({ error: 'E-mail/contato ou senha incorretos.' });
    }

    const user = found.rows[0];
    const ok = await bcrypt.compare(String(password), user.password_hash);
    if (!ok) {
      return res.status(401).json({ error: 'E-mail/contato ou senha incorretos.' });
    }

    await logLgpd(user.id, 'LOGIN_SUCCESS', getClientIp(req));
    const token = signAccessToken({
      id: user.id,
      role: user.role,
      email: user.email,
      name: user.full_name
    });

    return res.json({ token, user: serializeUser(user) });
  } catch (err) {
    console.error('[login]', err);
    return res.status(500).json({ error: 'Erro interno ao fazer login.' });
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
      ? await pool.query('SELECT * FROM users WHERE id = $1 AND deleted_at IS NULL LIMIT 1', [userId])
      : await pool.query(
          `SELECT * FROM users
           WHERE deleted_at IS NULL AND (LOWER(email) = $1 OR LOWER(COALESCE(contact, '')) = $1)
           ORDER BY created_at DESC LIMIT 1`,
          [contact]
        );
    if (!rows.length) return res.status(404).json({ error: 'Cadastro não encontrado.' });
    res.json({ user: serializeUser(rows[0]) });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ============================================================================
// Admin — Cyclist Analysis (Facial Recognition + Bike Photos + 90-Day Hold)
// ============================================================================
app.get('/api/admin/overview', async (_req, res) => {
  try {
    const [regsRes, storesRes, deliveriesRes] = await Promise.all([
      pool.query(
        `SELECT id, role, full_name, cpf_masked AS cpf, contact, email, bike_type, bike_color,
                facial_photo_base64, transport_photo_base64,
                verification_status, rejection_reason, blocked_until, decided_at, created_at
         FROM users
         WHERE deleted_at IS NULL AND role IN ('driver', 'cyclist')
         ORDER BY created_at DESC`
      ),
      pool.query(
        `SELECT id, role, full_name, store_name, store_address, cpf_masked AS cpf, contact, email, created_at
         FROM users
         WHERE deleted_at IS NULL AND role = 'store'
         ORDER BY created_at DESC`
      ),
      pool.query(
        `SELECT id, confirmation_code, store_name, client_name, dropoff_address, distance_km, fare_brl, status, created_at
         FROM deliveries
         ORDER BY created_at DESC
         LIMIT 50`
      )
    ]);

    res.json({
      registrations: regsRes.rows,
      stores: storesRes.rows,
      deliveries: deliveriesRes.rows
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.get('/api/admin/registrations', async (req, res) => {
  try {
    const statusFilter = req.query.status ? String(req.query.status) : null;
    const params = [];
    let where = "WHERE deleted_at IS NULL AND role IN ('driver', 'cyclist')";
    if (statusFilter) {
      params.push(statusFilter);
      where += ' AND verification_status = $1';
    }
    const { rows } = await pool.query(
      `SELECT id, role, full_name, cpf_masked AS cpf, contact, email, bike_type, bike_color,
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
       WHERE id = $1 AND role IN ('driver', 'cyclist') AND deleted_at IS NULL
       RETURNING *`,
      [id]
    );
    if (!rows.length) return res.status(404).json({ error: 'Ciclista não encontrado.' });
    await pool
      .query('UPDATE driver_locations SET is_available = TRUE WHERE driver_id = $1', [id])
      .catch(() => {});
    const user = serializeUser(rows[0]);
    await logLgpd(id, 'ADMIN_REGISTRATION_APPROVED', getClientIp(req));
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
       WHERE id = $1 AND role IN ('driver', 'cyclist') AND deleted_at IS NULL
       RETURNING *`,
      [id, reason]
    );
    if (!rows.length) return res.status(404).json({ error: 'Ciclista não encontrado.' });
    await pool
      .query('UPDATE driver_locations SET is_online = FALSE, is_available = FALSE WHERE driver_id = $1', [id])
      .catch(() => {});
    const user = serializeUser(rows[0]);
    await logLgpd(id, 'ADMIN_REGISTRATION_REJECTED', getClientIp(req), { reason });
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

// ============================================================================
// Profile & Password Update
// ============================================================================
app.patch('/api/profile', authMiddleware, async (req, res) => {
  try {
    const { name, fullName, storeName, storeAddress, bikeModel } = req.body || {};
    const nextName = String(fullName || name || '').trim();
    const updated = await pool.query(
      `UPDATE users
       SET full_name = COALESCE(NULLIF($2, ''), full_name),
           store_name = COALESCE(NULLIF($3, ''), store_name),
           store_address = COALESCE(NULLIF($4, ''), store_address),
           bike_model = COALESCE(NULLIF($5, ''), bike_model)
       WHERE id = $1 AND deleted_at IS NULL
       RETURNING *`,
      [
        req.user.sub,
        nextName,
        String(storeName || '').trim(),
        String(storeAddress || '').trim(),
        String(bikeModel || '').trim()
      ]
    );
    if (!updated.rows.length) return res.status(404).json({ error: 'Usuário não encontrado.' });
    await logLgpd(req.user.sub, 'PROFILE_UPDATED', getClientIp(req));
    res.json({ user: serializeUser(updated.rows[0]) });
  } catch {
    res.status(500).json({ error: 'Erro ao atualizar perfil.' });
  }
});

app.post('/api/auth/change-password', authMiddleware, async (req, res) => {
  try {
    const { currentPassword, newPassword } = req.body || {};
    if (!currentPassword || !newPassword || String(newPassword).length < 8) {
      return res.status(400).json({ error: 'A nova senha deve ter pelo menos 8 caracteres.' });
    }
    const found = await pool.query(
      'SELECT id, password_hash FROM users WHERE id = $1 AND deleted_at IS NULL',
      [req.user.sub]
    );
    if (!found.rows.length) return res.status(404).json({ error: 'Usuário não encontrado.' });

    const ok = await bcrypt.compare(String(currentPassword), found.rows[0].password_hash);
    if (!ok) return res.status(401).json({ error: 'A senha atual está incorreta.' });

    const newHash = await bcrypt.hash(String(newPassword), 12);
    await pool.query('UPDATE users SET password_hash = $2 WHERE id = $1', [req.user.sub, newHash]);
    await logLgpd(req.user.sub, 'PASSWORD_CHANGED', getClientIp(req));
    res.json({ ok: true });
  } catch {
    res.status(500).json({ error: 'Erro ao alterar senha.' });
  }
});

// ============================================================================
// LGPD Compliance Endpoints (Art. 18 — Transparência, Portabilidade, Exclusão)
// ============================================================================
app.get('/api/lgpd/policy', (_req, res) => {
  res.json({
    version: '1.0',
    updatedAt: '2026-12-02',
    controller: 'GIRO Entregas Locais',
    purpose: 'Conectar lojas parceiras a ciclistas entregadores com rastreamento de entrega em tempo real e validação de segurança.',
    security: [
      'Senhas armazenadas exclusivamente com hash bcrypt (custo 12).',
      'CPF e CNPJ criptografados em repouso com AES-256-GCM e verificados via hash salgado SHA-256.',
      'Comunicação autenticada via JWT, cabeçalhos Helmet e proteção contra força bruta (rate limiting).'
    ],
    rights: [
      'Confirmação e acesso aos dados (GET /api/lgpd/me/export)',
      'Correção de dados incompletos ou desatualizados',
      'Eliminação / anonimização definitiva da conta (DELETE /api/lgpd/me)'
    ]
  });
});

app.get('/api/lgpd/me/export', authMiddleware, async (req, res) => {
  try {
    const result = await pool.query(
      'SELECT id, role, full_name, store_name, store_address, bike_type, bike_color, bike_model, email, phone, document_encrypted, cpf_masked, lgpd_consent_at, created_at FROM users WHERE id = $1 AND deleted_at IS NULL',
      [req.user.sub]
    );
    if (!result.rows.length) return res.status(404).json({ error: 'Usuário não encontrado.' });

    const row = result.rows[0];
    const doc = row.document_encrypted ? decryptPII(row.document_encrypted) : '';
    await logLgpd(row.id, 'LGPD_DATA_EXPORT', getClientIp(req));

    res.json({
      exportedAt: new Date().toISOString(),
      account: {
        id: row.id,
        role: row.role,
        name: row.full_name,
        storeName: row.store_name,
        storeAddress: row.store_address,
        bikeModel: [row.bike_type, row.bike_color].filter(Boolean).join(' · ') || row.bike_model,
        email: row.email,
        phone: row.phone,
        documentMasked: doc ? maskDocumentDigits(doc) : row.cpf_masked || '',
        lgpdConsentAt: row.lgpd_consent_at,
        createdAt: row.created_at
      }
    });
  } catch {
    res.status(500).json({ error: 'Erro ao exportar dados.' });
  }
});

app.delete('/api/lgpd/me', authMiddleware, async (req, res) => {
  try {
    const anonEmail = `deleted_${req.user.sub}@anon.giro.local`;
    const anonHash = hashDocument(`deleted_${req.user.sub}_${Date.now()}`);
    await pool.query(
      `UPDATE users
       SET full_name = 'Usuário Anonimizado',
           store_name = NULL,
           store_address = NULL,
           contact = NULL,
           email = $2,
           phone = NULL,
           cpf_masked = '',
           document_hash = $3,
           document_encrypted = '',
           facial_photo_base64 = NULL,
           transport_photo_base64 = NULL,
           avatar_url = NULL,
           deleted_at = NOW()
       WHERE id = $1`,
      [req.user.sub, anonEmail, anonHash]
    );
    await logLgpd(req.user.sub, 'LGPD_ACCOUNT_ERASURE', getClientIp(req));
    res.json({ ok: true, message: 'Conta excluída e dados anonimizados conforme LGPD.' });
  } catch {
    res.status(500).json({ error: 'Erro ao excluir conta.' });
  }
});

// ============================================================================
// Ratings API (Server-Side Average)
// ============================================================================
app.post('/api/ratings', async (req, res) => {
  try {
    const { driverId, stars, note, deliveryId } = req.body || {};
    const numStars = Number(stars);
    if (!driverId || !Number.isInteger(numStars) || numStars < 1 || numStars > 5) {
      return res.status(400).json({ error: 'Nota inválida (use 1 a 5 estrelas).' });
    }
    await pool.query(
      'INSERT INTO driver_ratings (delivery_id, driver_id, stars, note) VALUES ($1, $2, $3, $4)',
      [deliveryId || null, String(driverId), numStars, String(note || '').slice(0, 200)]
    );
    const stats = await pool.query(
      'SELECT ROUND(AVG(stars)::numeric, 1) AS avg, COUNT(*)::int AS count FROM driver_ratings WHERE driver_id = $1',
      [String(driverId)]
    );
    res.status(201).json(stats.rows[0]);
  } catch {
    res.status(500).json({ error: 'Erro ao salvar avaliação.' });
  }
});

// ============================================================================
// Real-Time Socket.IO + HTTP Polling + Redis Geospatial Dispatch (Zero Delay)
// ============================================================================
const REDIS_ONLINE_GEO_KEY = 'giro:drivers:online';
const onlineDrivers = new Map();
const activeDeliveries = new Map();
const declinedByDriver = new Map(); // driverId -> Set(deliveryId)

function pruneStaleHttpDrivers() {
  const cutoff = Date.now() - 35000;
  let removed = false;
  for (const [id, d] of onlineDrivers.entries()) {
    if (d.transport === 'http' && (d.lastSeen || 0) < cutoff) {
      onlineDrivers.delete(id);
      redis.zrem(REDIS_ONLINE_GEO_KEY, id).catch(() => {});
      removed = true;
    }
  }
  if (removed) broadcastOnlineCount();
}

setInterval(pruneStaleHttpDrivers, 15000);

function broadcastOnlineCount() {
  const freeCount = Array.from(onlineDrivers.values()).filter((d) => !d.busy).length;
  io.emit('drivers:online_count', { count: freeCount });
}

function createAndBroadcastDelivery(payload = {}, storeSocketId = null) {
  const code = String(payload.code || Math.floor(1000 + Math.random() * 9000))
    .replace(/\D/g, '')
    .slice(0, 4);
  const deliveryId = `del-${Date.now()}-${Math.floor(Math.random() * 999)}`;
  const pickup = payload.pickup || [-38.4586, -6.0462];
  const dropoff = payload.dropoff || [-38.4556, -6.0432];

  const delivery = {
    deliveryId,
    code,
    storeName: String(payload.storeName || 'Loja Parceira'),
    clientName: String(payload.clientName || 'Cliente'),
    clientWhatsapp: String(payload.clientWhatsapp || '').replace(/\D/g, ''),
    pickupAddr: String(payload.pickupAddr || 'Rua da Loja, Centro'),
    dropoffAddr: String(payload.dropoffAddr || 'Endereço da cliente'),
    pickup,
    dropoff,
    km: Number(payload.km || 1.2),
    value: Number(payload.value || 6.5),
    payment: String(payload.payment || 'Pix'),
    status: 'searching',
    storeSocketId,
    driverSocketId: null,
    driverId: null,
    createdAt: Date.now()
  };

  activeDeliveries.set(deliveryId, delivery);

  pool
    .query(
      `INSERT INTO deliveries (confirmation_code, store_name, client_name, client_whatsapp, pickup_address, pickup_lat, pickup_lng, dropoff_address, dropoff_lat, dropoff_lng, distance_km, fare_brl, payment_method, status)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,'searching')`,
      [
        code,
        delivery.storeName,
        delivery.clientName,
        delivery.clientWhatsapp,
        delivery.pickupAddr,
        pickup[1],
        pickup[0],
        delivery.dropoffAddr,
        dropoff[1],
        dropoff[0],
        delivery.km,
        delivery.value,
        delivery.payment
      ]
    )
    .catch(() => {});

  return delivery;
}

app.post('/api/store/deliveries', (req, res) => {
  try {
    const body = req.body || {};
    const clientName = String(body.clientName || '').trim();
    const dropoffAddr = String(body.dropoffAddr || '').trim();
    if (!clientName || !dropoffAddr) {
      return res.status(400).json({ error: 'Nome da cliente e endereço são obrigatórios.' });
    }

    const lat = Number.isFinite(Number(body.lat)) ? Number(body.lat) : -6.0462;
    const lng = Number.isFinite(Number(body.lng)) ? Number(body.lng) : -38.4586;

    const delivery = createAndBroadcastDelivery({
      storeName: String(body.storeName || 'Loja GIRO').trim(),
      clientName,
      clientWhatsapp: body.clientWhatsapp || '',
      pickupAddr: String(body.pickupAddr || 'Endereço da loja').trim(),
      dropoffAddr,
      pickup: [lng, lat],
      dropoff: body.dropoff || [lng + 0.0055, lat + 0.0042],
      km: Number(body.km || 1.3),
      value: Number(body.value || 6.0),
      payment: body.payment || 'Pix'
    });

    pruneStaleHttpDrivers();
    let notified = 0;
    onlineDrivers.forEach((driver) => {
      if (!driver.busy) {
        notified++;
        if (driver.socketId) {
          io.to(driver.socketId).emit('delivery:offer', delivery);
        }
      }
    });

    return res.json({ ok: true, delivery, notifiedDrivers: notified });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

app.get('/api/store/deliveries/:deliveryId', (req, res) => {
  const delivery = activeDeliveries.get(String(req.params.deliveryId || '').trim());
  if (!delivery) return res.status(404).json({ error: 'Entrega não encontrada.' });
  const liveDriver = delivery.driverId ? onlineDrivers.get(delivery.driverId) : null;
  const driverPayload = liveDriver
    ? {
        id: liveDriver.driverId,
        name: liveDriver.name,
        bikeModel: liveDriver.bikeModel,
        rating: liveDriver.rating || '4,9',
        lat: liveDriver.lat,
        lng: liveDriver.lng
      }
    : delivery.driver || null;

  return res.json({
    ok: true,
    delivery: {
      ...delivery,
      driver: driverPayload
    }
  });
});

app.post('/api/store/deliveries/:deliveryId/cancel', (req, res) => {
  const id = String(req.params.deliveryId || '').trim();
  const delivery = activeDeliveries.get(id);
  if (!delivery) return res.json({ ok: true });
  if (delivery.driverId) {
    const driver = onlineDrivers.get(delivery.driverId);
    if (driver) driver.busy = false;
    broadcastOnlineCount();
  }
  delivery.status = 'cancelled';
  io.emit('delivery:offer_taken', { deliveryId: id });
  setTimeout(() => activeDeliveries.delete(id), 15000);
  return res.json({ ok: true });
});

app.post('/api/driver/online', async (req, res) => {
  const { driverId, name, bikeModel, bikePhoto, lat, lng, rating } = req.body || {};
  const id = String(driverId || '').trim();
  if (!id) return res.status(400).json({ error: 'driverId obrigatório.' });

  const nLat = Number.isFinite(Number(lat)) ? Number(lat) : -6.0462;
  const nLng = Number.isFinite(Number(lng)) ? Number(lng) : -38.4586;

  onlineDrivers.set(id, {
    socketId: onlineDrivers.get(id)?.socketId || null,
    transport: 'http',
    driverId: id,
    name: String(name || 'Ciclista GIRO'),
    bikeModel: String(bikeModel || 'Bicicleta urbana'),
    bikePhoto: typeof bikePhoto === 'string' ? bikePhoto.slice(0, 650000) : '',
    photo: '',
    rating: rating || '4,9',
    lat: nLat,
    lng: nLng,
    busy: onlineDrivers.get(id)?.busy || false,
    lastSeen: Date.now()
  });

  try {
    await redis.geoadd(REDIS_ONLINE_GEO_KEY, nLng, nLat, id);
  } catch {}
  broadcastOnlineCount();
  res.json({ ok: true, driverId: id, onlineDrivers: onlineDrivers.size });
});

app.post('/api/driver/offline', async (req, res) => {
  const id = String(req.body?.driverId || '').trim();
  if (id) {
    onlineDrivers.delete(id);
    try {
      await redis.zrem(REDIS_ONLINE_GEO_KEY, id);
    } catch {}
    broadcastOnlineCount();
  }
  res.json({ ok: true });
});

app.get('/api/driver/poll-offer', async (req, res) => {
  const id = String(req.query.driverId || '').trim();
  if (!id) return res.status(400).json({ error: 'driverId obrigatório.' });

  const existing = onlineDrivers.get(id);
  if (existing) {
    existing.lastSeen = Date.now();
    const lat = Number(req.query.lat);
    const lng = Number(req.query.lng);
    if (Number.isFinite(lat) && Number.isFinite(lng)) {
      existing.lat = lat;
      existing.lng = lng;
      redis.geoadd(REDIS_ONLINE_GEO_KEY, lng, lat, id).catch(() => {});
    }
  }

  const declined = declinedByDriver.get(id);
  for (const del of activeDeliveries.values()) {
    if (del.status === 'searching' && (!declined || !declined.has(del.deliveryId))) {
      return res.json({ offer: del });
    }
  }
  res.json({ offer: null });
});

app.post('/api/driver/accept-delivery', async (req, res) => {
  const id = String(req.body?.driverId || '').trim();
  const deliveryId = String(req.body?.deliveryId || '').trim();
  const delivery = activeDeliveries.get(deliveryId);
  const driver = onlineDrivers.get(id);

  if (!delivery || !driver || delivery.status !== 'searching') {
    return res.status(409).json({ error: 'Corrida não está mais disponível.' });
  }

  const lock = await redis.set(`giro:lock:${deliveryId}`, id, 'EX', 60, 'NX').catch(() => 'OK');
  if (!lock) {
    return res.status(409).json({ error: 'Corrida aceita por outro ciclista.' });
  }

  const driverInfo = {
    id: driver.driverId,
    name: driver.name,
    bikeModel: driver.bikeModel,
    bikePhoto: driver.bikePhoto || '',
    photo: driver.photo,
    rating: driver.rating || '4,9',
    lat: driver.lat,
    lng: driver.lng
  };

  delivery.status = 'accepted';
  delivery.driverId = id;
  delivery.driver = driverInfo;
  driver.busy = true;
  broadcastOnlineCount();

  if (delivery.storeSocketId) {
    io.to(delivery.storeSocketId).emit('delivery:accepted', {
      deliveryId,
      code: delivery.code,
      driver: driverInfo
    });
  }
  io.emit('delivery:offer_taken', { deliveryId });
  res.json({ ok: true, delivery });
});

app.post('/api/driver/decline-delivery', (req, res) => {
  const id = String(req.body?.driverId || '').trim();
  const deliveryId = String(req.body?.deliveryId || '').trim();
  if (id && deliveryId) {
    if (!declinedByDriver.has(id)) declinedByDriver.set(id, new Set());
    declinedByDriver.get(id).add(deliveryId);
  }
  res.json({ ok: true });
});

app.post('/api/driver/delivery-status', (req, res) => {
  const { deliveryId, status, code } = req.body || {};
  const delivery = activeDeliveries.get(deliveryId);
  if (!delivery) return res.status(404).json({ error: 'Corrida não encontrada.' });

  if (status === 'arrived') {
    delivery.status = 'arrived';
    if (delivery.storeSocketId) io.to(delivery.storeSocketId).emit('delivery:arrived_store', { deliveryId });
    return res.json({ ok: true, delivery });
  }
  if (status === 'started') {
    delivery.status = 'out_for_delivery';
    if (delivery.storeSocketId) io.to(delivery.storeSocketId).emit('delivery:started', { deliveryId });
    return res.json({ ok: true, delivery });
  }
  if (status === 'completed') {
    if (String(code || '').replace(/\D/g, '') !== String(delivery.code)) {
      return res.status(400).json({ error: 'Código de confirmação incorreto.' });
    }
    delivery.status = 'delivered';
    const driver = onlineDrivers.get(delivery.driverId);
    if (driver) driver.busy = false;
    broadcastOnlineCount();
    if (delivery.storeSocketId) io.to(delivery.storeSocketId).emit('delivery:completed', { deliveryId });
    setTimeout(() => activeDeliveries.delete(deliveryId), 120000);
    return res.json({ ok: true, completed: true });
  }
  return res.status(400).json({ error: 'Status inválido.' });
});

io.on('connection', (socket) => {
  socket.on('driver:online', async (payload = {}) => {
    const driverId = String(payload.driverId || `driver-${socket.id.slice(0, 6)}`);
    const lat = Number(payload.lat ?? -6.0462);
    const lng = Number(payload.lng ?? -38.4586);

    socket.data.role = 'cyclist';
    socket.data.driverId = driverId;
    socket.join(`driver:${driverId}`);

    onlineDrivers.set(driverId, {
      socketId: socket.id,
      driverId,
      name: String(payload.name || 'Mateus Silva'),
      bikeModel: String(payload.bikeModel || 'Bicicleta urbana'),
      bikePhoto: typeof payload.bikePhoto === 'string' ? payload.bikePhoto.slice(0, 650000) : '',
      photo: payload.photo || '',
      rating: payload.rating || '4,9',
      lat,
      lng,
      busy: false
    });

    try {
      await redis.geoadd(REDIS_ONLINE_GEO_KEY, lng, lat, driverId);
    } catch {
      // Continue with in-memory fallback
    }

    broadcastOnlineCount();
    socket.emit('driver:online_ack', { driverId, online: true });

    for (const del of activeDeliveries.values()) {
      if (del.status === 'searching') {
        socket.emit('delivery:offer', del);
      }
    }
  });

  socket.on('driver:offline', async () => {
    const driverId = socket.data.driverId;
    if (!driverId) return;
    onlineDrivers.delete(driverId);
    try {
      await redis.zrem(REDIS_ONLINE_GEO_KEY, driverId);
    } catch {}
    broadcastOnlineCount();
  });

  socket.on('driver:location', async (payload = {}) => {
    const driverId = socket.data.driverId;
    if (!driverId) return;
    const lat = Number(payload.lat);
    const lng = Number(payload.lng);
    if (!Number.isFinite(lat) || !Number.isFinite(lng)) return;

    const d = onlineDrivers.get(driverId);
    if (d) {
      d.lat = lat;
      d.lng = lng;
    }
    try {
      await redis.geoadd(REDIS_ONLINE_GEO_KEY, lng, lat, driverId);
    } catch {}

    if (payload.deliveryId && activeDeliveries.has(payload.deliveryId)) {
      const del = activeDeliveries.get(payload.deliveryId);
      io.to(del.storeSocketId).emit('delivery:rider_location', {
        deliveryId: payload.deliveryId,
        lat,
        lng,
        heading: Number(payload.heading || 0)
      });
    }
  });

  socket.on('store:request_delivery', async (payload = {}) => {
    const code = String(payload.code || Math.floor(1000 + Math.random() * 9000)).replace(/\D/g, '').slice(0, 4);
    const deliveryId = `del-${Date.now()}-${Math.floor(Math.random() * 999)}`;
    const pickup = payload.pickup || [-38.4586, -6.0462];
    const dropoff = payload.dropoff || [-38.4556, -6.0432];

    const delivery = {
      deliveryId,
      code,
      storeName: String(payload.storeName || 'Loja Parceira'),
      clientName: String(payload.clientName || 'Cliente'),
      clientWhatsapp: String(payload.clientWhatsapp || '').replace(/\D/g, ''),
      pickupAddr: String(payload.pickupAddr || 'Loja'),
      dropoffAddr: String(payload.dropoffAddr || 'Endereço da cliente'),
      pickup,
      dropoff,
      km: Number(payload.km || 1.2),
      value: Number(payload.value || 5.5),
      payment: String(payload.payment || 'Pix'),
      status: 'searching',
      storeSocketId: socket.id,
      driverSocketId: null,
      driverId: null
    };

    activeDeliveries.set(deliveryId, delivery);

    pool
      .query(
        `INSERT INTO deliveries (confirmation_code, store_name, client_name, client_whatsapp, pickup_address, pickup_lat, pickup_lng, dropoff_address, dropoff_lat, dropoff_lng, distance_km, fare_brl, payment_method, status)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,'searching')`,
        [
          code,
          delivery.storeName,
          delivery.clientName,
          delivery.clientWhatsapp,
          delivery.pickupAddr,
          pickup[1],
          pickup[0],
          delivery.dropoffAddr,
          dropoff[1],
          dropoff[0],
          delivery.km,
          delivery.value,
          delivery.payment
        ]
      )
      .catch(() => {});

    let targetDrivers = [];
    try {
      const nearbyIds = await redis.geosearch(
        REDIS_ONLINE_GEO_KEY,
        'FROMLONLAT',
        pickup[0],
        pickup[1],
        'BYRADIUS',
        5,
        'km',
        'ASC'
      );
      targetDrivers = nearbyIds
        .map((id) => onlineDrivers.get(id))
        .filter((d) => d && !d.busy);
    } catch {
      targetDrivers = [];
    }

    if (!targetDrivers.length) {
      targetDrivers = Array.from(onlineDrivers.values()).filter((d) => !d.busy);
    }

    socket.emit('store:search_started', {
      deliveryId,
      code,
      notifiedDrivers: targetDrivers.length
    });

    targetDrivers.forEach((driver) => {
      io.to(driver.socketId).emit('delivery:offer', delivery);
    });
  });

  socket.on('store:cancel_search', ({ deliveryId } = {}) => {
    const del = activeDeliveries.get(deliveryId);
    if (!del || del.status !== 'searching') return;
    activeDeliveries.delete(deliveryId);
    io.emit('delivery:offer_expired', { deliveryId });
  });

  socket.on('driver:accept_delivery', async ({ deliveryId } = {}) => {
    const driverId = socket.data.driverId;
    const delivery = activeDeliveries.get(deliveryId);
    const driver = onlineDrivers.get(driverId);
    if (!delivery || !driver || delivery.status !== 'searching') {
      socket.emit('delivery:offer_expired', { deliveryId });
      return;
    }

    const lock = await redis.set(`giro:lock:${deliveryId}`, driverId, 'EX', 60, 'NX').catch(() => 'OK');
    if (!lock) {
      socket.emit('delivery:offer_expired', { deliveryId });
      return;
    }

    delivery.status = 'accepted';
    delivery.driverId = driverId;
    delivery.driverSocketId = socket.id;
    driver.busy = true;
    broadcastOnlineCount();

    io.to(delivery.storeSocketId).emit('delivery:accepted', {
      deliveryId,
      code: delivery.code,
      driver: {
        id: driver.driverId,
        name: driver.name,
        bikeModel: driver.bikeModel,
        bikePhoto: driver.bikePhoto || '',
        photo: driver.photo,
        rating: driver.rating,
        lat: driver.lat,
        lng: driver.lng
      }
    });

    socket.broadcast.emit('delivery:offer_taken', { deliveryId });
  });

  socket.on('driver:arrived_store', ({ deliveryId } = {}) => {
    const delivery = activeDeliveries.get(deliveryId);
    if (!delivery) return;
    delivery.status = 'arrived';
    io.to(delivery.storeSocketId).emit('delivery:arrived_store', { deliveryId });
  });

  socket.on('driver:start_delivery', ({ deliveryId } = {}) => {
    const delivery = activeDeliveries.get(deliveryId);
    if (!delivery) return;
    delivery.status = 'out_for_delivery';
    io.to(delivery.storeSocketId).emit('delivery:started', { deliveryId });
  });

  socket.on('driver:complete_delivery', ({ deliveryId, code } = {}) => {
    const delivery = activeDeliveries.get(deliveryId);
    if (!delivery) return;
    if (String(code || '').replace(/\D/g, '') !== String(delivery.code)) {
      socket.emit('delivery:code_error', { deliveryId, error: 'Código incorreto.' });
      return;
    }
    delivery.status = 'delivered';
    const driver = onlineDrivers.get(delivery.driverId);
    if (driver) driver.busy = false;
    broadcastOnlineCount();

    io.to(delivery.storeSocketId).emit('delivery:completed', { deliveryId });
    socket.emit('delivery:completed_ack', { deliveryId });
    activeDeliveries.delete(deliveryId);
  });

  socket.on('disconnect', async () => {
    const driverId = socket.data.driverId;
    if (driverId && onlineDrivers.get(driverId)?.socketId === socket.id) {
      onlineDrivers.delete(driverId);
      try {
        await redis.zrem(REDIS_ONLINE_GEO_KEY, driverId);
      } catch {}
      broadcastOnlineCount();
    }
  });
});

app.post('/api/admin/reset-users', async (_req, res) => {
  try {
    await pool.query('DELETE FROM deliveries');
    await pool.query('DELETE FROM driver_ratings');
    await pool.query('DELETE FROM driver_locations');
    const deleted = await pool.query("DELETE FROM users WHERE role <> 'admin' RETURNING id");
    res.json({ ok: true, deletedUsers: deleted.rowCount });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ============================================================================
// Seed Initial Accounts from Server Environment (Admin by default; demo users optional)
// ============================================================================
async function seedInitialAccounts() {
  const seeds = [
    {
      role: 'admin',
      name: 'Administrador GIRO',
      email: process.env.ADMIN_SEED_EMAIL,
      password: process.env.ADMIN_SEED_PASS,
      doc: '11144477735'
    }
  ];

  if (process.env.SEED_DEMO_USERS === 'true') {
    seeds.push(
      {
        role: 'store',
        name: 'Responsável da Loja',
        storeName: 'Minha Loja',
        storeAddress: 'Av. Paulista, 1374 — São Paulo',
        email: process.env.STORE_SEED_EMAIL,
        password: process.env.STORE_SEED_PASS,
        doc: '52998224725'
      },
      {
        role: 'driver',
        name: 'Mateus Silva',
        bikeType: 'Bicicleta Urbana',
        bikeColor: 'Preta',
        bikeModel: 'Bicicleta Urbana · Preta',
        email: process.env.DRIVER_SEED_EMAIL,
        password: process.env.DRIVER_SEED_PASS,
        doc: '39053344705'
      }
    );
  }

  for (const s of seeds) {
    if (!s.email || !s.password) continue;
    const cleanEmail = String(s.email).trim().toLowerCase();
    const exists = await pool.query('SELECT 1 FROM users WHERE email = $1 LIMIT 1', [cleanEmail]);
    if (exists.rows.length) continue;

    const passHash = await bcrypt.hash(String(s.password), 10);
    await pool.query(
      `INSERT INTO users (
         role, full_name, store_name, store_address, cpf_masked, document_hash, document_encrypted,
         contact, email, bike_type, bike_color, bike_model, password_hash, verification_status
       )
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,'aprovado')
       ON CONFLICT DO NOTHING`,
      [
        s.role,
        s.name,
        s.storeName || null,
        s.storeAddress || null,
        maskDocumentDigits(s.doc),
        hashDocument(s.doc),
        encryptPII(s.doc),
        cleanEmail,
        cleanEmail,
        s.bikeType || null,
        s.bikeColor || null,
        s.bikeModel || null,
        passHash
      ]
    );
  }
}

server.listen(PORT, '0.0.0.0', async () => {
  try {
    await seedInitialAccounts();
  } catch (err) {
    console.warn('[seed] skipped:', err.message);
  }
  console.log(`[GIRO API] Running securely on port ${PORT} (PostgreSQL + Redis + Socket.IO)`);
});

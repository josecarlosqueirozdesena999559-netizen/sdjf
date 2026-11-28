import 'dotenv/config';
import crypto from 'node:crypto';
import http from 'node:http';
import express, { type NextFunction, type Request, type Response, type RequestHandler } from 'express';
import cors from 'cors';
import helmet from 'helmet';
import bcrypt from 'bcryptjs';
import jwt, { type JwtPayload } from 'jsonwebtoken';
import { Pool } from 'pg';
import { WebSocket, WebSocketServer } from 'ws';
import { z } from 'zod';
import { rateLimit } from 'express-rate-limit';

const PORT = Number(process.env.PORT ?? 8080);
const MAPBOX_TOKEN = process.env.MAPBOX_ACCESS_TOKEN ?? '';
const JWT_SECRET = process.env.JWT_SECRET ?? '';
const ENCRYPTION_KEY = Buffer.from(process.env.DATA_ENCRYPTION_KEY_HEX ?? '', 'hex');
const DATABASE_URL = process.env.DATABASE_URL ?? '';

if (!MAPBOX_TOKEN || !JWT_SECRET || JWT_SECRET.length < 32 || ENCRYPTION_KEY.length !== 32 || !DATABASE_URL) {
  throw new Error('Configure MAPBOX_ACCESS_TOKEN, JWT_SECRET, DATA_ENCRYPTION_KEY_HEX (32 bytes hex) and DATABASE_URL.');
}

const pool = new Pool({ connectionString: DATABASE_URL, max: 12, idleTimeoutMillis: 30_000 });
const app = express();
app.disable('x-powered-by');
app.set('trust proxy', 1);
app.use(helmet());
app.use(cors({ origin: process.env.ALLOWED_ORIGINS === '*' ? true : (process.env.ALLOWED_ORIGINS ?? '').split(',').map((s) => s.trim()) }));
app.use(express.json({ limit: '32kb' }));
app.use(rateLimit({ windowMs: 60_000, limit: 120, standardHeaders: 'draft-8', legacyHeaders: false }));

declare global {
  namespace Express { interface Request { auth?: { id: string; username: string } } }
}

type Coordinate = [number, number]; // [longitude, latitude]
type Region = { city: string; state: string };
type JourneyStop = Region & { progress: number };

function asyncRoute(handler: (req: Request, res: Response) => Promise<unknown>): RequestHandler {
  return (req, res, next) => { void handler(req, res).catch(next); };
}

function seal(value: unknown): Buffer {
  const iv = crypto.randomBytes(12);
  const cipher = crypto.createCipheriv('aes-256-gcm', ENCRYPTION_KEY, iv);
  const encrypted = Buffer.concat([cipher.update(JSON.stringify(value), 'utf8'), cipher.final()]);
  return Buffer.concat([iv, cipher.getAuthTag(), encrypted]);
}

function unseal<T>(payload: Buffer): T {
  const iv = payload.subarray(0, 12);
  const tag = payload.subarray(12, 28);
  const ciphertext = payload.subarray(28);
  const decipher = crypto.createDecipheriv('aes-256-gcm', ENCRYPTION_KEY, iv);
  decipher.setAuthTag(tag);
  return JSON.parse(Buffer.concat([decipher.update(ciphertext), decipher.final()]).toString('utf8')) as T;
}

function requireAuth(req: Request, res: Response, next: NextFunction): void {
  const token = req.header('authorization')?.replace(/^Bearer\s+/i, '');
  if (!token) { res.status(401).json({ error: 'authentication_required' }); return; }
  try {
    const payload = jwt.verify(token, JWT_SECRET) as JwtPayload;
    if (typeof payload.sub !== 'string' || typeof payload.username !== 'string') throw new Error('invalid');
    req.auth = { id: payload.sub, username: payload.username };
    next();
  } catch {
    res.status(401).json({ error: 'invalid_or_expired_token' });
  }
}

function accessToken(user: { id: string; username: string }): string {
  return jwt.sign({ username: user.username }, JWT_SECRET, { subject: user.id, expiresIn: '7d', issuer: 'cartinha-api', audience: 'cartinha-ios' });
}

async function reverseGeocode([longitude, latitude]: Coordinate): Promise<Region> {
  const url = new URL('https://api.mapbox.com/search/geocode/v6/reverse');
  url.searchParams.set('longitude', String(longitude));
  url.searchParams.set('latitude', String(latitude));
  url.searchParams.set('types', 'place,locality,region');
  url.searchParams.set('language', 'pt-BR');
  url.searchParams.set('access_token', MAPBOX_TOKEN);
  const response = await fetch(url);
  if (!response.ok) throw new Error(`Mapbox reverse geocoding failed (${response.status}).`);
  const data = await response.json() as { features?: Array<{ properties?: { name?: string; context?: Record<string, { name?: string; region_code?: string }> } }> };
  const props = data.features?.[0]?.properties;
  const context = props?.context ?? {};
  const region = context.region;
  const place = context.place ?? context.locality;
  const state = region?.region_code?.split('-').at(-1) ?? region?.name ?? 'BR';
  const city = place?.name ?? props?.name ?? 'Região aproximada';
  return { city: city.slice(0, 120), state: state.slice(0, 12) };
}

function haversine(a: Coordinate, b: Coordinate): number {
  const radians = (degrees: number) => degrees * Math.PI / 180;
  const dLat = radians(b[1] - a[1]);
  const dLon = radians(b[0] - a[0]);
  const lat1 = radians(a[1]);
  const lat2 = radians(b[1]);
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(lat1) * Math.cos(lat2) * Math.sin(dLon / 2) ** 2;
  return 6_371_000 * 2 * Math.atan2(Math.sqrt(h), Math.sqrt(1 - h));
}

function interpolate(a: Coordinate, b: Coordinate, fraction: number): Coordinate {
  return [a[0] + (b[0] - a[0]) * fraction, a[1] + (b[1] - a[1]) * fraction];
}

function publicSegment(route: Coordinate[]): Coordinate[] {
  if (route.length < 2) throw new Error('Mapbox returned a route with no usable geometry.');
  const lengths = route.slice(1).map((point, index) => haversine(route[index]!, point));
  const total = lengths.reduce((sum, distance) => sum + distance, 0);
  if (total < 500) throw new Error('Route too short for a privacy-safe public path.');
  const from = Math.min(350, total * 0.24);
  const to = Math.max(from, total - Math.min(500, total * 0.24));
  const output: Coordinate[] = [];
  let accumulated = 0;
  for (let i = 0; i < lengths.length; i++) {
    const start = accumulated;
    const end = accumulated + lengths[i]!;
    const length = lengths[i]!;
    if (end >= from && start <= to && length > 0) {
      const localStart = Math.max(0, (from - start) / length);
      const localEnd = Math.min(1, (to - start) / length);
      const first = interpolate(route[i]!, route[i + 1]!, localStart);
      const last = interpolate(route[i]!, route[i + 1]!, localEnd);
      if (!output.length || haversine(output[output.length - 1]!, first) > 1) output.push(first);
      if (localEnd > localStart && haversine(output[output.length - 1]!, last) > 1) output.push(last);
    }
    accumulated = end;
  }
  if (output.length < 2) throw new Error('Could not create a privacy-safe public route.');
  // Round public map coordinates to roughly street-level precision; private route ends never leave this service.
  return output.filter((_, index) => index % Math.max(1, Math.ceil(output.length / 1400)) === 0 || index === output.length - 1)
    .map(([lon, lat]) => [Number(lon.toFixed(5)), Number(lat.toFixed(5))]);
}

function animationDuration(distanceMeters: number, origin: Region, destination: Region): number {
  const crossState = origin.state.toLowerCase() !== destination.state.toLowerCase();
  const sameCity = origin.city.normalize('NFD').replace(/\p{Diacritic}/gu, '').toLowerCase() === destination.city.normalize('NFD').replace(/\p{Diacritic}/gu, '').toLowerCase();
  if (crossState) return Math.min(180, 120 + Math.round(Math.min(distanceMeters / 400_000, 1) * 60)); // at most 3 minutes
  if (sameCity) return 60 + crypto.randomInt(0, 31); // 1:00 to 1:30
  return Math.min(150, 90 + Math.round(Math.min(distanceMeters / 40_000, 1) * 60));
}

async function mapboxRoute(origin: Coordinate, destination: Coordinate, profile: 'walking' | 'driving') {
  const coords = `${origin[0]},${origin[1]};${destination[0]},${destination[1]}`;
  const url = new URL(`https://api.mapbox.com/directions/v5/mapbox/${profile}/${coords}`);
  url.searchParams.set('geometries', 'geojson');
  url.searchParams.set('overview', 'full');
  url.searchParams.set('steps', 'false');
  url.searchParams.set('access_token', MAPBOX_TOKEN);
  const response = await fetch(url);
  const data = await response.json() as { routes?: Array<{ distance: number; geometry: { coordinates: Coordinate[] } }>; message?: string };
  if (!response.ok || !data.routes?.[0]) throw new Error(data.message ?? `Mapbox Directions failed (${response.status}).`);
  return data.routes[0];
}

async function makeJourneyStops(route: Coordinate[], origin: Region, destination: Region): Promise<JourneyStop[]> {
  const lengths = route.slice(1).map((point, index) => haversine(route[index]!, point));
  const total = lengths.reduce((sum, value) => sum + value, 0);
  if (total < 100_000) return [];
  const sampleCount = Math.min(4, Math.max(1, Math.floor(total / 250_000)));
  const stops: JourneyStop[] = [];
  for (let i = 1; i <= sampleCount; i++) {
    const target = total * (i / (sampleCount + 1));
    let progressMeters = 0;
    let coordinate = route[Math.floor(route.length / 2)]!;
    for (let j = 0; j < lengths.length; j++) {
      if (progressMeters + lengths[j]! >= target) {
        coordinate = interpolate(route[j]!, route[j + 1]!, (target - progressMeters) / Math.max(lengths[j]!, 1));
        break;
      }
      progressMeters += lengths[j]!;
    }
    try {
      const region = await reverseGeocode(coordinate);
      const previous = stops.at(-1);
      if (region.city !== previous?.city || region.state !== previous?.state) {
        stops.push({ ...region, progress: Number((target / total).toFixed(3)) });
      }
    } catch {
      // Keep routing available if a nonessential intermediate place lookup fails.
    }
  }
  const normalized = (region: Region) => `${region.city}|${region.state}`.toLowerCase();
  return stops.filter((stop) => normalized(stop) !== normalized(origin) && normalized(stop) !== normalized(destination));
}

const usernameSchema = z.string().min(3).max(30).regex(/^[a-zA-Z0-9_]+$/);
const registerSchema = z.object({ username: usernameSchema, password: z.string().min(8).max(128) }).strict();
const locationSchema = z.object({ latitude: z.number().min(-90).max(90), longitude: z.number().min(-180).max(180), consent: z.literal(true) }).strict();
const messageSchema = z.object({ recipientUsername: usernameSchema, text: z.string().trim().min(1).max(500) }).strict();
const reportSchema = z.object({ reason: z.enum(['abuse', 'harassment', 'spam', 'other']) }).strict();

const authLimiter = rateLimit({ windowMs: 15 * 60_000, limit: 12, standardHeaders: 'draft-8', legacyHeaders: false, message: { error: 'too_many_auth_attempts' } });
const sendLimiter = rateLimit({ windowMs: 60 * 60_000, limit: 12, standardHeaders: 'draft-8', legacyHeaders: false, message: { error: 'hourly_message_limit' } });

app.get('/healthz', asyncRoute(async (_req, res) => {
  await pool.query('SELECT 1');
  res.json({ status: 'ok', database: 'ok', mapbox: 'configured' });
}));

app.post('/api/v1/auth/register', authLimiter, asyncRoute(async (req, res) => {
  const input = registerSchema.parse(req.body);
  const username = input.username.toLowerCase();
  const passwordHash = await bcrypt.hash(input.password, 12);
  const { rows } = await pool.query('INSERT INTO users(username, password_hash) VALUES($1,$2) RETURNING id, username', [username, passwordHash]);
  const user = rows[0] as { id: string; username: string };
  res.status(201).json({ accessToken: accessToken(user), tokenType: 'Bearer', expiresIn: 604800, user: { username: user.username } });
}));

app.post('/api/v1/auth/login', authLimiter, asyncRoute(async (req, res) => {
  const input = registerSchema.parse(req.body);
  const { rows } = await pool.query('SELECT id, username, password_hash FROM users WHERE username = $1', [input.username.toLowerCase()]);
  const user = rows[0] as { id: string; username: string; password_hash: string } | undefined;
  if (!user || !(await bcrypt.compare(input.password, user.password_hash))) { res.status(401).json({ error: 'invalid_credentials' }); return; }
  res.json({ accessToken: accessToken(user), tokenType: 'Bearer', expiresIn: 604800, user: { username: user.username } });
}));

app.put('/api/v1/me/location', requireAuth, asyncRoute(async (req, res) => {
  const input = locationSchema.parse(req.body);
  const point: Coordinate = [input.longitude, input.latitude];
  const region = await reverseGeocode(point);
  await pool.query(`INSERT INTO private_user_locations(user_id, point_ciphertext, city_name, state_code)
    VALUES($1,$2,$3,$4) ON CONFLICT(user_id) DO UPDATE SET point_ciphertext=EXCLUDED.point_ciphertext,
    city_name=EXCLUDED.city_name, state_code=EXCLUDED.state_code, consented_at=now(), updated_at=now()`,
    [req.auth!.id, seal(point), region.city, region.state]);
  res.json({ saved: true, approximateRegion: region, privacy: 'Exact coordinates are encrypted and never returned by public endpoints.' });
}));

app.delete('/api/v1/me/location', requireAuth, asyncRoute(async (req, res) => {
  await pool.query('DELETE FROM private_user_locations WHERE user_id=$1', [req.auth!.id]);
  res.status(204).end();
}));

app.post('/api/v1/messages', requireAuth, sendLimiter, asyncRoute(async (req, res) => {
  const input = messageSchema.parse(req.body);
  const { rows: recipientRows } = await pool.query(`SELECT u.id, l.point_ciphertext, l.city_name, l.state_code
    FROM users u JOIN private_user_locations l ON l.user_id=u.id WHERE u.username=$1`, [input.recipientUsername.toLowerCase()]);
  const recipient = recipientRows[0] as { id: string; point_ciphertext: Buffer; city_name: string; state_code: string } | undefined;
  if (!recipient) { res.status(404).json({ error: 'recipient_not_found_or_location_unavailable' }); return; }
  if (recipient.id === req.auth!.id) { res.status(400).json({ error: 'cannot_send_to_self' }); return; }
  const { rows: senderRows } = await pool.query(`SELECT point_ciphertext, city_name, state_code FROM private_user_locations WHERE user_id=$1`, [req.auth!.id]);
  const sender = senderRows[0] as { point_ciphertext: Buffer; city_name: string; state_code: string } | undefined;
  if (!sender) { res.status(409).json({ error: 'sender_location_consent_required' }); return; }

  const origin = unseal<Coordinate>(sender.point_ciphertext);
  const destination = unseal<Coordinate>(recipient.point_ciphertext);
  const sameCity = sender.city_name.normalize('NFD').replace(/\p{Diacritic}/gu, '').toLowerCase() === recipient.city_name.normalize('NFD').replace(/\p{Diacritic}/gu, '').toLowerCase();
  const route = await mapboxRoute(origin, destination, sameCity ? 'walking' : 'driving');
  const originRegion = { city: sender.city_name, state: sender.state_code };
  const destinationRegion = { city: recipient.city_name, state: recipient.state_code };
  const stops = await makeJourneyStops(route.geometry.coordinates, originRegion, destinationRegion);
  let publicPath: Coordinate[];
  try { publicPath = publicSegment(route.geometry.coordinates); }
  catch { res.status(422).json({ error: 'route_too_short_to_share_safely', hint: 'Use a broader delivery region.' }); return; }

  const duration = animationDuration(route.distance, { city: sender.city_name, state: sender.state_code }, { city: recipient.city_name, state: recipient.state_code });
  const client = await pool.connect();
  let messageId = '';
  let publicId = '';
  try {
    await client.query('BEGIN');
    const message = await client.query(`INSERT INTO anonymous_messages(sender_id, recipient_id, message_ciphertext, is_anonymous)
      VALUES($1,$2,$3,true) RETURNING id`, [req.auth!.id, recipient.id, seal({ text: input.text })]);
    messageId = message.rows[0].id as string;
    const lineString = JSON.stringify({ type: 'LineString', coordinates: publicPath });
    const delivery = await client.query(`INSERT INTO delivery_routes(message_id, origin_city, origin_state, destination_city, destination_state,
        journey_stops, public_path, distance_meters, animation_seconds)
      VALUES($1,$2,$3,$4,$5,$6::jsonb,ST_SetSRID(ST_GeomFromGeoJSON($7),4326),$8,$9) RETURNING public_id`,
      [messageId, sender.city_name, sender.state_code, recipient.city_name, recipient.state_code, JSON.stringify(stops), lineString, Math.round(route.distance), duration]);
    publicId = delivery.rows[0].public_id as string;
    await client.query('COMMIT');
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally { client.release(); }
  res.status(201).json({ messageId, deliveryId: publicId, status: 'in_transit', animationSeconds: duration, publicJourney: { origin: originRegion, stops, destination: destinationRegion, distanceMeters: Math.round(route.distance), routePointCount: publicPath.length } });
  void broadcastMapSnapshot();
}));

app.get('/api/v1/messages', requireAuth, asyncRoute(async (req, res) => {
  const { rows } = await pool.query(`SELECT m.id, m.message_ciphertext, m.status, m.created_at, m.opened_at,
      r.animation_seconds, r.started_at
    FROM anonymous_messages m LEFT JOIN delivery_routes r ON r.message_id=m.id
    WHERE m.recipient_id=$1 ORDER BY m.created_at DESC LIMIT 100`, [req.auth!.id]);
  const items = rows.map((row) => {
    const payload = unseal<{ text: string }>(row.message_ciphertext as Buffer);
    return { id: row.id, text: payload.text, anonymous: true, status: row.status, createdAt: row.created_at, openedAt: row.opened_at, animationSeconds: row.animation_seconds };
  });
  res.json({ items });
}));

app.get('/api/v1/messages/:id', requireAuth, asyncRoute(async (req, res) => {
  const { rows } = await pool.query(`SELECT m.id, m.message_ciphertext, m.status, m.created_at, m.opened_at
    FROM anonymous_messages m WHERE m.id=$1 AND m.recipient_id=$2`, [req.params.id, req.auth!.id]);
  const message = rows[0] as { id: string; message_ciphertext: Buffer; status: string; created_at: Date; opened_at: Date | null } | undefined;
  if (!message) { res.status(404).json({ error: 'message_not_found' }); return; }
  await pool.query('UPDATE anonymous_messages SET opened_at=COALESCE(opened_at,now()), status=CASE WHEN status=\'delivered\' THEN status ELSE \'arriving\' END WHERE id=$1', [message.id]);
  res.json({ id: message.id, text: unseal<{ text: string }>(message.message_ciphertext).text, anonymous: true, status: message.status, createdAt: message.created_at });
}));

app.post('/api/v1/messages/:id/report', requireAuth, asyncRoute(async (req, res) => {
  const { reason } = reportSchema.parse(req.body);
  const { rowCount } = await pool.query('INSERT INTO message_reports(message_id, reporter_id, reason) SELECT id,$2,$3 FROM anonymous_messages WHERE id=$1 AND recipient_id=$2 ON CONFLICT(message_id, reporter_id) DO NOTHING', [req.params.id, req.auth!.id, reason]);
  if (rowCount === 0) { res.status(404).json({ error: 'message_not_found_or_already_reported' }); return; }
  res.status(201).json({ reported: true });
}));

async function getPublicSnapshot() {
  await pool.query(`UPDATE anonymous_messages m SET status = CASE
      WHEN now() >= r.started_at + r.animation_seconds * interval '1 second' THEN 'delivered'
      WHEN now() >= r.started_at + r.animation_seconds * 0.88 * interval '1 second' THEN 'arriving'
      ELSE 'in_transit' END
    FROM delivery_routes r WHERE r.message_id=m.id AND m.status IN ('in_transit','arriving')`);
  const { rows } = await pool.query(`SELECT r.public_id, r.origin_city, r.origin_state, r.destination_city, r.destination_state,
      r.journey_stops, ST_AsGeoJSON(r.public_path)::json AS geometry, r.distance_meters, r.animation_seconds, r.started_at
    FROM delivery_routes r
    WHERE r.started_at + r.animation_seconds * interval '1 second' > now()
    ORDER BY r.started_at DESC LIMIT 250`);
  const now = Date.now();
  return rows.map((row) => {
    const startedAt = new Date(row.started_at as string | Date).getTime();
    const progress = Math.max(0, Math.min(1, (now - startedAt) / (Number(row.animation_seconds) * 1000)));
    const geometry = row.geometry as { coordinates: Coordinate[] };
    return {
      id: row.public_id,
      progress,
      status: progress >= 0.88 ? 'arriving' : 'in_transit',
      startedAt: new Date(startedAt).toISOString(),
      animationSeconds: Number(row.animation_seconds),
      distanceMeters: Number(row.distance_meters),
      origin: { city: row.origin_city, state: row.origin_state },
      stops: row.journey_stops,
      destination: { city: row.destination_city, state: row.destination_state },
      route: geometry,
      destinationIsApproximate: true
    };
  });
}

app.get('/api/v1/map/public', asyncRoute(async (_req, res) => {
  res.setHeader('Cache-Control', 'no-store');
  res.json({ type: 'snapshot', deliveries: await getPublicSnapshot() });
}));

app.use((err: unknown, _req: Request, res: Response, _next: NextFunction) => {
  if (err instanceof z.ZodError) { res.status(400).json({ error: 'invalid_request', issues: err.issues.map(({ path, message }) => ({ path, message })) }); return; }
  if (typeof err === 'object' && err !== null && 'code' in err && err.code === '23505') { res.status(409).json({ error: 'username_unavailable' }); return; }
  console.error('request_failed', err instanceof Error ? err.message : 'unknown_error');
  res.status(500).json({ error: 'internal_server_error' });
});

const server = http.createServer(app);
const wss = new WebSocketServer({ noServer: true, maxPayload: 1024 });
server.on('upgrade', (req, socket, head) => {
  if (new URL(req.url ?? '/', `http://${req.headers.host ?? 'localhost'}`).pathname !== '/ws/map') { socket.destroy(); return; }
  wss.handleUpgrade(req, socket, head, (ws) => { wss.emit('connection', ws, req); });
});
wss.on('connection', (ws) => {
  void getPublicSnapshot().then((deliveries) => {
    if (ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify({ type: 'snapshot', deliveries }));
  }).catch(() => ws.close(1011, 'snapshot_unavailable'));
});

let snapshotBusy = false;
async function broadcastMapSnapshot() {
  if (snapshotBusy || wss.clients.size === 0) return;
  snapshotBusy = true;
  try {
    const payload = JSON.stringify({ type: 'snapshot', deliveries: await getPublicSnapshot() });
    for (const client of wss.clients) if (client.readyState === WebSocket.OPEN) client.send(payload);
  } catch (error) { console.error('map_snapshot_failed', error instanceof Error ? error.message : 'unknown_error'); }
  finally { snapshotBusy = false; }
}

const broadcastTimer = setInterval(() => { void broadcastMapSnapshot(); }, 2_000);
void (async () => {
  await pool.query("ALTER TABLE delivery_routes ADD COLUMN IF NOT EXISTS journey_stops JSONB NOT NULL DEFAULT '[]'::jsonb");
  await pool.query('CREATE INDEX IF NOT EXISTS anonymous_messages_status_idx ON anonymous_messages(status)');
  server.listen(PORT, '0.0.0.0', () => console.log(`Cartinha API listening on :${PORT}`));
})().catch((error) => {
  console.error('startup_migration_failed', error instanceof Error ? error.message : 'unknown_error');
  process.exit(1);
});

async function shutdown() {
  clearInterval(broadcastTimer);
  for (const client of wss.clients) client.close(1001, 'server_shutdown');
  server.close(() => { void pool.end().finally(() => process.exit(0)); });
  setTimeout(() => process.exit(1), 10_000).unref();
}
process.on('SIGTERM', () => { void shutdown(); });
process.on('SIGINT', () => { void shutdown(); });

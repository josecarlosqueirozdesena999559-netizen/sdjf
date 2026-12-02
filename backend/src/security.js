const crypto = require('crypto');
const jwt = require('jsonwebtoken');

const JWT_SECRET = process.env.JWT_SECRET || 'dev_fallback_secret_change_me';
const ENC_KEY_HEX = (process.env.LGPD_ENCRYPTION_KEY || '').trim();
const HASH_PEPPER = process.env.LGPD_HASH_PEPPER || 'giro_pepper_dev';

function getAesKey() {
  if (/^[0-9a-fA-F]{64}$/.test(ENC_KEY_HEX)) {
    return Buffer.from(ENC_KEY_HEX, 'hex');
  }
  return crypto.createHash('sha256').update(ENC_KEY_HEX || JWT_SECRET).digest();
}

function isValidEmail(email) {
  return /^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,64}$/i.test(String(email || '').trim());
}

function isValidCPF(raw) {
  const digits = String(raw || '').replace(/\D/g, '');
  if (digits.length !== 11 || /^(\d)\1{10}$/.test(digits)) return false;

  let sum1 = 0;
  for (let i = 0; i < 9; i++) sum1 += Number(digits[i]) * (10 - i);
  let d1 = (sum1 * 10) % 11;
  if (d1 === 10) d1 = 0;
  if (d1 !== Number(digits[9])) return false;

  let sum2 = 0;
  for (let i = 0; i < 10; i++) sum2 += Number(digits[i]) * (11 - i);
  let d2 = (sum2 * 10) % 11;
  if (d2 === 10) d2 = 0;
  return d2 === Number(digits[10]);
}

function isValidCNPJ(raw) {
  const digits = String(raw || '').replace(/\D/g, '');
  if (digits.length !== 14 || /^(\d)\1{13}$/.test(digits)) return false;

  const w1 = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
  let s1 = 0;
  for (let i = 0; i < 12; i++) s1 += Number(digits[i]) * w1[i];
  const d1 = s1 % 11 < 2 ? 0 : 11 - (s1 % 11);
  if (d1 !== Number(digits[12])) return false;

  const w2 = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
  let s2 = 0;
  for (let i = 0; i < 13; i++) s2 += Number(digits[i]) * w2[i];
  const d2 = s2 % 11 < 2 ? 0 : 11 - (s2 % 11);
  return d2 === Number(digits[13]);
}

function hashDocument(rawDigits) {
  const clean = String(rawDigits || '').replace(/\D/g, '');
  return crypto.createHash('sha256').update(`${HASH_PEPPER}:${clean}`).digest('hex');
}

function encryptPII(plaintext) {
  const key = getAesKey();
  const iv = crypto.randomBytes(12);
  const cipher = crypto.createCipheriv('aes-256-gcm', key, iv);
  const encrypted = Buffer.concat([cipher.update(String(plaintext), 'utf8'), cipher.final()]);
  const tag = cipher.getAuthTag();
  return `${iv.toString('hex')}:${tag.toString('hex')}:${encrypted.toString('hex')}`;
}

function decryptPII(payload) {
  const [ivHex, tagHex, encHex] = String(payload || '').split(':');
  if (!ivHex || !tagHex || !encHex) return '';
  const key = getAesKey();
  const decipher = crypto.createDecipheriv('aes-256-gcm', key, Buffer.from(ivHex, 'hex'));
  decipher.setAuthTag(Buffer.from(tagHex, 'hex'));
  return Buffer.concat([decipher.update(Buffer.from(encHex, 'hex')), decipher.final()]).toString('utf8');
}

function signAccessToken(user) {
  return jwt.sign(
    { sub: user.id, role: user.role, email: user.email, name: user.name },
    JWT_SECRET,
    { expiresIn: '7d' }
  );
}

function authMiddleware(req, res, next) {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : '';
  if (!token) return res.status(401).json({ error: 'Token de autenticação ausente.' });
  try {
    req.user = jwt.verify(token, JWT_SECRET);
    next();
  } catch {
    return res.status(401).json({ error: 'Sessão expirada ou token inválido.' });
  }
}

module.exports = {
  isValidEmail,
  isValidCPF,
  isValidCNPJ,
  hashDocument,
  encryptPII,
  decryptPII,
  signAccessToken,
  authMiddleware
};

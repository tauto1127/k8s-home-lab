'use strict';

/**
 * Access-authenticated MCP gateway for the existing Hindsight backend.
 *
 * Verifies Cloudflare Access's Cf-Access-Jwt-Assertion signature, issuer,
 * audience and expiration using the Access organization's public JWKS.
 * Only forwards MCP transport methods to Hindsight's multi-bank endpoint.
 * Defaults unspecified bank operations to personal.
 * Replaces Cloudflare's OAuth Authorization header with Hindsight's
 * existing backend API key, which remains private inside Kubernetes.
 *
 * This gateway is deliberately not a general-purpose HTTP reverse proxy.
 */
const http = require('node:http');
const crypto = require('node:crypto');

const REQUIRED_ENV = [
  'CF_ACCESS_AUD', 'CF_ACCESS_ISS', 'CF_ACCESS_JWKS_URL',
  'HINDSIGHT_ORIGIN', 'HINDSIGHT_BACKEND_KEY',
];
function configFromEnv(env = process.env) {
  for (const name of REQUIRED_ENV) {
    if (!env[name]) throw new Error('Required config missing: ' + name);
  }
  const u = new URL(env.HINDSIGHT_ORIGIN);
  if (u.protocol !== 'http:' || !['127.0.0.1', 'localhost', 'hindsight-api.hindsight.svc.cluster.local'].includes(u.hostname)) {
    throw new Error('HINDSIGHT_ORIGIN must be the approved in-cluster Hindsight origin');
  }
  if (new URL(env.CF_ACCESS_JWKS_URL).protocol !== 'https:') {
    throw new Error('Access JWKS URL must use HTTPS');
  }
  return {
    audience: env.CF_ACCESS_AUD,
    issuer: env.CF_ACCESS_ISS,
    jwksUrl: env.CF_ACCESS_JWKS_URL,
    origin: u,
    backendKey: env.HINDSIGHT_BACKEND_KEY,
    listenPort: Number(env.PORT || '8080'),
  };
}

function jwtParts(token) {
  if (typeof token !== 'string' || token.length > 12000 || token.split('.').length !== 3) {
    throw new Error('Invalid JWT structure');
  }
  const [h, p, s] = token.split('.');
  if (h.length > 2048 || p.length > 8192 || !/^[A-Za-z0-9_-]+$/.test(h + p + s)) {
    throw new Error('Invalid JWT encoding');
  }
  return {encoded: h + '.' + p, header: JSON.parse(Buffer.from(h, 'base64url').toString('utf8')),
    claims: JSON.parse(Buffer.from(p, 'base64url').toString('utf8')), signature: Buffer.from(s, 'base64url')};
}

function createVerifier(cfg, fetchImpl = fetch) {
  let keys = new Map();
  let expiry = 0;
  let inFlight;
  async function loadKeys() {
    if (Date.now() < expiry && keys.size) return keys;
    if (inFlight) return inFlight;
    inFlight = (async () => {
      const response = await fetchImpl(cfg.jwksUrl, {signal: AbortSignal.timeout(5000), redirect: 'error'});
      if (!response.ok) throw new Error('JWKS HTTP ' + response.status);
      const body = await response.json();
      const next = new Map();
      for (const jwk of body.keys || []) {
        if (jwk.kty === 'RSA' && jwk.kid && (!jwk.alg || jwk.alg === 'RS256') &&
            jwk.use !== 'enc') {
          next.set(jwk.kid, crypto.createPublicKey({key: jwk, format: 'jwk'}));
        }
      }
      if (!next.size) throw new Error('No RS256 JWKS key available');
      keys = next;
      expiry = Date.now() + 5 * 60 * 1000;
      return keys;
    })();
    try { return await inFlight; } finally { inFlight = null; }
  }
  return async function verify(token) {
    const jwt = jwtParts(token);
    if (jwt.header.alg !== 'RS256' || !jwt.header.kid || jwt.header.typ && jwt.header.typ !== 'JWT') {
      throw new Error('Untrusted JWT algorithm or key');
    }
    let jwks = await loadKeys();
    let key = jwks.get(jwt.header.kid);
    if (!key) { expiry = 0; jwks = await loadKeys(); key = jwks.get(jwt.header.kid); }
    if (!key || !crypto.verify('RSA-SHA256', Buffer.from(jwt.encoded), key, jwt.signature)) {
      throw new Error('JWT signature invalid');
    }
    const claims = jwt.claims;
    const now = Math.floor(Date.now() / 1000);
    const audiences = Array.isArray(claims.aud) ? claims.aud : [claims.aud];
    if (claims.iss !== cfg.issuer || !audiences.includes(cfg.audience) ||
        !Number.isInteger(claims.exp) || claims.exp <= now - 30 ||
        claims.exp > now + 86400 ||
        Number.isInteger(claims.nbf) && claims.nbf > now + 30 ||
        !claims.sub) {
      throw new Error('JWT claims invalid');
    }
    return claims;
  };
}

const REQUEST_HEADERS = new Set([
  'accept', 'content-type', 'content-length', 'mcp-protocol-version',
  'mcp-session-id', 'last-event-id', 'user-agent',
]);
const RESPONSE_HEADERS = new Set([
  'content-type', 'content-length', 'cache-control', 'mcp-session-id',
  'retry-after', 'etag', 'last-modified',
]);

function requestsOtherBank(value) {
  if (!value || typeof value !== 'object') return false;
  if (Array.isArray(value)) return value.some(requestsOtherBank);
  return Object.entries(value).some(([key, item]) =>
    key === 'bank_id' && item !== 'research' || requestsOtherBank(item));
}

async function readResearchBody(req) {
  const chunks = [];
  let size = 0;
  for await (const chunk of req) {
    size += chunk.length;
    if (size > 1024 * 1024) {
      const error = new Error('MCP request too large');
      error.status = 413;
      throw error;
    }
    chunks.push(chunk);
  }
  const body = Buffer.concat(chunks);
  let payload;
  try { payload = JSON.parse(body.toString('utf8')); }
  catch {
    const error = new Error('Invalid JSON-RPC request');
    error.status = 400;
    throw error;
  }
  if (requestsOtherBank(payload)) {
    const error = new Error('Research endpoint cannot access other banks');
    error.status = 403;
    throw error;
  }
  return body;
}

function createGateway(cfg, options = {}) {
  const verify = options.verify || createVerifier(cfg, options.fetchImpl);
  const forward = options.httpImpl || http;
  return http.createServer(async (req, res) => {
    const pathname = new URL(req.url, 'http://localhost').pathname;
    if (pathname === '/healthz' && req.method === 'GET') {
      res.writeHead(200, {'content-type': 'text/plain'}); res.end('ok'); return;
    }
    const researchOnly = pathname === '/mcp/research' || pathname === '/mcp/research/';
    if (pathname !== '/mcp' && pathname !== '/mcp/' && !researchOnly) {
      res.writeHead(404); res.end(); return;
    }
    if (!['GET', 'POST', 'DELETE'].includes(req.method)) {
      res.writeHead(405); res.end(); return;
    }
    try {
      // Do not trust client-supplied OAuth tokens or arbitrary headers.
      // Cloudflare Access attaches a signed JWT after authenticating a client.
      await verify(req.headers['cf-access-jwt-assertion']);
    } catch {
      res.writeHead(401, {'cache-control': 'no-store', 'content-type': 'application/json'});
      res.end(JSON.stringify({error:'Cloudflare Access authentication required'})); return;
    }
    const headers = {};
    for (const [key, value] of Object.entries(req.headers)) {
      if (REQUEST_HEADERS.has(key) && value != null) headers[key] = value;
    }
    headers.authorization = 'Bearer ' + cfg.backendKey;
    // The research URL is a separate, bank-scoped connector; never honor
    // a caller-supplied bank header or cross-bank JSON-RPC arguments.
    headers['x-bank-id'] = researchOnly ? 'research' : 'personal';
    let body;
    if (researchOnly && req.method === 'POST') {
      try { body = await readResearchBody(req); }
      catch (error) {
        res.writeHead(error.status || 400, {'content-type':'application/json'});
        res.end(JSON.stringify({error:error.message})); return;
      }
    }
    const options = {
      hostname: cfg.origin.hostname,
      port: cfg.origin.port || 80,
      path: '/mcp/',
      method: req.method,
      headers,
      timeout: 180000,
    };
    const upstream = forward.request(options, response => {
      const allowed = {};
      for (const [key, value] of Object.entries(response.headers)) {
        if (RESPONSE_HEADERS.has(key) && value != null) allowed[key] = value;
      }
      res.writeHead(response.statusCode || 502, allowed);
      response.pipe(res);
    });
    upstream.on('timeout', () => upstream.destroy(new Error('Hindsight gateway timeout')));
    upstream.on('error', () => {
      if (!res.headersSent) {
        res.writeHead(502, {'content-type':'application/json'});
        res.end(JSON.stringify({error:'Hindsight unavailable'}));
      } else { res.destroy(); }
    });
    if (body) upstream.end(body);
    else req.pipe(upstream);
  });
}

if (require.main === module) {
  const cfg = configFromEnv();
  const server = createGateway(cfg);
  server.listen(cfg.listenPort, '0.0.0.0', () => {
    console.log('Hindsight Access JWT MCP gateway listening on', cfg.listenPort);
  });
}
module.exports = {configFromEnv, jwtParts, createVerifier, createGateway};

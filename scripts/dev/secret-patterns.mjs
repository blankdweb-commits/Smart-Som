// Secret-shaped string patterns for bundle scanning (AD2 guard).
// scan(text) returns COUNTS per pattern only - never the matched text.
// Patterns: Supabase management tokens (sbp_ + 40 chars), sb_secret_
// service keys, and JWTs whose payload role is service_role.
const SBP_RE = /sbp_[A-Za-z0-9]{40}/g;
const SB_SECRET_RE = /sb_secret_[A-Za-z0-9_-]{10,}/g;
const JWT_RE = /eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/g;

export function scan(text) {
  const s = String(text || '');
  let jwtServiceRole = 0;
  for (const m of s.matchAll(JWT_RE)) {
    try {
      const payload = JSON.parse(Buffer.from(m[0].split('.')[1], 'base64url').toString('utf8'));
      if (payload && payload.role === 'service_role') jwtServiceRole++;
    } catch { /* not a decodable JWT payload: ignore */ }
  }
  return {
    sbp_token: (s.match(SBP_RE) || []).length,
    sb_secret: (s.match(SB_SECRET_RE) || []).length,
    jwt_service_role: jwtServiceRole,
  };
}

export function hasSecrets(text) {
  const r = scan(text);
  return r.sbp_token > 0 || r.sb_secret > 0 || r.jwt_service_role > 0;
}

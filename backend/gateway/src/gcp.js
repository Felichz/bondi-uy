// Google ID token for calling the private Cloud Run service where OTP lives.
// Without it Cloud Run refuses the request before starting the container, so
// nobody but the gateway can make it work (or spend the free tier).
//
// GCP_SA_KEY: the JSON key of a service account with roles/run.invoker.

let cached = null; // { token, until, audience }

const b64url = (bytes) =>
  btoa(String.fromCharCode(...new Uint8Array(bytes)))
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '');
const b64urlText = (s) => b64url(new TextEncoder().encode(s));

function pemToDer(pem) {
  const b64 = pem.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '');
  const raw = atob(b64);
  const out = new Uint8Array(raw.length);
  for (let i = 0; i < raw.length; i++) out[i] = raw.charCodeAt(i);
  return out.buffer;
}

/** An ID token for [audience] (the Cloud Run URL), cached until near expiry. */
export async function idToken(saKeyJson, audience) {
  const now = Math.floor(Date.now() / 1000);
  if (cached && cached.audience === audience && now < cached.until) return cached.token;
  const sa = JSON.parse(saKeyJson);
  const header = b64urlText(JSON.stringify({ alg: 'RS256', typ: 'JWT', kid: sa.private_key_id }));
  const claims = b64urlText(
    JSON.stringify({
      iss: sa.client_email,
      sub: sa.client_email,
      aud: 'https://oauth2.googleapis.com/token',
      target_audience: audience,
      iat: now,
      exp: now + 3600,
    }),
  );
  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemToDer(sa.private_key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signed = `${header}.${claims}`;
  const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(signed));
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: `${signed}.${b64url(sig)}`,
    }),
  });
  if (!res.ok) throw new Error(`google token HTTP ${res.status}`);
  const { id_token } = await res.json();
  // Google's ID tokens last an hour: renewed 5 minutes early.
  cached = { token: id_token, until: now + 3300, audience };
  return id_token;
}

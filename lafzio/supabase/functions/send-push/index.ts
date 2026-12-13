// Supabase Edge Function: send-push
// Sends high-priority data-only FCM v1 push notifications for Lafzio calls and messages.
// Auth & Database remain on Supabase; only push transport uses Firebase Cloud Messaging.
//
// Deploy with:
//   supabase secrets set FIREBASE_SERVICE_ACCOUNT='{"type":"service_account",...}'
//   supabase functions deploy send-push

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

function base64UrlEncode(data: Uint8Array | string): string {
  const bytes = typeof data === 'string' ? new TextEncoder().encode(data) : data;
  let binary = '';
  for (let i = 0; i < bytes.length; i++) binary += String.fromCharCode(bytes[i]);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

async function getFcmAccessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claim = base64UrlEncode(
    JSON.stringify({
      iss: sa.client_email,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token',
      iat: now,
      exp: now + 3600,
    }),
  );
  const unsignedJwt = `${header}.${claim}`;

  const pem = sa.private_key
    .replace(/-----BEGIN PRIVATE KEY-----/g, '')
    .replace(/-----END PRIVATE KEY-----/g, '')
    .replace(/\s+/g, '');
  const binaryDer = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));

  const cryptoKey = await crypto.subtle.importKey(
    'pkcs8',
    binaryDer.buffer,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    cryptoKey,
    new TextEncoder().encode(unsignedJwt),
  );
  const jwt = `${unsignedJwt}.${base64UrlEncode(new Uint8Array(sig))}`;

  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: jwt,
    }),
  });
  if (!res.ok) {
    throw new Error(`Google OAuth error (${res.status}): ${await res.text()}`);
  }
  const json = await res.json();
  return json.access_token as string;
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', {
      headers: {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
      },
    });
  }

  try {
    const authHeader = req.headers.get('Authorization');
    if (!authHeader) {
      return Response.json({ error: 'Missing Authorization header' }, { status: 401 });
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const saRaw = Deno.env.get('FIREBASE_SERVICE_ACCOUNT');

    if (!saRaw) {
      return Response.json(
        { error: 'FIREBASE_SERVICE_ACCOUNT secret is not configured' },
        { status: 500 },
      );
    }
    const sa = JSON.parse(saRaw) as ServiceAccount;

    // Verify authenticated caller JWT explicitly (works even with gateway legacy-JWT check OFF)
    const jwt = authHeader.replace(/^Bearer\s+/i, '').trim();
    const admin = createClient(supabaseUrl, serviceRoleKey);
    const {
      data: { user },
      error: authError,
    } = await admin.auth.getUser(jwt);
    if (authError || !user) {
      return Response.json(
        { error: authError?.message ?? 'Unauthorized' },
        { status: 401 },
      );
    }

    const body = (await req.json()) as Record<string, unknown>;
    const recipientId = String(body.recipient_id ?? '');
    const type = String(body.type ?? '');
    if (!recipientId || !type || recipientId === user.id) {
      return Response.json({ ok: true, skipped: 'invalid_target' });
    }

    const [{ data: recipient }, { data: sender }] = await Promise.all([
      admin.from('profiles').select('fcm_token').eq('id', recipientId).maybeSingle(),
      admin.from('profiles').select('name').eq('id', user.id).maybeSingle(),
    ]);

    const fcmToken = recipient?.fcm_token as string | null | undefined;
    if (!fcmToken) {
      return Response.json({ ok: true, skipped: 'no_token' });
    }

    const data: Record<string, string> = {};
    for (const [k, v] of Object.entries(body)) {
      if (v !== null && v !== undefined) data[k] = String(v);
    }
    if (!data.sender_name && sender?.name) {
      data.sender_name = String(sender.name);
    }
    if (type === 'call' && !data.caller_name && sender?.name) {
      data.caller_name = String(sender.name);
    }

    const accessToken = await getFcmAccessToken(sa);
    const fcmRes = await fetch(
      `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${accessToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          message: {
            token: fcmToken,
            data,
            android: {
              priority: 'HIGH',
              ttl: type === 'call' || type === 'call_ended' ? '60s' : '86400s',
            },
          },
        }),
      },
    );

    if (!fcmRes.ok) {
      const errText = await fcmRes.text();
      if (errText.includes('UNREGISTERED') || fcmRes.status === 404) {
        await admin.from('profiles').update({ fcm_token: null }).eq('id', recipientId);
      }
      return Response.json({ ok: false, error: errText }, { status: 502 });
    }

    return Response.json({ ok: true });
  } catch (err) {
    return Response.json({ error: String(err) }, { status: 500 });
  }
});

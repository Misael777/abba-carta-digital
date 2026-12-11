// Envío de notificaciones push con Firebase Cloud Messaging (API HTTP v1).
// Requiere FCM_SERVICE_ACCOUNT_JSON (cuenta de servicio de Firebase).

interface CuentaServicio {
  project_id: string;
  client_email: string;
  private_key: string;
}

let cache: { token: string; expira: number } | null = null;

const b64url = (data: ArrayBuffer | string) => {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : new Uint8Array(data);
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

async function tokenAcceso(c: CuentaServicio): Promise<string> {
  if (cache && cache.expira > Date.now() + 60_000) return cache.token;
  const ahora = Math.floor(Date.now() / 1000);
  const cabecera = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const datos = b64url(JSON.stringify({
    iss: c.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: ahora,
    exp: ahora + 3600,
  }));
  const pem = c.private_key.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (ch) => ch.charCodeAt(0));
  const llave = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const firma = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    llave,
    new TextEncoder().encode(`${cabecera}.${datos}`),
  );
  const jwt = `${cabecera}.${datos}.${b64url(firma)}`;

  const r = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: jwt }),
  });
  const t = await r.json();
  if (!r.ok) throw new Error(`FCM token: ${t.error ?? r.status}`);
  cache = { token: t.access_token, expira: Date.now() + t.expires_in * 1000 };
  return cache.token;
}

/** Envía la notificación a cada token. Devuelve los tokens inválidos (para borrarlos). */
export async function enviarPush(
  tokens: string[],
  n: { titulo: string; cuerpo: string; datos?: Record<string, string> },
): Promise<string[]> {
  const json = Deno.env.get("FCM_SERVICE_ACCOUNT_JSON");
  if (!json || tokens.length === 0) return [];
  const c = JSON.parse(json) as CuentaServicio;
  const acceso = await tokenAcceso(c);
  const invalidos: string[] = [];
  await Promise.all(tokens.map(async (token) => {
    const r = await fetch(`https://fcm.googleapis.com/v1/projects/${c.project_id}/messages:send`, {
      method: "POST",
      headers: { Authorization: `Bearer ${acceso}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        message: {
          token,
          notification: { title: n.titulo, body: n.cuerpo },
          data: n.datos ?? {},
          android: { priority: "high" },
          webpush: { headers: { Urgency: "high" } },
        },
      }),
    });
    if (r.status === 404 || r.status === 400) invalidos.push(token);
  }));
  return invalidos;
}

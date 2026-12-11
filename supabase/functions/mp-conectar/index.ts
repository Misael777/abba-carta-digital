// ABBA-56 · Abba conecta su cuenta de Mercado Pago (OAuth).
//  POST (admin, con sesión)  → { url }  para abrir la autorización de MP
//  GET  ?code&state          → callback de MP: guarda el token en el Vault y vuelve al panel
import { hmacHex } from "../_shared/pasarelas/mercadopago.ts";
import { ErrorHttp, json, servir } from "../_shared/http.ts";
import { admin, exigirAdmin } from "../_shared/supabase.ts";

const CLIENT_ID = () => Deno.env.get("MP_CLIENT_ID") ?? "";
const CLIENT_SECRET = () => Deno.env.get("MP_CLIENT_SECRET") ?? "";
const PANEL_URL = () => Deno.env.get("PANEL_URL") ?? "http://localhost:5000";
const REDIRECT = () => `${Deno.env.get("SUPABASE_URL")}/functions/v1/mp-conectar`;

/** state = localId.expira.firma  (evita que alguien conecte su cuenta a otro local) */
async function firmarEstado(localId: string) {
  const expira = Date.now() + 15 * 60_000;
  const firma = await hmacHex(CLIENT_SECRET(), `${localId}.${expira}`);
  return `${localId}.${expira}.${firma}`;
}

async function verificarEstado(state: string): Promise<string> {
  const [localId, expira, firma] = state.split(".");
  if (!localId || !expira || !firma || Number(expira) < Date.now()) {
    throw new ErrorHttp(400, "Enlace vencido");
  }
  if (await hmacHex(CLIENT_SECRET(), `${localId}.${expira}`) !== firma) {
    throw new ErrorHttp(400, "Enlace inválido");
  }
  return localId;
}

Deno.serve(servir(async (req) => {
  const db = admin();

  if (req.method === "POST") {
    const { perfil } = await exigirAdmin(req, db);
    const localId = perfil.local_id ?? new URL(req.url).searchParams.get("local");
    if (!localId) throw new ErrorHttp(400, "Local requerido");
    const url = new URL("https://auth.mercadopago.com/authorization");
    url.searchParams.set("client_id", CLIENT_ID());
    url.searchParams.set("response_type", "code");
    url.searchParams.set("platform_id", "mp");
    url.searchParams.set("state", await firmarEstado(localId));
    url.searchParams.set("redirect_uri", REDIRECT());
    return json(req, { url: url.toString() });
  }

  // Callback de Mercado Pago
  const params = new URL(req.url).searchParams;
  const code = params.get("code");
  const localId = await verificarEstado(params.get("state") ?? "");
  if (!code) return Response.redirect(`${PANEL_URL()}/#/ajustes?mp=cancelado`, 302);

  const r = await fetch("https://api.mercadopago.com/oauth/token", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      client_id: CLIENT_ID(),
      client_secret: CLIENT_SECRET(),
      grant_type: "authorization_code",
      code,
      redirect_uri: REDIRECT(),
    }),
  });
  const t = await r.json();
  if (!r.ok || !t.access_token) {
    console.error("OAuth MP falló", r.status, t?.message);
    return Response.redirect(`${PANEL_URL()}/#/ajustes?mp=error`, 302);
  }

  const secreto = JSON.stringify({
    access_token: t.access_token,
    refresh_token: t.refresh_token,
    expira: Date.now() + (t.expires_in ?? 0) * 1000,
  });
  const { error } = await db.rpc("guardar_secreto_pasarela", {
    p_local: localId,
    p_pasarela: "mercadopago",
    p_cuenta: String(t.user_id ?? ""),
    p_secreto: secreto,
  });
  if (error) throw error;
  return Response.redirect(`${PANEL_URL()}/#/ajustes?mp=conectado`, 302);
}));

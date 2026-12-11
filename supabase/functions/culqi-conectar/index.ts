// ABBA-56 · El admin guarda la llave secreta de Culqi de su local (queda cifrada en el Vault).
// POST { llave_secreta: "sk_live_...", llave_publica: "pk_live_..." }
import { cuerpo, ErrorHttp, json, servir } from "../_shared/http.ts";
import { admin, exigirAdmin } from "../_shared/supabase.ts";

Deno.serve(servir(async (req) => {
  if (req.method !== "POST") throw new ErrorHttp(405, "Método no permitido");
  const db = admin();
  const { perfil } = await exigirAdmin(req, db);
  const localId = perfil.local_id ?? new URL(req.url).searchParams.get("local");
  if (!localId) throw new ErrorHttp(400, "Local requerido");

  const { llave_secreta, llave_publica } = await cuerpo<{ llave_secreta: string; llave_publica: string }>(
    req,
  );
  if (!/^sk_(test|live)_/.test(llave_secreta ?? "")) throw new ErrorHttp(400, "Llave secreta no válida");
  if (!/^pk_(test|live)_/.test(llave_publica ?? "")) throw new ErrorHttp(400, "Llave pública no válida");

  // Verificar la llave con una consulta simple antes de guardarla.
  const prueba = await fetch("https://api.culqi.com/v2/charges?limit=1", {
    headers: { Authorization: `Bearer ${llave_secreta}` },
  });
  if (prueba.status === 401) throw new ErrorHttp(400, "Culqi rechazó la llave secreta");

  const { error } = await db.rpc("guardar_secreto_pasarela", {
    p_local: localId,
    p_pasarela: "culqi",
    p_cuenta: llave_publica,
    p_secreto: llave_secreta,
  });
  if (error) throw error;
  return json(req, { ok: true });
}));

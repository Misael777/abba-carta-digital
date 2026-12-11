// ABBA-58 · El cliente borra su cuenta desde la app (requisito de App Store y Google Play).
// Sus pedidos se conservan para la contabilidad de Abba, pero sin vínculo con la persona.
import { ErrorHttp, json, servir } from "../_shared/http.ts";
import { admin, perfil, usuario } from "../_shared/supabase.ts";

Deno.serve(servir(async (req) => {
  if (req.method !== "POST") throw new ErrorHttp(405, "Método no permitido");
  const db = admin();
  const u = await usuario(req, db);
  const p = await perfil(db, u.id);
  if (p && p.rol !== "cliente") {
    throw new ErrorHttp(403, "Las cuentas del personal se eliminan desde el panel de Abba");
  }
  await db.from("dispositivos").delete().eq("usuario_id", u.id);
  const { error } = await db.auth.admin.deleteUser(u.id);
  if (error) throw error;
  return json(req, { ok: true });
}));

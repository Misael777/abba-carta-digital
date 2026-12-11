// ABBA-55 · El admin reembolsa un pedido pagado. Devuelve el dinero en la pasarela y la comisión.
// POST { pedido_id }
import { cuerpo, ErrorHttp, json, servir } from "../_shared/http.ts";
import { admin, exigirAdmin, pasarelaDelLocal } from "../_shared/supabase.ts";

Deno.serve(servir(async (req) => {
  if (req.method !== "POST") throw new ErrorHttp(405, "Método no permitido");
  const db = admin();
  const { perfil } = await exigirAdmin(req, db);
  const { pedido_id } = await cuerpo<{ pedido_id: string }>(req);

  const { data: ped } = await db.from("pedidos").select("id, local_id, estado").eq("id", pedido_id).single();
  if (!ped || (perfil.rol === "admin" && ped.local_id !== perfil.local_id)) {
    throw new ErrorHttp(404, "Pedido no encontrado");
  }
  const { data: pago } = await db.from("pagos").select("externo_id").eq("pedido_id", ped.id)
    .eq("estado", "aprobado").maybeSingle();
  if (!pago?.externo_id) throw new ErrorHttp(409, "El pedido no tiene un pago aprobado");

  const pasarela = await pasarelaDelLocal(db, ped.local_id);
  await pasarela.reembolsar(pago.externo_id);
  const { error } = await db.rpc("reembolsar_pedido", { p_pedido: ped.id });
  if (error) throw error;
  return json(req, { ok: true });
}));

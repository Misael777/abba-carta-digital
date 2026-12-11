// ABBA-33 · Cobra un pedido con el token de la pasarela generado en el dispositivo.
// POST { pedido_id, token, metodo: "yape"|"tarjeta", metodo_pago_id?, email? }
import { cuerpo, ErrorHttp, json, servir } from "../_shared/http.ts";
import { ErrorPasarela, type MetodoPago } from "../_shared/pasarelas/index.ts";
import { admin, pasarelaDelLocal, usuario } from "../_shared/supabase.ts";

interface Entrada {
  pedido_id: string;
  token: string;
  metodo: MetodoPago;
  metodo_pago_id?: string;
  email?: string;
}

Deno.serve(servir(async (req) => {
  if (req.method !== "POST") throw new ErrorHttp(405, "Método no permitido");
  const db = admin();
  const u = await usuario(req, db);
  const e = await cuerpo<Entrada>(req);
  if (!e.pedido_id || !e.token || !["yape", "tarjeta"].includes(e.metodo)) {
    throw new ErrorHttp(400, "Datos de pago incompletos");
  }

  // El pedido debe ser del usuario y estar esperando pago. El total sale de la base, no de la app.
  const { data: ped } = await db.from("pedidos")
    .select("id, local_id, cliente_id, codigo, total_cent, productos_cant, estado")
    .eq("id", e.pedido_id).single();
  if (!ped || ped.cliente_id !== u.id) throw new ErrorHttp(404, "Pedido no encontrado");
  if (ped.estado === "pagado") return json(req, { estado: "pagado" });
  if (ped.estado !== "pago_pendiente") throw new ErrorHttp(409, "Este pedido ya no se puede pagar");

  const { data: local } = await db.from("locales").select("nombre, comision_cent").eq("id", ped.local_id)
    .single();
  const comision = ped.productos_cant * (local?.comision_cent ?? 0);
  const pasarela = await pasarelaDelLocal(db, ped.local_id);

  let cobro;
  try {
    cobro = await pasarela.crearCobro({
      pedidoId: ped.id,
      totalCent: ped.total_cent,
      comisionCent: comision,
      token: e.token,
      metodo: e.metodo,
      metodoPagoId: e.metodo_pago_id,
      email: e.email || u.email || `cliente-${u.id.slice(0, 8)}@pide.abba.pe`,
      descripcion: `${local?.nombre ?? "Abba"} · Pedido ${ped.codigo}`,
    });
  } catch (err) {
    if (err instanceof ErrorPasarela && err.status < 500) {
      throw new ErrorHttp(402, "No pudimos procesar el pago. Revisa los datos e intenta de nuevo.");
    }
    throw err;
  }

  const crudo = cobro.crudo as Record<string, unknown>;
  if (cobro.estado === "aprobado") {
    const { error } = await db.rpc("confirmar_pago", {
      p_pedido: ped.id,
      p_pasarela: pasarela.nombre,
      p_externo: cobro.externoId,
      p_metodo: e.metodo,
      p_monto: cobro.montoCent,
      p_fee: cobro.feeCent ?? null,
      p_split: cobro.comisionSeparada,
      p_respuesta: { id: crudo?.id, status: crudo?.status ?? crudo?.outcome },
    });
    if (error) throw error;
    return json(req, { estado: "pagado" });
  }

  if (cobro.estado === "rechazado") {
    await db.rpc("registrar_rechazo", {
      p_pedido: ped.id,
      p_pasarela: pasarela.nombre,
      p_externo: cobro.externoId,
      p_metodo: e.metodo,
      p_monto: ped.total_cent,
      p_respuesta: { id: crudo?.id, status: crudo?.status ?? crudo?.outcome },
    });
    return json(req, { estado: "rechazado", mensaje: cobro.mensaje }, 402);
  }

  // Pendiente: el webhook confirmará; la app escucha el pedido en tiempo real.
  return json(req, { estado: "pendiente" });
}));

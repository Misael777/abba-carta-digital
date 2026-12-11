// ABBA-52 · Push cuando cambia el estado de un pedido.
// Se configura como Database Webhook en Supabase: tabla pedidos, evento UPDATE,
// header  x-webhook-secreto: <NOTIFICAR_SECRETO>.
import { enviarPush } from "../_shared/fcm.ts";
import { ErrorHttp, json, servir } from "../_shared/http.ts";
import { admin } from "../_shared/supabase.ts";

interface Pedido {
  id: string;
  local_id: string;
  cliente_id: string;
  codigo: string;
  estado: string;
  modalidad: "mesa" | "llevar";
  mesa: number | null;
}

Deno.serve(servir(async (req) => {
  if (req.headers.get("x-webhook-secreto") !== Deno.env.get("NOTIFICAR_SECRETO")) {
    throw new ErrorHttp(401, "No autorizado");
  }
  const { record: nuevo, old_record: viejo } = await req.json() as { record: Pedido; old_record?: Pedido };
  if (!nuevo || nuevo.estado === viejo?.estado) return json(req, { ok: true });

  const db = admin();
  let usuarios: string[] = [];
  let mensaje: { titulo: string; cuerpo: string } | null = null;

  if (nuevo.estado === "pagado") {
    // Aviso a la barra y admins del local
    const { data } = await db.from("perfiles").select("id").eq("local_id", nuevo.local_id)
      .in("rol", ["barra", "admin"]);
    usuarios = (data ?? []).map((p) => p.id);
    mensaje = {
      titulo: `Nuevo pedido ${nuevo.codigo}`,
      cuerpo: nuevo.modalidad === "mesa" ? `Para la mesa ${nuevo.mesa}` : "Para llevar",
    };
  } else if (nuevo.estado === "listo") {
    usuarios = [nuevo.cliente_id];
    mensaje = {
      titulo: "¡Tu pedido está listo! ☕",
      cuerpo: nuevo.modalidad === "mesa"
        ? `Va en camino a tu mesa ${nuevo.mesa}.`
        : `Recógelo en la barra con el código ${nuevo.codigo}.`,
    };
  }
  if (!mensaje || usuarios.length === 0) return json(req, { ok: true });

  const { data: disp } = await db.from("dispositivos").select("token").in("usuario_id", usuarios);
  const invalidos = await enviarPush((disp ?? []).map((d) => d.token), {
    ...mensaje,
    datos: { pedido_id: nuevo.id, estado: nuevo.estado },
  });
  if (invalidos.length) await db.from("dispositivos").delete().in("token", invalidos);
  return json(req, { ok: true, enviados: (disp?.length ?? 0) - invalidos.length });
}));

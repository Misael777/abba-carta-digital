// Lógica común de webhooks de pasarela (ABBA-34).
// URL a configurar en la pasarela: https://<ref>.supabase.co/functions/v1/webhook-<mp|culqi>?local=<id>[&clave=...]
import { json, servir } from "./http.ts";
import type { NombrePasarela } from "./pasarelas/index.ts";
import { admin, pasarelaDelLocal } from "./supabase.ts";

export function webhook(nombre: NombrePasarela) {
  return servir(async (req) => {
    if (req.method !== "POST") return json(req, { ok: true });
    const localId = new URL(req.url).searchParams.get("local");
    if (!localId) return json(req, { error: "local requerido" }, 400);

    const db = admin();
    const pasarela = await pasarelaDelLocal(db, localId);
    if (pasarela.nombre !== nombre) return json(req, { error: "pasarela distinta" }, 400);

    const evento = await pasarela.validarWebhook(req);
    // Firma inválida o evento que no es de pagos: 200 para que no reintente, pero sin hacer nada.
    if (!evento) return json(req, { ok: true, ignorado: true });

    // Deduplicar: si ya lo procesamos, listo.
    const { data: previo } = await db.from("eventos_webhook").select("procesado").eq("id", evento.id)
      .maybeSingle();
    if (previo?.procesado) return json(req, { ok: true, repetido: true });
    if (!previo) {
      await db.from("eventos_webhook").insert({ id: evento.id, pasarela: nombre, payload: evento.crudo });
    }

    // Nunca confiar en el cuerpo del webhook: consultar el cobro a la pasarela.
    const cobro = await pasarela.consultar(evento.externoId);
    if (!cobro.pedidoId) return json(req, { ok: true, sin_pedido: true });

    const { data: pago } = await db.from("pagos").select("metodo").eq("externo_id", cobro.externoId)
      .maybeSingle();
    const crudo = cobro.crudo as Record<string, unknown>;
    const metodo = pago?.metodo ??
      (String(crudo?.payment_method_id ?? crudo?.source_id ?? "").includes("yape") ? "yape" : "tarjeta");

    if (cobro.estado === "aprobado") {
      const { error } = await db.rpc("confirmar_pago", {
        p_pedido: cobro.pedidoId,
        p_pasarela: nombre,
        p_externo: cobro.externoId,
        p_metodo: metodo,
        p_monto: cobro.montoCent,
        p_fee: cobro.feeCent ?? null,
        p_split: cobro.comisionSeparada,
        p_respuesta: { id: crudo?.id, status: crudo?.status ?? crudo?.outcome },
      });
      if (error) throw error;
    } else if (cobro.estado === "reembolsado") {
      await db.rpc("reembolsar_pedido", { p_pedido: cobro.pedidoId });
    } else if (cobro.estado === "rechazado") {
      await db.rpc("registrar_rechazo", {
        p_pedido: cobro.pedidoId,
        p_pasarela: nombre,
        p_externo: cobro.externoId,
        p_metodo: metodo,
        p_monto: cobro.montoCent,
      });
    }

    await db.from("eventos_webhook").update({ procesado: true }).eq("id", evento.id);
    return json(req, { ok: true });
  });
}

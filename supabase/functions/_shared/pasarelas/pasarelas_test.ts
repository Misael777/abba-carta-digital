import { assert, assertEquals, assertRejects } from "@std/assert";
import { Culqi } from "./culqi.ts";
import { hmacHex, MercadoPago } from "./mercadopago.ts";
import { type CrearCobroInput, ErrorPasarela } from "./pasarela.ts";

type Llamada = { url: string; init: RequestInit };

/** fetch falso que registra llamadas y responde lo indicado. */
function falso(respuestas: { status: number; body: unknown }[]) {
  const llamadas: Llamada[] = [];
  const f = (url: string | URL | Request, init: RequestInit = {}) => {
    llamadas.push({ url: String(url), init });
    const r = respuestas.shift() ?? { status: 500, body: {} };
    return Promise.resolve(new Response(JSON.stringify(r.body), { status: r.status }));
  };
  return { f: f as typeof fetch, llamadas };
}

const base: CrearCobroInput = {
  pedidoId: "ped-1",
  totalCent: 3900,
  comisionCent: 60,
  token: "tok_123",
  metodo: "yape",
  email: "cliente@ejemplo.pe",
  descripcion: "Abba · Pedido A-123",
};

// ---------- Mercado Pago ----------

Deno.test("MP: cobro Yape envía soles, application_fee e idempotencia", async () => {
  const { f, llamadas } = falso([{
    status: 201,
    body: {
      id: 999,
      status: "approved",
      transaction_amount: 39,
      fee_details: [{ type: "mercadopago_fee", amount: 1.6 }, { type: "application_fee", amount: 0.6 }],
    },
  }]);
  const mp = new MercadoPago({ accessToken: "APP_USR-abba", webhookSecret: "s", fetch: f });
  const c = await mp.crearCobro(base);

  assertEquals(c.estado, "aprobado");
  assertEquals(c.montoCent, 3900);
  assertEquals(c.feeCent, 160);
  assert(c.comisionSeparada);

  const body = JSON.parse(String(llamadas[0].init.body));
  assertEquals(body.transaction_amount, 39);
  assertEquals(body.application_fee, 0.6);
  assertEquals(body.payment_method_id, "yape");
  assertEquals(body.external_reference, "ped-1");
  const h = llamadas[0].init.headers as Record<string, string>;
  assertEquals(h["X-Idempotency-Key"], "pedido-ped-1");
  assertEquals(h.Authorization, "Bearer APP_USR-abba");
});

Deno.test("MP: sin split no envía application_fee", async () => {
  const { f, llamadas } = falso([{
    status: 201,
    body: { id: 1, status: "approved", transaction_amount: 39 },
  }]);
  const mp = new MercadoPago({ accessToken: "t", webhookSecret: "s", split: false, fetch: f });
  const c = await mp.crearCobro(base);
  assertEquals(JSON.parse(String(llamadas[0].init.body)).application_fee, undefined);
  assertEquals(c.comisionSeparada, false);
});

Deno.test("MP: tarjeta exige metodoPagoId", async () => {
  const mp = new MercadoPago({ accessToken: "t", webhookSecret: "s", fetch: falso([]).f });
  await assertRejects(() => mp.crearCobro({ ...base, metodo: "tarjeta" }), ErrorPasarela);
});

Deno.test("MP: rechazo con mensaje claro", async () => {
  const { f } = falso([{
    status: 201,
    body: {
      id: 2,
      status: "rejected",
      status_detail: "cc_rejected_insufficient_amount",
      transaction_amount: 39,
    },
  }]);
  const mp = new MercadoPago({ accessToken: "t", webhookSecret: "s", fetch: f });
  const c = await mp.crearCobro({ ...base, metodo: "tarjeta", metodoPagoId: "visa" });
  assertEquals(c.estado, "rechazado");
  assertEquals(c.mensaje, "Fondos insuficientes.");
});

Deno.test("MP: error HTTP lanza ErrorPasarela", async () => {
  const { f } = falso([{ status: 400, body: { message: "invalid token" } }]);
  const mp = new MercadoPago({ accessToken: "t", webhookSecret: "s", fetch: f });
  const e = await assertRejects(() => mp.crearCobro(base), ErrorPasarela);
  assertEquals(e.status, 400);
});

Deno.test("Validación: comisión no puede ser >= total ni negativa", async () => {
  const mp = new MercadoPago({ accessToken: "t", webhookSecret: "s", fetch: falso([]).f });
  await assertRejects(() => mp.crearCobro({ ...base, comisionCent: 3900 }), ErrorPasarela);
  await assertRejects(() => mp.crearCobro({ ...base, comisionCent: -1 }), ErrorPasarela);
  await assertRejects(() => mp.crearCobro({ ...base, totalCent: 10.5 }), ErrorPasarela);
});

async function webhookMp(firmaCon: string, dataId = "123456") {
  const ts = "1765400000";
  const v1 = await hmacHex(firmaCon, `id:${dataId};request-id:req-1;ts:${ts};`);
  return new Request(`https://x.supabase.co/functions/v1/webhook-mp?data.id=${dataId}&type=payment`, {
    method: "POST",
    headers: { "x-signature": `ts=${ts},v1=${v1}`, "x-request-id": "req-1" },
    body: JSON.stringify({ id: 777, type: "payment", data: { id: dataId } }),
  });
}

Deno.test("MP: webhook con firma válida", async () => {
  const mp = new MercadoPago({ accessToken: "t", webhookSecret: "secreto" });
  const ev = await mp.validarWebhook(await webhookMp("secreto"));
  assertEquals(ev?.externoId, "123456");
  assertEquals(ev?.id, "mp:777");
});

Deno.test("MP: webhook con firma falsa se rechaza", async () => {
  const mp = new MercadoPago({ accessToken: "t", webhookSecret: "secreto" });
  assertEquals(await mp.validarWebhook(await webhookMp("otro")), null);
});

// ---------- Culqi ----------

Deno.test("Culqi: cargo en céntimos y PEN, sin split", async () => {
  const { f, llamadas } = falso([{
    status: 201,
    body: { id: "chr_1", object: "charge", amount: 3900, total_fee: 150, outcome: { type: "venta_exitosa" } },
  }]);
  const q = new Culqi({ llaveSecreta: "sk_test_abba", claveWebhook: "k", fetch: f });
  const c = await q.crearCobro(base);
  assertEquals(c.estado, "aprobado");
  assertEquals(c.feeCent, 150);
  assertEquals(c.comisionSeparada, false);
  assertEquals(q.soportaSplit, false);
  const body = JSON.parse(String(llamadas[0].init.body));
  assertEquals(body.amount, 3900);
  assertEquals(body.currency_code, "PEN");
  assertEquals(body.source_id, "tok_123");
  assert(llamadas[0].url.endsWith("/v2/charges"));
});

Deno.test("Culqi: 402 se traduce en rechazo con mensaje", async () => {
  const { f } = falso([{
    status: 402,
    body: {
      object: "error",
      type: "card_error",
      user_message: "Tu tarjeta no tiene fondos.",
      charge_id: "chr_x",
    },
  }]);
  const q = new Culqi({ llaveSecreta: "sk", claveWebhook: "k", fetch: f });
  const c = await q.crearCobro(base);
  assertEquals(c.estado, "rechazado");
  assertEquals(c.mensaje, "Tu tarjeta no tiene fondos.");
});

Deno.test("Culqi: webhook exige clave y evento de cargo", async () => {
  const q = new Culqi({ llaveSecreta: "sk", claveWebhook: "clave-ok" });
  const evt = {
    object: "event",
    id: "evt_1",
    type: "charge.creation.succeeded",
    data: JSON.stringify({ id: "chr_1" }),
  };
  const ok = await q.validarWebhook(
    new Request("https://x/webhook-culqi?clave=clave-ok", { method: "POST", body: JSON.stringify(evt) }),
  );
  assertEquals(ok?.externoId, "chr_1");
  const mal = await q.validarWebhook(
    new Request("https://x/webhook-culqi?clave=otra", { method: "POST", body: JSON.stringify(evt) }),
  );
  assertEquals(mal, null);
});

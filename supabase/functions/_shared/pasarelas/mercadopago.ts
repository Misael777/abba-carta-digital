// Adaptador de Mercado Pago (Checkout API + marketplace).
// Formato de la API según la documentación pública de MP; confirmar en el spike ABBA-05.
import {
  aCent,
  aSoles,
  type Cobro,
  type CrearCobroInput,
  ErrorPasarela,
  type EstadoCobro,
  type EventoPago,
  type Fetch,
  type Pasarela,
  validarInput,
} from "./pasarela.ts";

export interface OpcionesMercadoPago {
  /** Token OAuth de la cuenta de Abba (el vendedor). */
  accessToken: string;
  /** Clave secreta de webhooks configurada en nuestra app de MP. */
  webhookSecret: string;
  /** Activar cuando se confirme que el split funciona en Perú con Yape. */
  split?: boolean;
  fetch?: Fetch;
  baseUrl?: string;
}

const ESTADOS: Record<string, EstadoCobro> = {
  approved: "aprobado",
  authorized: "pendiente",
  in_process: "pendiente",
  pending: "pendiente",
  in_mediation: "pendiente",
  rejected: "rechazado",
  cancelled: "rechazado",
  refunded: "reembolsado",
  charged_back: "reembolsado",
};

const MENSAJES: Record<string, string> = {
  cc_rejected_insufficient_amount: "Fondos insuficientes.",
  cc_rejected_bad_filled_security_code: "Revisa el código de seguridad.",
  cc_rejected_bad_filled_date: "Revisa la fecha de vencimiento.",
  cc_rejected_call_for_authorize: "Tu banco necesita que autorices el pago.",
};

export class MercadoPago implements Pasarela {
  readonly nombre = "mercadopago" as const;
  readonly soportaSplit: boolean;
  private readonly f: Fetch;
  private readonly base: string;

  constructor(private readonly o: OpcionesMercadoPago) {
    this.soportaSplit = o.split ?? true;
    this.f = o.fetch ?? fetch;
    this.base = o.baseUrl ?? "https://api.mercadopago.com";
  }

  private async api(path: string, init: RequestInit & { idem?: string } = {}) {
    const headers: Record<string, string> = {
      Authorization: `Bearer ${this.o.accessToken}`,
      "Content-Type": "application/json",
    };
    if (init.idem) headers["X-Idempotency-Key"] = init.idem;
    const res = await this.f(`${this.base}${path}`, { ...init, headers });
    const body = await res.json().catch(() => ({}));
    if (!res.ok) {
      throw new ErrorPasarela(body?.message ?? `Mercado Pago respondió ${res.status}`, res.status, body);
    }
    return body;
  }

  private mapear(p: Record<string, unknown>): Cobro {
    const fees = (p.fee_details as { type: string; amount: number }[] | undefined) ?? [];
    const feeMp = fees.filter((f) => f.type === "mercadopago_fee").reduce((s, f) => s + f.amount, 0);
    const estado = ESTADOS[String(p.status)] ?? "pendiente";
    return {
      externoId: String(p.id),
      pedidoId: p.external_reference ? String(p.external_reference) : undefined,
      estado,
      montoCent: aCent(Number(p.transaction_amount ?? 0)),
      feeCent: fees.length ? aCent(feeMp) : undefined,
      comisionSeparada:
        Number(p.application_fee ?? fees.find((f) => f.type === "application_fee")?.amount ?? 0) > 0,
      mensaje: estado === "rechazado"
        ? MENSAJES[String(p.status_detail)] ?? "El pago fue rechazado. Prueba con otro medio."
        : undefined,
      crudo: p,
    };
  }

  async crearCobro(i: CrearCobroInput): Promise<Cobro> {
    validarInput(i);
    const metodo = i.metodo === "yape" ? "yape" : i.metodoPagoId;
    if (!metodo) throw new ErrorPasarela("Falta el tipo de tarjeta", 400);
    const body: Record<string, unknown> = {
      transaction_amount: aSoles(i.totalCent),
      token: i.token,
      description: i.descripcion.slice(0, 120),
      installments: 1,
      payment_method_id: metodo,
      payer: { email: i.email },
      external_reference: i.pedidoId,
    };
    if (this.soportaSplit && i.comisionCent > 0) {
      body.application_fee = aSoles(i.comisionCent);
    }
    const p = await this.api("/v1/payments", {
      method: "POST",
      body: JSON.stringify(body),
      idem: `pedido-${i.pedidoId}`,
    });
    return this.mapear(p);
  }

  async consultar(externoId: string): Promise<Cobro> {
    return this.mapear(await this.api(`/v1/payments/${encodeURIComponent(externoId)}`));
  }

  async reembolsar(externoId: string, montoCent?: number): Promise<void> {
    await this.api(`/v1/payments/${encodeURIComponent(externoId)}/refunds`, {
      method: "POST",
      body: JSON.stringify(montoCent ? { amount: aSoles(montoCent) } : {}),
      idem: `reembolso-${externoId}-${montoCent ?? "total"}`,
    });
  }

  /**
   * Valida `x-signature` (ts=...,v1=...) con HMAC-SHA256 sobre
   * `id:<data.id>;request-id:<x-request-id>;ts:<ts>;`.
   */
  async validarWebhook(req: Request): Promise<EventoPago | null> {
    const url = new URL(req.url);
    const firma = req.headers.get("x-signature") ?? "";
    const requestId = req.headers.get("x-request-id") ?? "";
    const partes = Object.fromEntries(
      firma.split(",").map((p) => p.trim().split("=", 2) as [string, string]),
    );
    const body = await req.json().catch(() => ({}));
    const dataId = String(url.searchParams.get("data.id") ?? body?.data?.id ?? "").toLowerCase();
    const tipo = String(url.searchParams.get("type") ?? body?.type ?? "");
    if (!partes.ts || !partes.v1 || !dataId) return null;

    const manifiesto = `id:${dataId};request-id:${requestId};ts:${partes.ts};`;
    const esperado = await hmacHex(this.o.webhookSecret, manifiesto);
    if (!igualSeguro(esperado, partes.v1)) return null;
    if (tipo !== "payment") return null;

    return { id: `mp:${body?.id ?? `${dataId}:${partes.ts}`}`, externoId: dataId, tipo, crudo: body };
  }
}

export async function hmacHex(secreto: string, msg: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secreto),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(msg));
  return [...new Uint8Array(sig)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function igualSeguro(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let r = 0;
  for (let i = 0; i < a.length; i++) r |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return r === 0;
}

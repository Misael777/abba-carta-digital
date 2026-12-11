// Adaptador de Culqi (API v2 de cargos).
// Formato de la API según la documentación pública de Culqi; confirmar en el spike ABBA-05.
// Split: no hay documentación pública → soportaSplit = false (Plan B) hasta que Culqi lo confirme.
import {
  type Cobro,
  type CrearCobroInput,
  ErrorPasarela,
  type EventoPago,
  type Fetch,
  type Pasarela,
  validarInput,
} from "./pasarela.ts";

export interface OpcionesCulqi {
  /** Llave secreta (sk_...) de la cuenta de Abba. */
  llaveSecreta: string;
  /** Clave que agregamos a la URL del webhook (?clave=...) para rechazar llamadas ajenas. */
  claveWebhook: string;
  fetch?: Fetch;
  baseUrl?: string;
}

export class Culqi implements Pasarela {
  readonly nombre = "culqi" as const;
  readonly soportaSplit = false;
  private readonly f: Fetch;
  private readonly base: string;

  constructor(private readonly o: OpcionesCulqi) {
    this.f = o.fetch ?? fetch;
    this.base = o.baseUrl ?? "https://api.culqi.com";
  }

  private async api(path: string, init: RequestInit = {}) {
    const res = await this.f(`${this.base}${path}`, {
      ...init,
      headers: {
        Authorization: `Bearer ${this.o.llaveSecreta}`,
        "Content-Type": "application/json",
      },
    });
    const body = await res.json().catch(() => ({}));
    return { res, body };
  }

  private mapear(c: Record<string, unknown>): Cobro {
    const outcome = (c.outcome ?? {}) as { type?: string; user_message?: string };
    const monto = Number(c.amount ?? 0);
    const reembolsado = Number(c.amount_refunded ?? 0);
    const estado = reembolsado > 0 && reembolsado >= monto
      ? "reembolsado"
      : outcome.type === "venta_exitosa"
      ? "aprobado"
      : "rechazado";
    return {
      externoId: String(c.id),
      pedidoId: (c.metadata as { pedido_id?: string } | undefined)?.pedido_id,
      estado,
      montoCent: monto,
      feeCent: typeof c.total_fee === "number" ? c.total_fee : undefined,
      comisionSeparada: false,
      mensaje: estado === "rechazado" ? outcome.user_message ?? "El pago fue rechazado." : undefined,
      crudo: c,
    };
  }

  async crearCobro(i: CrearCobroInput): Promise<Cobro> {
    validarInput(i);
    const { res, body } = await this.api("/v2/charges", {
      method: "POST",
      body: JSON.stringify({
        amount: i.totalCent,
        currency_code: "PEN",
        email: i.email,
        source_id: i.token,
        description: i.descripcion.slice(0, 80),
        metadata: { pedido_id: i.pedidoId },
      }),
    });
    if (res.ok) return this.mapear(body);
    // Culqi responde 402 con object "error" cuando el banco/billetera rechaza
    if (body?.object === "error" && res.status === 402) {
      return {
        externoId: String(body.charge_id ?? `rechazo-${i.pedidoId}-${Date.now()}`),
        estado: "rechazado",
        montoCent: i.totalCent,
        comisionSeparada: false,
        mensaje: body.user_message ?? "El pago fue rechazado.",
        crudo: body,
      };
    }
    throw new ErrorPasarela(body?.merchant_message ?? `Culqi respondió ${res.status}`, res.status, body);
  }

  async consultar(externoId: string): Promise<Cobro> {
    const { res, body } = await this.api(`/v2/charges/${encodeURIComponent(externoId)}`);
    if (!res.ok) throw new ErrorPasarela(body?.merchant_message ?? "Cargo no encontrado", res.status, body);
    return this.mapear(body);
  }

  async reembolsar(externoId: string, montoCent?: number): Promise<void> {
    const monto = montoCent ?? (await this.consultar(externoId)).montoCent;
    const { res, body } = await this.api("/v2/refunds", {
      method: "POST",
      body: JSON.stringify({ amount: monto, charge_id: externoId, reason: "solicitud_comprador" }),
    });
    if (!res.ok) throw new ErrorPasarela(body?.merchant_message ?? "No se pudo reembolsar", res.status, body);
  }

  async validarWebhook(req: Request): Promise<EventoPago | null> {
    const clave = new URL(req.url).searchParams.get("clave");
    if (!clave || clave !== this.o.claveWebhook) return null;
    const evt = await req.json().catch(() => null);
    if (!evt || evt.object !== "event" || !String(evt.type ?? "").startsWith("charge.")) return null;
    const data = typeof evt.data === "string" ? JSON.parse(evt.data) : evt.data;
    if (!data?.id) return null;
    return { id: `culqi:${evt.id}`, externoId: String(data.id), tipo: String(evt.type), crudo: evt };
  }
}

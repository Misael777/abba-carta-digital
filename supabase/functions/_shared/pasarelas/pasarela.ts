// Interfaz común de pasarelas de pago (ver docs/tecnico/04_pagos.md).
// Todos los montos en CÉNTIMOS (enteros).

export type MetodoPago = "yape" | "tarjeta";
export type EstadoCobro = "aprobado" | "rechazado" | "pendiente" | "reembolsado";
export type NombrePasarela = "mercadopago" | "culqi";

export interface CrearCobroInput {
  pedidoId: string;
  totalCent: number;
  /** Nuestra comisión (productos × S/ 0.20). Se separa solo si la pasarela soporta split. */
  comisionCent: number;
  /** Token generado en el dispositivo por el SDK de la pasarela. */
  token: string;
  metodo: MetodoPago;
  /** Para tarjeta en Mercado Pago: "visa", "master", ... (lo da el SDK). */
  metodoPagoId?: string;
  email: string;
  descripcion: string;
}

export interface Cobro {
  externoId: string;
  /** Id de nuestro pedido (external_reference / metadata). */
  pedidoId?: string;
  estado: EstadoCobro;
  montoCent: number;
  /** Comisión cobrada por la pasarela, si la informa. */
  feeCent?: number;
  /** true si nuestra comisión quedó separada en este cobro. */
  comisionSeparada: boolean;
  /** Mensaje para mostrar al cliente cuando es rechazado. */
  mensaje?: string;
  crudo: unknown;
}

export interface EventoPago {
  /** Id único del evento (para deduplicar). */
  id: string;
  /** Id del cobro en la pasarela; siempre se vuelve a consultar con `consultar`. */
  externoId: string;
  tipo: string;
  crudo: unknown;
}

export interface Pasarela {
  readonly nombre: NombrePasarela;
  readonly soportaSplit: boolean;
  crearCobro(input: CrearCobroInput): Promise<Cobro>;
  consultar(externoId: string): Promise<Cobro>;
  reembolsar(externoId: string, montoCent?: number): Promise<void>;
  /** Devuelve null si la notificación no es auténtica o no es de pagos. */
  validarWebhook(req: Request): Promise<EventoPago | null>;
}

export class ErrorPasarela extends Error {
  constructor(
    message: string,
    readonly status: number,
    readonly crudo?: unknown,
  ) {
    super(message);
    this.name = "ErrorPasarela";
  }
}

export type Fetch = typeof fetch;

/** Céntimos → soles con 2 decimales exactos (1250 → 12.5). */
export const aSoles = (cent: number) => Math.round(cent) / 100;
/** Soles → céntimos (12.5 → 1250). */
export const aCent = (soles: number) => Math.round(soles * 100);

export function validarInput(i: CrearCobroInput) {
  if (!Number.isInteger(i.totalCent) || i.totalCent <= 0) {
    throw new ErrorPasarela("Total inválido", 400);
  }
  if (!Number.isInteger(i.comisionCent) || i.comisionCent < 0 || i.comisionCent >= i.totalCent) {
    throw new ErrorPasarela("Comisión inválida", 400);
  }
  if (!i.token) throw new ErrorPasarela("Falta el token de pago", 400);
}

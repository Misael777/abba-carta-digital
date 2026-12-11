import { Culqi } from "./culqi.ts";
import { MercadoPago } from "./mercadopago.ts";
import type { NombrePasarela, Pasarela } from "./pasarela.ts";

export * from "./pasarela.ts";
export { Culqi } from "./culqi.ts";
export { MercadoPago } from "./mercadopago.ts";

export interface CredencialesLocal {
  pasarela: NombrePasarela;
  /** MP: access token OAuth de Abba. Culqi: llave secreta sk_... */
  secreto: string;
}

/** Devuelve la pasarela configurada para el local (`locales.pasarela`). */
export function obtenerPasarela(c: CredencialesLocal, env = Deno.env): Pasarela {
  switch (c.pasarela) {
    case "mercadopago":
      return new MercadoPago({
        accessToken: tokenMp(c.secreto),
        webhookSecret: requerido(env, "MP_WEBHOOK_SECRET"),
        split: env.get("MP_SPLIT") !== "false",
      });
    case "culqi":
      return new Culqi({
        llaveSecreta: c.secreto,
        claveWebhook: requerido(env, "CULQI_WEBHOOK_CLAVE"),
      });
  }
}

/** El secreto de MP se guarda como JSON {access_token, refresh_token, expira}. */
function tokenMp(secreto: string): string {
  if (!secreto.trim().startsWith("{")) return secreto;
  return (JSON.parse(secreto) as { access_token: string }).access_token;
}

function requerido(env: typeof Deno.env, k: string): string {
  const v = env.get(k);
  if (!v) throw new Error(`Falta la variable de entorno ${k}`);
  return v;
}

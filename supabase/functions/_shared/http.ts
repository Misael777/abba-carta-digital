// Utilidades HTTP comunes de las Edge Functions.

const ORIGENES = (Deno.env.get("ORIGENES_PERMITIDOS") ?? "*").split(",").map((s) => s.trim());

export function cors(req: Request): Record<string, string> {
  const origen = req.headers.get("origin") ?? "";
  const permitido = ORIGENES.includes("*") ? "*" : ORIGENES.includes(origen) ? origen : ORIGENES[0];
  return {
    "Access-Control-Allow-Origin": permitido,
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
    "Vary": "Origin",
  };
}

export function json(req: Request, body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors(req), "Content-Type": "application/json" },
  });
}

/** Error que se muestra al cliente con su código HTTP. */
export class ErrorHttp extends Error {
  constructor(readonly status: number, message: string) {
    super(message);
  }
}

/** Envuelve un handler: CORS, OPTIONS y errores uniformes (sin filtrar detalles internos). */
export function servir(handler: (req: Request) => Promise<Response>) {
  return async (req: Request): Promise<Response> => {
    if (req.method === "OPTIONS") return new Response("ok", { headers: cors(req) });
    try {
      return await handler(req);
    } catch (e) {
      if (e instanceof ErrorHttp) return json(req, { error: e.message }, e.status);
      // Errores de Postgres lanzados con raise exception (validaciones de negocio)
      const pg = e as { code?: string; message?: string };
      if (pg?.code === "22023" || pg?.code === "P0001") {
        return json(req, { error: pg.message }, 400);
      }
      console.error("Error no controlado:", e);
      return json(req, { error: "Ocurrió un error. Intenta de nuevo." }, 500);
    }
  };
}

export async function cuerpo<T>(req: Request): Promise<T> {
  try {
    return await req.json() as T;
  } catch {
    throw new ErrorHttp(400, "Cuerpo inválido");
  }
}

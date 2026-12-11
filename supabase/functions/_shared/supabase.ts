import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import { ErrorHttp } from "./http.ts";
import { type CredencialesLocal, obtenerPasarela, type Pasarela } from "./pasarelas/index.ts";

/** Cliente con service_role: salta RLS. Usar solo en el servidor. */
export function admin(): SupabaseClient {
  return createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false } },
  );
}

/** Usuario autenticado de la petición (token de la app). */
export async function usuario(req: Request, db = admin()) {
  const jwt = (req.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!jwt) throw new ErrorHttp(401, "Inicia sesión");
  const { data, error } = await db.auth.getUser(jwt);
  if (error || !data.user) throw new ErrorHttp(401, "Sesión no válida");
  return data.user;
}

/** Perfil (rol y local) del usuario. */
export async function perfil(db: SupabaseClient, id: string) {
  const { data } = await db.from("perfiles").select("rol, local_id").eq("id", id).single();
  return data as { rol: "cliente" | "barra" | "admin" | "plataforma"; local_id: string | null } | null;
}

export async function exigirAdmin(req: Request, db = admin()) {
  const u = await usuario(req, db);
  const p = await perfil(db, u.id);
  if (!p || (p.rol !== "admin" && p.rol !== "plataforma") || (p.rol === "admin" && !p.local_id)) {
    throw new ErrorHttp(403, "Solo el administrador puede hacer esto");
  }
  return { usuario: u, perfil: p };
}

/** Pasarela configurada para el local, con sus credenciales del Vault. */
export async function pasarelaDelLocal(db: SupabaseClient, localId: string): Promise<Pasarela> {
  const { data: local } = await db.from("locales").select("pasarela").eq("id", localId).single();
  const { data: secreto } = await db.rpc("secreto_pasarela", { p_local: localId });
  if (!local?.pasarela || !secreto) {
    throw new ErrorHttp(503, "Los pagos aún no están configurados para este local");
  }
  return obtenerPasarela({ pasarela: local.pasarela, secreto } as CredencialesLocal);
}

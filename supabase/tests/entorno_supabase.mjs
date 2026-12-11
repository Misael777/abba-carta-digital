// Crea un Postgres en memoria (PGlite) que imita lo mínimo de Supabase
// (roles, esquema auth, auth.uid(), publicación realtime) y aplica
// las migraciones + la carta. Sirve para probar sin Docker ni nube.
import { PGlite } from "@electric-sql/pglite";
import { readdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const raiz = join(dirname(fileURLToPath(import.meta.url)), "..");

const SIMULACION_SUPABASE = `
  create role anon nologin;
  create role authenticated nologin;
  create role service_role nologin bypassrls;

  create schema auth;
  create table auth.users (id uuid primary key default gen_random_uuid(), email text);
  create function auth.uid() returns uuid language sql stable as $$
    select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
  $$;
  grant usage on schema auth to anon, authenticated, service_role;
  grant execute on function auth.uid() to anon, authenticated, service_role;

  create publication supabase_realtime;

  -- Supabase da estos permisos por defecto en el esquema public
  grant usage on schema public to anon, authenticated, service_role;
  alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
  alter default privileges in schema public grant all on functions to anon, authenticated, service_role;
  alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;
`;

export async function crearBase({ conSeed = true } = {}) {
  const db = new PGlite();
  await db.exec(SIMULACION_SUPABASE);
  const dir = join(raiz, "migrations");
  for (const f of readdirSync(dir).filter((x) => x.endsWith(".sql")).sort()) {
    try {
      await db.exec(readFileSync(join(dir, f), "utf8"));
    } catch (e) {
      throw new Error(`Falló la migración ${f}: ${e.message}`);
    }
  }
  if (conSeed) await db.exec(readFileSync(join(raiz, "seed.sql"), "utf8"));
  return db;
}

/** Ejecuta `fn` como un usuario (rol authenticated) o como anónimo (anon). */
export async function como(db, usuarioId, fn) {
  return db.transaction(async (tx) => {
    if (usuarioId) {
      await tx.exec(`set local role authenticated`);
      await tx.query(`select set_config('request.jwt.claim.sub', $1, true)`, [usuarioId]);
    } else {
      await tx.exec(`set local role anon`);
    }
    return fn(tx);
  });
}

export async function crearUsuario(db, { rol = "cliente", localId = null } = {}) {
  const { rows } = await db.query(`insert into auth.users default values returning id`);
  const id = rows[0].id;
  if (rol !== "cliente" || localId) {
    await db.query(`update public.perfiles set rol = $1, local_id = $2 where id = $3`, [rol, localId, id]);
  }
  return id;
}

export const ABBA = "00000000-0000-0000-0000-00000000abba";

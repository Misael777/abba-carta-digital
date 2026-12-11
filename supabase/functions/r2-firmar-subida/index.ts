// ABBA-13 · URL firmada (5 min) para que el panel suba una foto directo a Cloudflare R2.
// POST { tipo: "image/webp" | "image/jpeg" | "image/png" } → { url, clave, publica }
import { AwsClient } from "aws4fetch";
import { cuerpo, ErrorHttp, json, servir } from "../_shared/http.ts";
import { admin, exigirAdmin } from "../_shared/supabase.ts";

const EXT: Record<string, string> = { "image/webp": "webp", "image/jpeg": "jpg", "image/png": "png" };

Deno.serve(servir(async (req) => {
  if (req.method !== "POST") throw new ErrorHttp(405, "Método no permitido");
  await exigirAdmin(req, admin());
  const { tipo } = await cuerpo<{ tipo: string }>(req);
  const ext = EXT[tipo];
  if (!ext) throw new ErrorHttp(400, "Formato de imagen no permitido");

  const cuenta = Deno.env.get("R2_ACCOUNT_ID")!;
  const bucket = Deno.env.get("R2_BUCKET") ?? "abba-img";
  const r2 = new AwsClient({
    accessKeyId: Deno.env.get("R2_ACCESS_KEY_ID")!,
    secretAccessKey: Deno.env.get("R2_SECRET_ACCESS_KEY")!,
    service: "s3",
    region: "auto",
  });

  // Nombre único: la foto nueva nunca pisa la caché de la anterior.
  const clave = `carta/${crypto.randomUUID()}.${ext}`;
  const url = new URL(`https://${cuenta}.r2.cloudflarestorage.com/${bucket}/${clave}`);
  url.searchParams.set("X-Amz-Expires", "300");
  const firmado = await r2.sign(new Request(url, { method: "PUT", headers: { "Content-Type": tipo } }), {
    aws: { signQuery: true },
  });
  const publica = `${(Deno.env.get("R2_PUBLIC_URL") ?? "").replace(/\/$/, "")}/${clave}`;
  return json(req, { url: firmado.url, clave, publica });
}));

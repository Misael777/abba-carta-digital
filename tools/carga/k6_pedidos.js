// Prueba de carga (ABBA-60) — SOLO contra el ambiente de pruebas (staging/dev).
//
//   k6 run -e SUPABASE_URL=https://xxxx.supabase.co \
//          -e SUPABASE_KEY=sb_publishable_... \
//          -e LOCAL_ID=00000000-0000-0000-0000-00000000abba \
//          tools/carga/k6_pedidos.js
//
// Simula una hora punta de Abba: mucha gente mirando la carta y un grupo
// creando pedidos (sin pagar: no toca las pasarelas). Los pedidos quedan en
// "pago_pendiente" y el cron los expira solos.
//
// Antes de correrla: en Supabase → Authentication → Rate limits, sube
// temporalmente "anonymous sign-ins per hour" (por defecto 30 por IP), porque
// cada usuario virtual que pide inicia una sesión de invitado.
import http from "k6/http";
import { check, fail, sleep } from "k6";

const URL = __ENV.SUPABASE_URL;
const KEY = __ENV.SUPABASE_KEY;
const LOCAL = __ENV.LOCAL_ID || "00000000-0000-0000-0000-00000000abba";
const PRODUCTO = __ENV.PRODUCTO || "c1"; // Espresso: sin opciones obligatorias
if (!URL || !KEY) fail("Faltan SUPABASE_URL y SUPABASE_KEY");

const base = { apikey: KEY, "Content-Type": "application/json" };

export const options = {
  scenarios: {
    // 0 → 150 personas mirando la carta (cada una recarga cada 3–6 s).
    mirar_carta: {
      executor: "ramping-vus",
      exec: "mirarCarta",
      stages: [
        { duration: "1m", target: 50 },
        { duration: "3m", target: 150 },
        { duration: "1m", target: 0 },
      ],
    },
    // 40 clientes que piden; cada uno hace hasta 8 pedidos (el límite del
    // servidor es 10 por hora por cliente).
    pedir: {
      executor: "per-vu-iterations",
      exec: "pedir",
      vus: 40,
      iterations: 8,
      startTime: "30s",
      maxDuration: "5m",
    },
  },
  thresholds: {
    "http_req_failed{escenario:carta}": ["rate<0.01"],
    "http_req_duration{escenario:carta}": ["p(95)<800"],
    "http_req_failed{escenario:pedido}": ["rate<0.01"],
    "http_req_duration{escenario:pedido}": ["p(95)<1500"],
    checks: ["rate>0.99"],
  },
};

export function mirarCarta() {
  const tags = { escenario: "carta" };
  const h = { headers: { ...base, Authorization: `Bearer ${KEY}` }, tags };
  const r1 = http.get(`${URL}/rest/v1/locales?id=eq.${LOCAL}&select=*`, h);
  const r2 = http.get(
    `${URL}/rest/v1/categorias?local_id=eq.${LOCAL}&select=*&order=orden`,
    h,
  );
  const r3 = http.get(
    `${URL}/rest/v1/productos?local_id=eq.${LOCAL}&activo=eq.true` +
      `&select=*,grupos_opcion(*,opciones(*))&order=orden`,
    h,
  );
  check(r1, { "local 200": (r) => r.status === 200 });
  check(r2, { "categorías 200": (r) => r.status === 200 });
  check(r3, { "productos 200": (r) => r.status === 200 && r.json().length > 0 });
  sleep(3 + Math.random() * 3);
}

let token = null; // una sesión de invitado por usuario virtual

export function pedir() {
  const tags = { escenario: "pedido" };
  if (!token) {
    const s = http.post(`${URL}/auth/v1/signup`, JSON.stringify({ data: {} }), {
      headers: base,
      tags,
    });
    if (!check(s, { "sesión invitado": (r) => r.status === 200 })) {
      sleep(5);
      return;
    }
    token = s.json("access_token");
  }

  const llevar = Math.random() < 0.3;
  const r = http.post(
    `${URL}/rest/v1/rpc/crear_pedido`,
    JSON.stringify({
      p_local: LOCAL,
      p_modalidad: llevar ? "llevar" : "mesa",
      p_mesa: llevar ? null : 1 + Math.floor(Math.random() * 12),
      p_items: [{ producto: PRODUCTO, cantidad: 1 + Math.floor(Math.random() * 3), opciones: {} }],
      p_clave: crypto.randomUUID(),
    }),
    { headers: { ...base, Authorization: `Bearer ${token}` }, tags },
  );
  check(r, {
    "pedido creado": (x) => x.status === 200 && !!x.json("codigo"),
  });
  if (r.status !== 200) console.warn(`crear_pedido ${r.status}: ${r.body}`);
  sleep(10 + Math.random() * 20);
}

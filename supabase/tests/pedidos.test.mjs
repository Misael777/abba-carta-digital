import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { before, describe, test } from "node:test";
import { ABBA, como, crearBase, crearUsuario } from "./entorno_supabase.mjs";

let db, cliente, otro, barra, admin;

const SIEMPRE = JSON.stringify(Object.fromEntries(
  ["lun", "mar", "mie", "jue", "vie", "sab", "dom"].map((d) => [d, ["00:00", "23:59"]]),
));

/** crear_pedido como un cliente. */
function pedir(usuario, { items, modalidad = "mesa", mesa = 4, clave = randomUUID(), ...extra }) {
  return como(db, usuario, async (tx) => {
    const r = await tx.query(
      `select public.crear_pedido(
         p_local => $1, p_modalidad => $2, p_items => $3::jsonb, p_clave => $4, p_mesa => $5,
         p_notas => $6, p_comprobante => $7, p_ruc => $8) as r`,
      [ABBA, modalidad, JSON.stringify(items), clave, mesa, extra.notas ?? null,
        extra.comprobante ?? "boleta", extra.ruc ?? null],
    );
    return r.rows[0].r;
  });
}

async function comoServidor(sql, params) {
  return db.transaction(async (tx) => {
    await tx.exec(`set local role service_role`);
    return tx.query(sql, params);
  });
}

const latteAvena = { producto: "c4", cantidad: 2, opciones: { leche: ["deslac"], size: ["big"] } };
const frappeNutella = { producto: "z1", cantidad: 1, opciones: { sabor: ["nutella"] } };

before(async () => {
  db = await crearBase();
  await db.query(`update public.locales set horario = $1::jsonb where id = $2`, [SIEMPRE, ABBA]);
  cliente = await crearUsuario(db);
  otro = await crearUsuario(db);
  barra = await crearUsuario(db, { rol: "barra", localId: ABBA });
  admin = await crearUsuario(db, { rol: "admin", localId: ABBA });
});

describe("crear_pedido", () => {
  test("calcula precios en el servidor: 2 latte agrandados + frappé Nutella", async () => {
    const r = await pedir(cliente, { items: [latteAvena, frappeNutella] });
    // latte 10 + agrandado 2 = 12 × 2 = 24; frappé 17 + nutella 2 = 19 → 43
    assert.equal(r.total_cent, 4300);
    assert.match(r.codigo, /^A-\d+$/);
    const p = await db.query(`select estado, productos_cant, empaque_cent from public.pedidos where id = $1`, [r.id]);
    assert.deepEqual(p.rows[0], { estado: "pago_pendiente", productos_cant: 3, empaque_cent: 0 });
    const items = await db.query(`select nombre, unit_cent, opciones from public.pedido_items where pedido_id = $1 order by nombre`, [r.id]);
    assert.equal(items.rows.length, 2);
    assert.equal(items.rows[1].unit_cent, 1200);
    assert.ok(items.rows[1].opciones.some((o) => o.opcion === "Agrándalo" && o.extra_cent === 200));
  });

  test("para llevar suma empaque", async () => {
    const r = await pedir(cliente, { items: [{ producto: "c1", cantidad: 1 }], modalidad: "llevar", mesa: null });
    assert.equal(r.total_cent, 800);
  });

  test("los códigos son correlativos", async () => {
    const a = await pedir(cliente, { items: [{ producto: "c1", cantidad: 1 }] });
    const b = await pedir(cliente, { items: [{ producto: "c1", cantidad: 1 }] });
    assert.equal(Number(b.codigo.slice(2)), Number(a.codigo.slice(2)) + 1);
  });

  test("es idempotente: la misma clave devuelve el mismo pedido", async () => {
    const clave = randomUUID();
    const a = await pedir(cliente, { items: [{ producto: "c2", cantidad: 1 }], clave });
    const b = await pedir(cliente, { items: [{ producto: "c2", cantidad: 1 }], clave });
    assert.equal(a.id, b.id);
  });

  test("otro usuario no puede reutilizar la clave", async () => {
    const clave = randomUUID();
    await pedir(cliente, { items: [{ producto: "c2", cantidad: 1 }], clave });
    await assert.rejects(pedir(otro, { items: [{ producto: "c2", cantidad: 1 }], clave }), /Clave/);
  });

  for (const [nombre, items, error, extra] of [
    ["falta opción obligatoria", [{ producto: "z1", cantidad: 1 }], /Elige sabor/],
    ["dos opciones en grupo de una", [{ producto: "c4", cantidad: 1, opciones: { leche: ["entera", "deslac"] } }], /Solo una/],
    ["opción inexistente", [{ producto: "c4", cantidad: 1, opciones: { leche: ["soya"] } }], /no válida/],
    ["grupo inexistente", [{ producto: "c4", cantidad: 1, opciones: { salsa: ["x"] } }], /no válida/],
    ["producto agotado", [{ producto: "p5", cantidad: 1 }], /agotado/],
    ["producto inexistente", [{ producto: "zz", cantidad: 1 }], /no disponible/],
    ["cantidad 0", [{ producto: "c1", cantidad: 0 }], /Cantidad/],
    ["cantidad 21", [{ producto: "c1", cantidad: 21 }], /Cantidad/],
    ["pedido vacío", [], /vacío/],
    ["mesa inexistente", [{ producto: "c1", cantidad: 1 }], /Mesa/, { mesa: 99 }],
    ["factura sin RUC", [{ producto: "c1", cantidad: 1 }], /RUC/, { comprobante: "factura" }],
    ["RUC inválido", [{ producto: "c1", cantidad: 1 }], /RUC/, { comprobante: "factura", ruc: "123" }],
  ]) {
    test(`rechaza: ${nombre}`, async () => {
      await assert.rejects(pedir(cliente, { items, ...(extra ?? {}) }), error);
    });
  }

  test("factura con RUC válido", async () => {
    const r = await pedir(cliente, { items: [{ producto: "c1", cantidad: 1 }], comprobante: "factura", ruc: "20123456789" });
    assert.ok(r.id);
  });

  test("rechaza si el local está cerrado", async () => {
    await db.query(`update public.locales set abierto = false where id = $1`, [ABBA]);
    await assert.rejects(pedir(cliente, { items: [{ producto: "c1", cantidad: 1 }] }), /cerrado/);
    await db.query(`update public.locales set abierto = true where id = $1`, [ABBA]);
  });

  test("un anónimo sin sesión no puede pedir", async () => {
    await assert.rejects(como(db, null, (tx) =>
      tx.query(`select public.crear_pedido($1, 'mesa', '[]'::jsonb, gen_random_uuid(), 4)`, [ABBA])
    ));
  });
});

describe("pago y comisión", () => {
  let pedido;
  before(async () => {
    cliente = await crearUsuario(db); // nuevo cliente: el límite es 10 pedidos/hora
    pedido = await pedir(cliente, { items: [latteAvena, frappeNutella] });
  });

  test("la app no puede confirmar pagos", async () => {
    await assert.rejects(como(db, cliente, (tx) =>
      tx.query(`select public.confirmar_pago($1, 'mercadopago', 'mp-1', 'yape', 4300)`, [pedido.id])
    ));
  });

  test("un monto distinto al total se rechaza", async () => {
    await assert.rejects(
      comoServidor(`select public.confirmar_pago($1, 'mercadopago', 'mp-x', 'yape', 100)`, [pedido.id]),
      /no coincide/,
    );
  });

  test("confirmar pago: pedido pagado y comisión de S/ 0.60 (3 productos)", async () => {
    await comoServidor(`select public.confirmar_pago($1, 'mercadopago', 'mp-1', 'yape', 4300, 160, true)`, [pedido.id]);
    const p = await db.query(`select estado from public.pedidos where id = $1`, [pedido.id]);
    assert.equal(p.rows[0].estado, "pagado");
    const c = await db.query(`select productos, monto_cent, estado from public.comisiones where pedido_id = $1`, [pedido.id]);
    assert.deepEqual(c.rows[0], { productos: 3, monto_cent: 60, estado: "cobrada" });
  });

  test("webhook repetido no duplica pago ni comisión", async () => {
    await comoServidor(`select public.confirmar_pago($1, 'mercadopago', 'mp-1', 'yape', 4300, 160, true)`, [pedido.id]);
    const n = await db.query(`select
      (select count(*) from public.pagos where pedido_id = $1)::int pagos,
      (select count(*) from public.comisiones where pedido_id = $1)::int com`, [pedido.id]);
    assert.deepEqual(n.rows[0], { pagos: 1, com: 1 });
  });

  test("sin split la comisión queda pendiente (Plan B)", async () => {
    const p = await pedir(cliente, { items: [{ producto: "c1", cantidad: 2 }] });
    await comoServidor(`select public.confirmar_pago($1, 'culqi', 'chr-1', 'tarjeta', 1400)`, [p.id]);
    const c = await db.query(`select monto_cent, estado from public.comisiones where pedido_id = $1`, [p.id]);
    assert.deepEqual(c.rows[0], { monto_cent: 40, estado: "pendiente" });
  });

  test("reembolso devuelve la comisión", async () => {
    const p = await pedir(cliente, { items: [{ producto: "c3", cantidad: 1 }] });
    await comoServidor(`select public.confirmar_pago($1, 'mercadopago', 'mp-r', 'tarjeta', 900, null, true)`, [p.id]);
    await comoServidor(`select public.reembolsar_pedido($1)`, [p.id]);
    const r = await db.query(`select
      (select estado from public.pedidos where id = $1)::text ped,
      (select estado from public.comisiones where pedido_id = $1)::text com,
      (select estado from public.pagos where pedido_id = $1) pago`, [p.id]);
    assert.deepEqual(r.rows[0], { ped: "reembolsado", com: "devuelta", pago: "reembolsado" });
  });
});

describe("estados", () => {
  let pedido;
  before(async () => {
    cliente = await crearUsuario(db);
    pedido = await pedir(cliente, { items: [{ producto: "c4", cantidad: 1 }] });
  });

  const cambiar = (u, estado) =>
    como(db, u, (tx) => tx.query(`select public.cambiar_estado($1, $2)`, [pedido.id, estado]));
  const estado = async () =>
    (await db.query(`select estado from public.pedidos where id = $1`, [pedido.id])).rows[0].estado;

  test("la barra no puede preparar un pedido sin pagar", async () => {
    await assert.rejects(cambiar(barra, "en_preparacion"), /No se puede/);
  });

  test("flujo completo de la barra tras el pago", async () => {
    await comoServidor(`select public.confirmar_pago($1, 'mercadopago', 'mp-e', 'yape', 1000, null, true)`, [pedido.id]);
    await cambiar(barra, "en_preparacion");
    await cambiar(barra, "listo");
    assert.equal(await estado(), "listo");
    await cambiar(admin, "entregado");
    assert.equal(await estado(), "entregado");
  });

  test("el cliente no puede marcar su pedido como listo", async () => {
    await assert.rejects(cambiar(cliente, "listo"));
  });

  test("otro cliente no puede tocar el pedido", async () => {
    await assert.rejects(cambiar(otro, "cancelado"), /No autorizado/);
  });

  test("el cliente puede cancelar antes de pagar", async () => {
    const p = await pedir(cliente, { items: [{ producto: "c1", cantidad: 1 }] });
    await como(db, cliente, (tx) => tx.query(`select public.cambiar_estado($1, 'cancelado')`, [p.id]));
    const r = await db.query(`select estado from public.pedidos where id = $1`, [p.id]);
    assert.equal(r.rows[0].estado, "cancelado");
  });

  test("la barra puede marcar agotado y el pedido siguiente lo rechaza", async () => {
    const { rows } = await db.query(`select id from public.productos where codigo = 'b1'`);
    await como(db, barra, (tx) => tx.query(`select public.marcar_agotado($1, true)`, [rows[0].id]));
    await assert.rejects(pedir(cliente, { items: [{ producto: "b1", cantidad: 1 }] }), /agotado/);
    await como(db, barra, (tx) => tx.query(`select public.marcar_agotado($1, false)`, [rows[0].id]));
  });
});

describe("tareas programadas", () => {
  test("expira pedidos sin pagar con más de 15 minutos", async () => {
    cliente = await crearUsuario(db);
    const p = await pedir(cliente, { items: [{ producto: "c1", cantidad: 1 }] });
    await db.query(`update public.pedidos set creado_en = now() - interval '20 minutes' where id = $1`, [p.id]);
    const n = await comoServidor(`select public.expirar_pedidos() n`);
    assert.ok(n.rows[0].n >= 1);
    const r = await db.query(`select estado from public.pedidos where id = $1`, [p.id]);
    assert.equal(r.rows[0].estado, "cancelado");
  });

  test("liquidación mensual suma las comisiones pendientes", async () => {
    const mes = (await db.query(`select (now() at time zone 'America/Lima')::date d`)).rows[0].d;
    const r = await comoServidor(`select public.liquidar_mes($1, $2) id`, [ABBA, mes]);
    const l = await db.query(`select productos, monto_cent from public.liquidaciones where id = $1`, [r.rows[0].id]);
    const pend = await db.query(
      `select coalesce(sum(monto_cent),0)::int m from public.comisiones where estado = 'pendiente' and local_id = $1`, [ABBA]);
    assert.equal(l.rows[0].monto_cent, pend.rows[0].m);
    assert.ok(l.rows[0].monto_cent > 0);
  });

  test("anti-abuso: máximo 10 pedidos por hora", async () => {
    const u = await crearUsuario(db);
    for (let i = 0; i < 10; i++) await pedir(u, { items: [{ producto: "c1", cantidad: 1 }] });
    await assert.rejects(pedir(u, { items: [{ producto: "c1", cantidad: 1 }] }), /Demasiados/);
  });
});

describe("cuentas", () => {
  test("eliminar un usuario conserva sus pedidos sin dueño", async () => {
    const u = await crearUsuario(db);
    const p = await pedir(u, { items: [{ producto: "c1", cantidad: 1 }] });
    await db.query(`delete from auth.users where id = $1`, [u]);
    const r = await db.query(`select cliente_id from public.pedidos where id = $1`, [p.id]);
    assert.equal(r.rows[0].cliente_id, null);
  });

  test("las opciones guardan sus códigos para 'Pide de nuevo'", async () => {
    const u = await crearUsuario(db);
    const p = await pedir(u, { items: [latteAvena] });
    const r = await db.query(`select opciones from public.pedido_items where pedido_id = $1`, [p.id]);
    assert.ok(r.rows[0].opciones.some((o) => o.grupo_codigo === "leche" && o.opcion_codigo === "deslac"));
  });
});

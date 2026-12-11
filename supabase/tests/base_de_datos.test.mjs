import assert from "node:assert/strict";
import { before, describe, test } from "node:test";
import { ABBA, como, crearBase, crearUsuario } from "./entorno_supabase.mjs";

let db, cliente1, cliente2, barra, admin, adminOtro, plataforma, otroLocal, pedido1;

/** Inserta un pedido como lo haría la Edge Function (service role). */
async function crearPedido(clienteId, { codigo = "A-101", mesa = 4 } = {}) {
  const { rows } = await db.query(
    `insert into public.pedidos (local_id, cliente_id, codigo, modalidad, mesa, subtotal_cent, total_cent,
       productos_cant, clave_idem)
     values ($1, $2, $3, 'mesa', $4, 3900, 3900, 3, gen_random_uuid()) returning id`,
    [ABBA, clienteId, codigo, mesa],
  );
  return rows[0].id;
}

before(async () => {
  db = await crearBase();
  const { rows } = await db.query(`insert into public.locales (nombre) values ('Otra cafetería') returning id`);
  otroLocal = rows[0].id;
  cliente1 = await crearUsuario(db);
  cliente2 = await crearUsuario(db);
  barra = await crearUsuario(db, { rol: "barra", localId: ABBA });
  admin = await crearUsuario(db, { rol: "admin", localId: ABBA });
  adminOtro = await crearUsuario(db, { rol: "admin", localId: otroLocal });
  plataforma = await crearUsuario(db, { rol: "plataforma" });
  pedido1 = await crearPedido(cliente1);
  await db.query(
    `insert into public.comisiones (pedido_id, local_id, productos, monto_cent, estado)
     values ($1, $2, 3, 60, 'cobrada')`,
    [pedido1, ABBA],
  );
});

describe("carta (seed)", () => {
  test("Abba tiene 7 categorías, 35 productos y 10 mesas", async () => {
    const r = await db.query(`select
      (select count(*) from public.categorias where local_id = $1)::int as cats,
      (select count(*) from public.productos where local_id = $1)::int as prods,
      (select count(*) from public.mesas where local_id = $1)::int as mesas`, [ABBA]);
    assert.deepEqual(r.rows[0], { cats: 7, prods: 35, mesas: 10 });
  });

  test("precios en céntimos y extras correctos", async () => {
    const r = await db.query(
      `select p.precio_cent, o.extra_cent from public.productos p
       join public.grupos_opcion g on g.producto_id = p.id
       join public.opciones o on o.grupo_id = g.id
       where p.codigo = 'z1' and o.codigo = 'nutella'`,
    );
    assert.deepEqual(r.rows[0], { precio_cent: 1700, extra_cent: 200 });
    const mocha = await db.query(`select precio_cent from public.productos where codigo = 'f3'`);
    assert.equal(mocha.rows[0].precio_cent, 1550);
  });

  test("cada grupo 'una' tiene como máximo una opción por defecto", async () => {
    const r = await db.query(
      `select g.id from public.grupos_opcion g join public.opciones o on o.grupo_id = g.id
       where g.tipo = 'una' and o.por_defecto group by g.id having count(*) > 1`,
    );
    assert.equal(r.rows.length, 0);
  });

  test("los grupos obligatorios no traen opción por defecto (el cliente debe elegir)", async () => {
    const r = await db.query(
      `select g.id from public.grupos_opcion g join public.opciones o on o.grupo_id = g.id
       where g.obligatorio and o.por_defecto`,
    );
    assert.equal(r.rows.length, 0);
  });

  test("el cuchareable de chocolate está agotado", async () => {
    const r = await db.query(`select agotado from public.productos where codigo = 'p5'`);
    assert.equal(r.rows[0].agotado, true);
  });
});

describe("perfiles", () => {
  test("crear usuario crea su perfil de cliente", async () => {
    const id = await crearUsuario(db);
    const r = await db.query(`select rol from public.perfiles where id = $1`, [id]);
    assert.equal(r.rows[0].rol, "cliente");
  });

  test("un cliente no puede subirse de rol", async () => {
    await assert.rejects(como(db, cliente1, (tx) =>
      tx.query(`update public.perfiles set rol = 'admin' where id = $1`, [cliente1])
    ));
  });

  test("un cliente puede editar su nombre", async () => {
    await como(db, cliente1, (tx) => tx.query(`update public.perfiles set nombre = 'Ana' where id = $1`, [cliente1]));
    const r = await db.query(`select nombre from public.perfiles where id = $1`, [cliente1]);
    assert.equal(r.rows[0].nombre, "Ana");
  });
});

describe("lectura de la carta", () => {
  test("un visitante anónimo ve la carta activa", async () => {
    const r = await como(db, null, (tx) => tx.query(`select count(*)::int n from public.productos`));
    assert.equal(r.rows[0].n, 35);
  });

  test("nadie ve las credenciales de la pasarela", async () => {
    await assert.rejects(como(db, admin, (tx) => tx.query(`select pasarela_secreto from public.locales`)));
    const r = await como(db, null, (tx) => tx.query(`select nombre, abierto from public.locales where id = $1`, [ABBA]));
    assert.equal(r.rows[0].nombre, "Abba Cafetería");
  });

  test("un producto inactivo no lo ve el cliente pero sí la barra", async () => {
    await db.query(`update public.productos set activo = false where codigo = 'c6'`);
    const cli = await como(db, cliente1, (tx) => tx.query(`select 1 from public.productos where codigo = 'c6'`));
    const bar = await como(db, barra, (tx) => tx.query(`select 1 from public.productos where codigo = 'c6'`));
    assert.equal(cli.rows.length, 0);
    assert.equal(bar.rows.length, 1);
    await db.query(`update public.productos set activo = true where codigo = 'c6'`);
  });
});

describe("edición de la carta", () => {
  test("un cliente no puede cambiar precios", async () => {
    await como(db, cliente1, (tx) => tx.query(`update public.productos set precio_cent = 1 where codigo = 'c1'`));
    const r = await db.query(`select precio_cent from public.productos where codigo = 'c1'`);
    assert.equal(r.rows[0].precio_cent, 700);
  });

  test("el admin de Abba sí puede cambiar precios", async () => {
    await como(db, admin, (tx) => tx.query(`update public.productos set precio_cent = 750 where codigo = 'c1'`));
    const r = await db.query(`select precio_cent from public.productos where codigo = 'c1'`);
    assert.equal(r.rows[0].precio_cent, 750);
    await db.query(`update public.productos set precio_cent = 700 where codigo = 'c1'`);
  });

  test("el admin de otro local no puede tocar la carta de Abba", async () => {
    await como(db, adminOtro, (tx) => tx.query(`update public.productos set precio_cent = 1 where codigo = 'c1'`));
    const r = await db.query(`select precio_cent from public.productos where codigo = 'c1'`);
    assert.equal(r.rows[0].precio_cent, 700);
  });

  test("la barra marca agotado con la función, pero no cambia precios", async () => {
    const { rows } = await db.query(`select id from public.productos where codigo = 'b2'`);
    await como(db, barra, (tx) => tx.query(`select public.marcar_agotado($1, true)`, [rows[0].id]));
    const r = await db.query(`select agotado from public.productos where codigo = 'b2'`);
    assert.equal(r.rows[0].agotado, true);
    await como(db, barra, (tx) => tx.query(`update public.productos set precio_cent = 1 where codigo = 'b2'`));
    const p = await db.query(`select precio_cent from public.productos where codigo = 'b2'`);
    assert.equal(p.rows[0].precio_cent, 2500);
  });

  test("un cliente no puede usar marcar_agotado", async () => {
    const { rows } = await db.query(`select id from public.productos where codigo = 'b1'`);
    await assert.rejects(como(db, cliente1, (tx) => tx.query(`select public.marcar_agotado($1, true)`, [rows[0].id])));
  });

  test("el admin no puede cambiar la comisión del local", async () => {
    await assert.rejects(como(db, admin, (tx) => tx.query(`update public.locales set comision_cent = 0 where id = $1`, [ABBA])));
  });

  test("el admin sí puede abrir/cerrar el local", async () => {
    await como(db, admin, (tx) => tx.query(`update public.locales set abierto = false where id = $1`, [ABBA]));
    const r = await db.query(`select abierto from public.locales where id = $1`, [ABBA]);
    assert.equal(r.rows[0].abierto, false);
    await db.query(`update public.locales set abierto = true where id = $1`, [ABBA]);
  });
});

describe("pedidos", () => {
  test("el cliente ve solo sus pedidos", async () => {
    const propios = await como(db, cliente1, (tx) => tx.query(`select id from public.pedidos`));
    const ajenos = await como(db, cliente2, (tx) => tx.query(`select id from public.pedidos`));
    assert.equal(propios.rows.length, 1);
    assert.equal(ajenos.rows.length, 0);
  });

  test("la barra de Abba ve los pedidos de Abba; el admin de otro local no", async () => {
    const b = await como(db, barra, (tx) => tx.query(`select id from public.pedidos`));
    const o = await como(db, adminOtro, (tx) => tx.query(`select id from public.pedidos`));
    assert.equal(b.rows.length, 1);
    assert.equal(o.rows.length, 0);
  });

  test("nadie puede crear pedidos ni marcarlos pagados desde la app", async () => {
    await assert.rejects(como(db, cliente1, (tx) =>
      tx.query(`insert into public.pedidos (local_id, cliente_id, codigo, modalidad, subtotal_cent, total_cent,
        productos_cant, clave_idem) values ($1, $2, 'A-999', 'llevar', 1, 1, 1, gen_random_uuid())`, [ABBA, cliente1])
    ));
    await assert.rejects(como(db, cliente1, (tx) =>
      tx.query(`update public.pedidos set estado = 'pagado' where id = $1`, [pedido1])
    ));
  });

  test("el total debe ser subtotal + empaque", async () => {
    await assert.rejects(db.query(
      `insert into public.pedidos (local_id, cliente_id, codigo, modalidad, subtotal_cent, empaque_cent, total_cent,
        productos_cant, clave_idem) values ($1, $2, 'A-998', 'llevar', 1000, 100, 1000, 1, gen_random_uuid())`,
      [ABBA, cliente1],
    ));
  });

  test("un pedido en mesa exige número de mesa", async () => {
    await assert.rejects(crearPedido(cliente1, { codigo: "A-997", mesa: null }));
  });
});

describe("comisiones", () => {
  test("solo la plataforma y el admin de Abba ven las comisiones", async () => {
    const ver = (u) => como(db, u, (tx) => tx.query(`select monto_cent from public.comisiones`));
    assert.equal((await ver(plataforma)).rows.length, 1);
    assert.equal((await ver(admin)).rows.length, 1);
    assert.equal((await ver(barra)).rows.length, 0);
    assert.equal((await ver(cliente1)).rows.length, 0);
    assert.equal((await ver(adminOtro)).rows.length, 0);
  });

  test("nadie puede modificar comisiones desde la app", async () => {
    await assert.rejects(como(db, admin, (tx) => tx.query(`update public.comisiones set monto_cent = 0`)));
  });

  test("anónimos no pueden leer pagos ni comisiones", async () => {
    await assert.rejects(como(db, null, (tx) => tx.query(`select * from public.comisiones`)));
    await assert.rejects(como(db, null, (tx) => tx.query(`select * from public.pagos`)));
  });
});

describe("dispositivos (push)", () => {
  const token = "tok_" + "x".repeat(40);

  test("un cliente registra su celular", async () => {
    await como(db, cliente1, (tx) => tx.query(`select public.registrar_dispositivo($1, 'android')`, [token]));
    const r = await db.query(`select usuario_id from public.dispositivos where token = $1`, [token]);
    assert.equal(r.rows[0].usuario_id, cliente1);
  });

  test("si el celular cambia de usuario, el token pasa al nuevo", async () => {
    await como(db, cliente2, (tx) => tx.query(`select public.registrar_dispositivo($1, 'android')`, [token]));
    const r = await db.query(`select usuario_id from public.dispositivos where token = $1`, [token]);
    assert.equal(r.rows.length, 1);
    assert.equal(r.rows[0].usuario_id, cliente2);
  });

  test("un cliente no ve los celulares de otros", async () => {
    const r = await como(db, cliente1, (tx) => tx.query(`select token from public.dispositivos`));
    assert.equal(r.rows.length, 0);
  });

  test("anónimo sin sesión no puede registrar", async () => {
    await assert.rejects(como(db, null, (tx) => tx.query(`select public.registrar_dispositivo($1, 'web')`, [token])));
  });

  test("rechaza plataforma o token inválidos", async () => {
    await assert.rejects(como(db, cliente1, (tx) => tx.query(`select public.registrar_dispositivo($1, 'tv')`, [token])));
    await assert.rejects(como(db, cliente1, (tx) => tx.query(`select public.registrar_dispositivo('corto', 'ios')`)));
  });
});

// Uso: node tools/generar_carta.js demo/index.html supabase/seed.sql apps/cliente/assets/demo/carta.json
// Genera supabase/seed.sql desde los datos de demo/index.html
const fs = require('fs');
const [, , demoPath, outPath] = process.argv;
const src = fs.readFileSync(demoPath, 'utf8');
const ini = src.indexOf('const CATS = [');
const fin = src.indexOf('PRODUCTS.forEach');
const code = src.slice(ini, fin) + '\nmodule.exports = {CATS, PRODUCTS};';
const m = { exports: {} };
new Function('module', code)(m);
const { CATS, PRODUCTS } = m.exports;

const LOCAL = '00000000-0000-0000-0000-00000000abba';
const q = (v) => (v === null || v === undefined ? 'null' : typeof v === 'string' ? `'${v.replace(/'/g, "''")}'` : String(v));
const arr = (a) => `'{${a.join(',')}}'`;
const cent = (s) => Math.round(s * 100);

let out = `-- Carta real de Abba Cafetería (generado desde demo/index.html).
-- Precios en céntimos. Fotos: claves en R2 (carta/<nombre>.jpg).
-- ⚠️ Confirmar con Abba: horario exacto, número de mesas, precios y disponibilidad.

insert into public.locales (id, nombre, direccion, horario, minutos_base, empaque_cent, comision_cent, pasarela)
values (${q(LOCAL)}, 'Abba Cafetería', 'Av. Simón Bolívar 1284, Pueblo Libre, Lima',
  '{"lun":["15:00","21:30"],"mar":["15:00","21:30"],"mie":["15:00","21:30"],"jue":["15:00","21:30"],"vie":["15:00","21:30"],"sab":["15:00","21:30"],"dom":null}',
  6, 100, 20, 'mercadopago');

insert into public.mesas (local_id, numero)
select ${q(LOCAL)}, n from generate_series(1, 10) n;

insert into public.categorias (local_id, codigo, nombre, resumen, foto, orden) values
${CATS.map((c, i) => `  (${q(LOCAL)}, ${q(c.id)}, ${q(c.name)}, ${q(c.blurb)}, ${q(`carta/${c.img}.jpg`)}, ${i})`).join(',\n')};

insert into public.productos (local_id, categoria_id, codigo, nombre, descripcion, precio_cent, foto, etiquetas, minutos_prep, agotado, orden)
select ${q(LOCAL)}, c.id, v.codigo, v.nombre, v.descripcion, v.precio, v.foto, v.etiquetas::text[], v.minutos, v.agotado, v.orden
from (values
${PRODUCTS.map((p, i) => `  (${q(p.cat)}, ${q(p.id)}, ${q(p.name)}, ${q(p.desc)}, ${cent(p.price)}, ${q(`carta/${p.img}.jpg`)}, ${arr(p.tags)}, ${p.mins}, ${p.out ? 'true' : 'false'}, ${i})`).join(',\n')}
) as v(cat, codigo, nombre, descripcion, precio, foto, etiquetas, minutos, agotado, orden)
join public.categorias c on c.local_id = ${q(LOCAL)} and c.codigo = v.cat;
`;

const grupos = [], opciones = [];
for (const p of PRODUCTS) {
  p.groups.forEach((g, gi) => {
    grupos.push(`  (${q(p.id)}, ${q(g.id)}, ${q(g.title)}, ${q(g.sub ?? null)}, ${q(g.type === 'many' ? 'varias' : 'una')}, ${g.req ? 'true' : 'false'}, ${gi})`);
    const defs = Array.isArray(g.def) ? g.def : g.def ? [g.def] : [];
    g.opts.forEach((o, oi) => {
      opciones.push(`  (${q(p.id)}, ${q(g.id)}, ${q(o.id)}, ${q(o.label)}, ${q(o.sub ?? null)}, ${cent(o.d)}, ${defs.includes(o.id)}, ${oi})`);
    });
  });
}

out += `
insert into public.grupos_opcion (producto_id, codigo, titulo, subtitulo, tipo, obligatorio, orden)
select p.id, v.codigo, v.titulo, v.subtitulo, v.tipo::public.tipo_grupo_t, v.obligatorio, v.orden
from (values
${grupos.join(',\n')}
) as v(producto, codigo, titulo, subtitulo, tipo, obligatorio, orden)
join public.productos p on p.local_id = ${q(LOCAL)} and p.codigo = v.producto;

insert into public.opciones (grupo_id, codigo, nombre, subtitulo, extra_cent, por_defecto, orden)
select g.id, v.codigo, v.nombre, v.subtitulo, v.extra, v.defecto, v.orden
from (values
${opciones.join(',\n')}
) as v(producto, grupo, codigo, nombre, subtitulo, extra, defecto, orden)
join public.productos p on p.local_id = ${q(LOCAL)} and p.codigo = v.producto
join public.grupos_opcion g on g.producto_id = p.id and g.codigo = v.grupo;
`;
fs.writeFileSync(outPath, out);
console.log(`categorías ${CATS.length}, productos ${PRODUCTS.length}, grupos ${grupos.length}, opciones ${opciones.length}`);

// ---- JSON para el modo demo (misma forma que devuelve Supabase) ----
const jsonPath = process.argv[4];
if (jsonPath) {
  const json = {
    local: {
      id: LOCAL, nombre: 'Abba Cafetería', direccion: 'Av. Simón Bolívar 1284, Pueblo Libre, Lima', abierto: true,
      horario: { lun: ['15:00', '21:30'], mar: ['15:00', '21:30'], mie: ['15:00', '21:30'], jue: ['15:00', '21:30'],
        vie: ['15:00', '21:30'], sab: ['15:00', '21:30'], dom: null },
      minutos_base: 6, empaque_cent: 100,
    },
    categorias: CATS.map((c, i) => ({ id: c.id, codigo: c.id, nombre: c.name, resumen: c.blurb, foto: `carta/${c.img}.jpg`, orden: i })),
    productos: PRODUCTS.map((p, i) => ({
      id: p.id, codigo: p.id, categoria_id: p.cat, nombre: p.name, descripcion: p.desc, precio_cent: cent(p.price),
      foto: `carta/${p.img}.jpg`, etiquetas: p.tags, minutos_prep: p.mins, agotado: !!p.out, activo: true, orden: i,
      grupos_opcion: p.groups.map((g, gi) => {
        const defs = Array.isArray(g.def) ? g.def : g.def ? [g.def] : [];
        return {
          codigo: g.id, titulo: g.title, subtitulo: g.sub ?? null, tipo: g.type === 'many' ? 'varias' : 'una',
          obligatorio: !!g.req, orden: gi,
          opciones: g.opts.map((o, oi) => ({ codigo: o.id, nombre: o.label, subtitulo: o.sub ?? null,
            extra_cent: cent(o.d), por_defecto: defs.includes(o.id), agotada: false, orden: oi })),
        };
      }),
    })),
  };
  fs.writeFileSync(jsonPath, JSON.stringify(json));
  console.log('json ok');
}

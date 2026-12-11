import 'package:meta/meta.dart';

/// Cómo se eligen las opciones de un grupo.
enum TipoGrupo { una, varias }

int _orden(Map<String, dynamic> m) => (m['orden'] as num?)?.toInt() ?? 0;

@immutable
class Opcion {
  const Opcion({
    required this.id,
    required this.nombre,
    this.subtitulo,
    this.extraCent = 0,
    this.porDefecto = false,
    this.agotada = false,
  });

  /// Fila de `opciones`. Usa `codigo` como id estable.
  factory Opcion.fromMap(Map<String, dynamic> m) => Opcion(
    id: m['codigo'] as String,
    nombre: m['nombre'] as String,
    subtitulo: m['subtitulo'] as String?,
    extraCent: (m['extra_cent'] as num?)?.toInt() ?? 0,
    porDefecto: m['por_defecto'] as bool? ?? false,
    agotada: m['agotada'] as bool? ?? false,
  );

  final String id;
  final String nombre;
  final String? subtitulo;
  final int extraCent;
  final bool porDefecto;
  final bool agotada;
}

@immutable
class GrupoOpcion {
  const GrupoOpcion({
    required this.id,
    required this.titulo,
    required this.tipo,
    required this.opciones,
    this.subtitulo,
    this.obligatorio = false,
  });

  /// Fila de `grupos_opcion` con sus `opciones` anidadas.
  factory GrupoOpcion.fromMap(Map<String, dynamic> m) {
    final ops =
        [...(m['opciones'] as List? ?? const [])].cast<Map<String, dynamic>>()
          ..sort((a, b) => _orden(a).compareTo(_orden(b)));
    return GrupoOpcion(
      id: m['codigo'] as String,
      titulo: m['titulo'] as String,
      subtitulo: m['subtitulo'] as String?,
      tipo: m['tipo'] == 'varias' ? TipoGrupo.varias : TipoGrupo.una,
      obligatorio: m['obligatorio'] as bool? ?? false,
      opciones: ops.map(Opcion.fromMap).toList(),
    );
  }

  final String id;
  final String titulo;
  final String? subtitulo;
  final TipoGrupo tipo;
  final bool obligatorio;
  final List<Opcion> opciones;

  Opcion? opcion(String id) {
    for (final o in opciones) {
      if (o.id == id) return o;
    }
    return null;
  }

  /// Selección inicial: las opciones marcadas por defecto.
  Set<String> get seleccionInicial => {
    for (final o in opciones)
      if (o.porDefecto) o.id,
  };
}

@immutable
class Producto {
  const Producto({
    required this.id,
    required this.categoriaId,
    required this.nombre,
    required this.precioCent,
    this.uuid,
    this.descripcion = '',
    this.foto,
    this.etiquetas = const [],
    this.minutosPrep = 5,
    this.agotado = false,
    this.activo = true,
    this.orden = 0,
    this.grupos = const [],
  });

  /// Fila de `productos` con `grupos_opcion(*, opciones(*))` anidados.
  /// [categorias] traduce `categoria_id` (uuid) → código de categoría.
  factory Producto.fromMap(
    Map<String, dynamic> m, {
    Map<String, String> categorias = const {},
  }) {
    final gs =
        [
            ...(m['grupos_opcion'] as List? ?? const []),
          ].cast<Map<String, dynamic>>()
          ..sort((a, b) => _orden(a).compareTo(_orden(b)));
    final cat = m['categoria_id'] as String;
    return Producto(
      id: m['codigo'] as String,
      uuid: m['id'] as String?,
      categoriaId: categorias[cat] ?? cat,
      nombre: m['nombre'] as String,
      descripcion: m['descripcion'] as String? ?? '',
      precioCent: (m['precio_cent'] as num).toInt(),
      foto: m['foto'] as String?,
      etiquetas: [...(m['etiquetas'] as List? ?? const [])].cast<String>(),
      minutosPrep: (m['minutos_prep'] as num?)?.toInt() ?? 5,
      agotado: m['agotado'] as bool? ?? false,
      activo: m['activo'] as bool? ?? true,
      orden: _orden(m),
      grupos: gs.map(GrupoOpcion.fromMap).toList(),
    );
  }

  /// Código estable (c1, f2, ...).
  final String id;

  /// Id en la base de datos.
  final String? uuid;
  final String categoriaId;
  final String nombre;
  final String descripcion;
  final int precioCent;

  /// Clave de la foto en R2 (carta/latte.jpg).
  final String? foto;
  final List<String> etiquetas;
  final int minutosPrep;
  final bool agotado;
  final bool activo;
  final int orden;
  final List<GrupoOpcion> grupos;

  bool get disponible => activo && !agotado;
  bool tiene(String etiqueta) => etiquetas.contains(etiqueta);

  /// Selección inicial de todos los grupos (grupoId → opciones).
  Map<String, Set<String>> get seleccionInicial => {
    for (final g in grupos) g.id: g.seleccionInicial,
  };

  Producto copiarCon({bool? agotado}) => Producto(
    id: id,
    uuid: uuid,
    categoriaId: categoriaId,
    nombre: nombre,
    precioCent: precioCent,
    descripcion: descripcion,
    foto: foto,
    etiquetas: etiquetas,
    minutosPrep: minutosPrep,
    agotado: agotado ?? this.agotado,
    activo: activo,
    orden: orden,
    grupos: grupos,
  );
}

@immutable
class Categoria {
  const Categoria({
    required this.id,
    required this.nombre,
    this.uuid,
    this.resumen,
    this.foto,
    this.orden = 0,
  });

  factory Categoria.fromMap(Map<String, dynamic> m) => Categoria(
    id: m['codigo'] as String,
    uuid: m['id'] as String?,
    nombre: m['nombre'] as String,
    resumen: m['resumen'] as String?,
    foto: m['foto'] as String?,
    orden: _orden(m),
  );

  final String id;
  final String? uuid;
  final String nombre;
  final String? resumen;
  final String? foto;
  final int orden;
}

/// Datos públicos del local.
@immutable
class InfoLocal {
  const InfoLocal({
    required this.id,
    required this.nombre,
    this.direccion,
    this.abierto = true,
    this.horario = const {},
    this.minutosBase = 6,
    this.empaqueCent = 100,
  });

  factory InfoLocal.fromMap(Map<String, dynamic> m) => InfoLocal(
    id: m['id'] as String,
    nombre: m['nombre'] as String,
    direccion: m['direccion'] as String?,
    abierto: m['abierto'] as bool? ?? true,
    horario: {
      for (final e in ((m['horario'] as Map?) ?? const {}).entries)
        e.key as String: e.value == null
            ? null
            : [...(e.value as List)].cast<String>(),
    },
    minutosBase: (m['minutos_base'] as num?)?.toInt() ?? 6,
    empaqueCent: (m['empaque_cent'] as num?)?.toInt() ?? 100,
  );

  final String id;
  final String nombre;
  final String? direccion;

  /// Interruptor manual del local.
  final bool abierto;

  /// {"lun": ["15:00","21:30"], ..., "dom": null}
  final Map<String, List<String>?> horario;
  final int minutosBase;
  final int empaqueCent;

  static const _dias = ['lun', 'mar', 'mie', 'jue', 'vie', 'sab', 'dom'];

  /// ¿Está atendiendo en este momento? [ahoraLima] debe estar en hora de Lima.
  bool atendiendo(DateTime ahoraLima) {
    if (!abierto) return false;
    final rango = horario[_dias[ahoraLima.weekday - 1]];
    if (rango == null || rango.length != 2) return false;
    final min = ahoraLima.hour * 60 + ahoraLima.minute;
    return min >= _min(rango[0]) && min < _min(rango[1]);
  }

  /// Hora de cierre de hoy ("21:30") o null si hoy no abre.
  String? cierreHoy(DateTime ahoraLima) {
    final rango = horario[_dias[ahoraLima.weekday - 1]];
    return rango == null || rango.length != 2 ? null : rango[1];
  }

  static int _min(String hhmm) {
    final p = hhmm.split(':');
    return int.parse(p[0]) * 60 + int.parse(p[1]);
  }
}

/// Hora actual en Lima (UTC-5, sin horario de verano).
DateTime ahoraEnLima([DateTime? utc]) =>
    (utc ?? DateTime.now().toUtc()).subtract(const Duration(hours: 5));

/// Carta completa de un local.
@immutable
class Carta {
  const Carta({required this.categorias, required this.productos});

  /// Construye la carta desde las filas de Supabase.
  factory Carta.fromRows({
    required List<Map<String, dynamic>> categorias,
    required List<Map<String, dynamic>> productos,
  }) {
    final cats = categorias.map(Categoria.fromMap).toList()
      ..sort((a, b) => a.orden.compareTo(b.orden));
    final mapa = {
      for (final c in cats)
        if (c.uuid != null) c.uuid!: c.id,
    };
    final prods =
        productos
            .map((m) => Producto.fromMap(m, categorias: mapa))
            .where((p) => p.activo)
            .toList()
          ..sort((a, b) => a.orden.compareTo(b.orden));
    return Carta(categorias: cats, productos: prods);
  }

  final List<Categoria> categorias;
  final List<Producto> productos;

  Producto? producto(String id) {
    for (final p in productos) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<Producto> deCategoria(String categoriaId) =>
      productos.where((p) => p.categoriaId == categoriaId).toList();

  /// Búsqueda sin tildes ni mayúsculas en nombre y descripción.
  List<Producto> buscar(String texto) {
    final q = normalizar(texto.trim());
    if (q.isEmpty) return const [];
    final palabras = q.split(RegExp(r'\s+'));
    return productos.where((p) {
      final h = normalizar('${p.nombre} ${p.descripcion}');
      return palabras.every(h.contains);
    }).toList();
  }
}

/// Minúsculas y sin tildes: "Café Frío" → "cafe frio".
String normalizar(String s) {
  const de = 'áéíóúüñÁÉÍÓÚÜÑ';
  const a = 'aeiouunAEIOUUN';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = de.indexOf(ch);
    b.write(i >= 0 ? a[i] : ch);
  }
  return b.toString().toLowerCase();
}

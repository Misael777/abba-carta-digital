import 'package:meta/meta.dart';

/// Cómo se eligen las opciones de un grupo.
enum TipoGrupo { una, varias }

@immutable
class Opcion {
  const Opcion({
    required this.id,
    required this.nombre,
    this.extraCent = 0,
    this.porDefecto = false,
    this.agotada = false,
  });

  final String id;
  final String nombre;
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
    this.obligatorio = false,
  });

  final String id;
  final String titulo;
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
    this.descripcion = '',
    this.fotoUrl,
    this.etiquetas = const [],
    this.minutosPrep = 5,
    this.agotado = false,
    this.activo = true,
    this.grupos = const [],
  });

  final String id;
  final String categoriaId;
  final String nombre;
  final String descripcion;
  final int precioCent;
  final String? fotoUrl;
  final List<String> etiquetas;
  final int minutosPrep;
  final bool agotado;
  final bool activo;
  final List<GrupoOpcion> grupos;

  bool get disponible => activo && !agotado;

  /// Selección inicial de todos los grupos (grupoId → opciones).
  Map<String, Set<String>> get seleccionInicial => {
    for (final g in grupos) g.id: g.seleccionInicial,
  };
}

@immutable
class Categoria {
  const Categoria({
    required this.id,
    required this.nombre,
    this.icono,
    this.orden = 0,
  });

  final String id;
  final String nombre;
  final String? icono;
  final int orden;
}

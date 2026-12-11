import 'dart:async';
import 'dart:convert';

import 'package:abba_core/abba_core.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Fuente de la carta y de los datos del local.
abstract interface class CartaRepositorio {
  Future<InfoLocal> local();
  Future<Carta> carta();

  /// Emite cada vez que algo cambia en la carta o en el local (tiempo real).
  Stream<void> cambios();
}

/// Carta en vivo desde Supabase (RLS: solo lo activo).
class CartaSupabase implements CartaRepositorio {
  CartaSupabase(this._db, this.localId);
  final SupabaseClient _db;
  final String localId;

  @override
  Future<InfoLocal> local() async {
    final m = await _db
        .from('locales')
        .select(
          'id, nombre, direccion, horario, abierto, minutos_base, empaque_cent',
        )
        .eq('id', localId)
        .single();
    return InfoLocal.fromMap(m);
  }

  @override
  Future<Carta> carta() async {
    final cats = await _db
        .from('categorias')
        .select()
        .eq('local_id', localId)
        .eq('activa', true);
    final prods = await _db
        .from('productos')
        .select('*, grupos_opcion(*, opciones(*))')
        .eq('local_id', localId)
        .eq('activo', true);
    return Carta.fromRows(categorias: cats, productos: prods);
  }

  @override
  Stream<void> cambios() {
    late final RealtimeChannel canal;
    final ctrl = StreamController<void>.broadcast(
      onCancel: () => _db.removeChannel(canal),
    );
    final filtro = PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'local_id',
      value: localId,
    );
    canal = _db
        .channel('carta-$localId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'productos',
          filter: filtro,
          callback: (_) => ctrl.add(null),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'opciones',
          callback: (_) => ctrl.add(null),
        )
        .subscribe();
    return ctrl.stream;
  }
}

/// Carta incluida en la app (modo demo y pruebas). Misma forma que Supabase.
class CartaDemo implements CartaRepositorio {
  CartaDemo({Future<String> Function()? cargarJson})
    : _cargar =
          cargarJson ?? (() => rootBundle.loadString('assets/demo/carta.json'));

  final Future<String> Function() _cargar;
  Map<String, dynamic>? _datos;

  Future<Map<String, dynamic>> _json() async =>
      _datos ??= jsonDecode(await _cargar()) as Map<String, dynamic>;

  @override
  Future<InfoLocal> local() async =>
      InfoLocal.fromMap((await _json())['local'] as Map<String, dynamic>);

  @override
  Future<Carta> carta() async {
    final j = await _json();
    return Carta.fromRows(
      categorias: [...j['categorias'] as List].cast(),
      productos: [...j['productos'] as List].cast(),
    );
  }

  @override
  Stream<void> cambios() => const Stream.empty();
}

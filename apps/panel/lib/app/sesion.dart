import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum Rol { cliente, barra, admin, plataforma }

class Perfil {
  const Perfil({
    required this.id,
    required this.rol,
    this.localId,
    this.nombre,
    this.email,
  });
  final String id;
  final Rol rol;
  final String? localId;
  final String? nombre;
  final String? email;

  bool get esAdmin => rol == Rol.admin || rol == Rol.plataforma;
  bool get esStaff => rol != Rol.cliente;
}

final supabaseProvider = Provider<SupabaseClient>(
  (_) => Supabase.instance.client,
);

/// Cambios de sesión (login / logout).
final authProvider = StreamProvider<AuthState>(
  (ref) => ref.watch(supabaseProvider).auth.onAuthStateChange,
);

/// Perfil del usuario con sesión; null si no hay sesión.
final perfilProvider = FutureProvider<Perfil?>((ref) async {
  ref.watch(authProvider);
  final db = ref.watch(supabaseProvider);
  final u = db.auth.currentUser;
  if (u == null || u.isAnonymous) return null;
  final m = await db
      .from('perfiles')
      .select('rol, local_id, nombre')
      .eq('id', u.id)
      .single();
  return Perfil(
    id: u.id,
    rol: Rol.values.byName(m['rol'] as String),
    localId: m['local_id'] as String?,
    nombre: m['nombre'] as String?,
    email: u.email,
  );
});

/// Local con el que trabaja el panel (el del perfil; la plataforma puede elegir).
final localActivoProvider = NotifierProvider<LocalActivo, String?>(
  LocalActivo.new,
);

class LocalActivo extends Notifier<String?> {
  @override
  String? build() => ref.watch(perfilProvider).value?.localId;
  void elegir(String id) => state = id;
}

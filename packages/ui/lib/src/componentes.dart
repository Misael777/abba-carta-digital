import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'colores.dart';

/// Logotipo tipográfico "Abba" (Shrikhand), como en la marca.
class AbbaWordmark extends StatelessWidget {
  const AbbaWordmark({super.key, this.size = 32, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    'Abba',
    semanticsLabel: 'Abba',
    style: GoogleFonts.shrikhand(
      fontSize: size,
      color: color ?? context.abba.marca,
      height: 1,
    ),
  );
}

/// Precio con la tipografía de títulos.
class AbbaPrecio extends StatelessWidget {
  const AbbaPrecio(this.texto, {super.key, this.size = 18});
  final String texto;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    style: GoogleFonts.playfairDisplay(
      fontSize: size,
      fontWeight: FontWeight.w700,
      color: context.abba.texto,
    ),
  );
}

/// Chip de estado (Abierto, Mesa 4, Listo en ~6 min).
class AbbaEstado extends StatelessWidget {
  const AbbaEstado({
    super.key,
    required this.texto,
    this.icono,
    this.destacado = false,
  });
  final String texto;
  final IconData? icono;
  final bool destacado;

  @override
  Widget build(BuildContext context) {
    final c = context.abba;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: destacado ? c.marcaSuave : c.superficie,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: destacado ? Colors.transparent : c.linea),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[
            Icon(
              icono,
              size: 15,
              color: destacado ? c.marcaProfunda : c.atenuado,
            ),
            const SizedBox(width: 6),
          ],
          Text(
            texto,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: destacado ? c.marcaProfunda : c.texto,
            ),
          ),
        ],
      ),
    );
  }
}

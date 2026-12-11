import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Textos legales base. ⚠️ Deben ser revisados por un abogado antes del lanzamiento.
class LegalPage extends StatelessWidget {
  const LegalPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.abba;
    TextStyle t() => const TextStyle(fontSize: 17, fontWeight: FontWeight.w800);
    TextStyle p() => TextStyle(color: c.texto, height: 1.45);
    return Scaffold(
      appBar: AppBar(title: const Text('Legal')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (Entorno.libroReclamacionesUrl.isNotEmpty)
            FilledButton.icon(
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('Libro de Reclamaciones'),
              onPressed: () =>
                  launchUrl(Uri.parse(Entorno.libroReclamacionesUrl)),
            ),
          const SizedBox(height: 20),
          Text('Términos y condiciones', style: t()),
          const SizedBox(height: 6),
          Text(
            'Abba Cafetería (el "Local") ofrece pedidos desde la mesa o para llevar mediante esta '
            'aplicación. Los precios incluyen IGV. El pedido se confirma cuando el pago es aprobado '
            'por la pasarela. Puedes cancelar mientras el pago esté pendiente; una vez pagado, las '
            'devoluciones se gestionan con el Local. El Local emite la boleta o factura '
            'correspondiente. Los tiempos de preparación son referenciales.',
            style: p(),
          ),
          const SizedBox(height: 20),
          Text('Política de privacidad', style: t()),
          const SizedBox(height: 6),
          Text(
            'De acuerdo con la Ley N.° 29733, Ley de Protección de Datos Personales, tratamos solo '
            'los datos necesarios para atender tu pedido: identificador de sesión, correo (si lo '
            'guardas), historial de pedidos y token de notificaciones. No guardamos datos de tu '
            'tarjeta ni de tu Yape: los procesa directamente la pasarela de pago. Puedes ejercer tus '
            'derechos de acceso, rectificación, cancelación y oposición escribiendo al Local, y '
            'eliminar tu cuenta desde "Mi cuenta".',
            style: p(),
          ),
          const SizedBox(height: 20),
          Text(
            'Texto base pendiente de revisión legal.',
            style: TextStyle(color: c.atenuado, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

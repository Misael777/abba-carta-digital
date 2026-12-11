import 'dart:typed_data';

import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../app/sesion.dart';

final _mesasProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final local = ref.watch(localActivoProvider);
  if (local == null) return const [];
  return ref
      .watch(supabaseProvider)
      .from('mesas')
      .select('id, numero, activa')
      .eq('local_id', local)
      .order('numero');
});

/// URL que abre cada QR: la carta con la mesa ya elegida.
String urlMesa(int n) => '${Entorno.appUrl}/m/$n';

/// PDF A4 con un QR por mesa (4 por hoja), listo para imprimir y recortar.
Future<List<int>> pdfQrMesas(List<int> mesas) async {
  final doc = pw.Document(title: 'QR de mesas · Abba');
  const oliva = PdfColor.fromInt(0xFF434C1B);
  const crema = PdfColor.fromInt(0xFFFCFAF3);
  for (var i = 0; i < mesas.length; i += 4) {
    final grupo = mesas.skip(i).take(4).toList();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => pw.GridView(
          crossAxisCount: 2,
          childAspectRatio: 0.72,
          children: [
            for (final n in grupo)
              pw.Container(
                margin: const pw.EdgeInsets.all(8),
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  color: crema,
                  border: pw.Border.all(color: oliva, width: 2),
                  borderRadius: pw.BorderRadius.circular(16),
                ),
                child: pw.Column(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  children: [
                    pw.Text(
                      'Abba',
                      style: pw.TextStyle(
                        fontSize: 30,
                        color: oliva,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'Pide desde tu mesa, sin hacer cola',
                      style: const pw.TextStyle(fontSize: 11),
                    ),
                    pw.SizedBox(height: 14),
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: urlMesa(n),
                      width: 170,
                      height: 170,
                      color: oliva,
                    ),
                    pw.SizedBox(height: 14),
                    pw.Text(
                      'MESA $n',
                      style: pw.TextStyle(
                        fontSize: 26,
                        fontWeight: pw.FontWeight.bold,
                        color: oliva,
                      ),
                    ),
                    pw.Text(
                      'Escanea con la cámara de tu celular',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
  return doc.save();
}

class MesasPage extends ConsumerWidget {
  const MesasPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mesas = ref.watch(_mesasProvider);
    final db = ref.watch(supabaseProvider);
    final c = context.abba;
    return mesas.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) =>
          const Center(child: Text('No se pudieron cargar las mesas.')),
      data: (lista) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Text(
                'Mesas y QR',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const Spacer(),
              FilledButton.icon(
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Descargar QR'),
                onPressed: () async {
                  final activas = [
                    for (final m in lista)
                      if (m['activa'] == true) (m['numero'] as num).toInt(),
                  ];
                  final bytes = await pdfQrMesas(activas);
                  await Printing.sharePdf(
                    bytes: Uint8List.fromList(bytes),
                    filename: 'qr-mesas-abba.pdf',
                  );
                },
              ),
            ],
          ),
          Text(
            'Cada QR abre la carta con la mesa ya elegida. Imprímelos y pégalos en cada mesa.',
            style: TextStyle(color: c.atenuado),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final m in lista)
                FilterChip(
                  label: Text('Mesa ${m['numero']}'),
                  selected: m['activa'] == true,
                  onSelected: (v) async {
                    await db
                        .from('mesas')
                        .update({'activa': v})
                        .eq('id', m['id'] as String);
                    ref.invalidate(_mesasProvider);
                  },
                ),
              ActionChip(
                avatar: const Icon(Icons.add),
                label: const Text('Agregar mesa'),
                onPressed: () async {
                  final siguiente = lista.isEmpty
                      ? 1
                      : lista
                                .map((m) => (m['numero'] as num).toInt())
                                .reduce((a, b) => a > b ? a : b) +
                            1;
                  await db.from('mesas').insert({
                    'local_id': ref.read(localActivoProvider),
                    'numero': siguiente,
                  });
                  ref.invalidate(_mesasProvider);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Toca una mesa para activarla o desactivarla. Una mesa desactivada no acepta pedidos.',
            style: TextStyle(color: c.atenuado, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

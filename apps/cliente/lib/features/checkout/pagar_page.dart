import 'package:abba_core/abba_core.dart';
import 'package:abba_ui/abba_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../data/pedidos_repositorio.dart';
import '../carrito/carrito.dart';
import 'tokenizador.dart';

/// Pantalla de pago: método (Yape / tarjeta), comprobante y confirmación.
class PagarPage extends ConsumerStatefulWidget {
  const PagarPage({super.key});

  @override
  ConsumerState<PagarPage> createState() => _PagarPageState();
}

class _PagarPageState extends ConsumerState<PagarPage> {
  String _metodo = 'yape';
  String _comprobante = 'boleta';
  final _celular = TextEditingController();
  final _otp = TextEditingController();
  final _ruc = TextEditingController();
  final _email = TextEditingController();

  /// Clave idempotente: reintentos de este mismo pago no crean otro pedido.
  String _clave = const Uuid().v4();
  bool _procesando = false;
  String? _error;

  // Yape con Mercado Pago se pide en nuestra pantalla (celular + código);
  // con Culqi el propio checkout de Culqi lo pide.
  bool get _yapeEnPantalla =>
      _metodo == 'yape' && Entorno.pasarela == 'mercadopago';

  @override
  void dispose() {
    for (final c in [_celular, _otp, _ruc, _email]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validar() {
    if (_yapeEnPantalla && !Entorno.modoDemo) {
      if (!RegExp(r'^9\d{8}$').hasMatch(_celular.text.replaceAll(' ', ''))) {
        return 'Ingresa tu celular de Yape (9 dígitos).';
      }
      if (!RegExp(r'^\d{6}$').hasMatch(_otp.text)) {
        return 'Ingresa el código de aprobación de 6 dígitos de tu app Yape.';
      }
    }
    if (_comprobante == 'factura' &&
        !RegExp(r'^(10|15|17|20)\d{9}$').hasMatch(_ruc.text)) {
      return 'Ingresa un RUC válido de 11 dígitos.';
    }
    return null;
  }

  Future<void> _pagar() async {
    final err = _validar();
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _procesando = true;
      _error = null;
    });
    final repo = ref.read(pedidosRepositorioProvider);
    final carrito = ref.read(carritoProvider);
    try {
      final pedido = await repo.crear(
        carrito,
        clave: _clave,
        mesa: ref.read(mesaProvider),
        comprobante: _comprobante,
        ruc: _comprobante == 'factura' ? _ruc.text : null,
      );

      final TokenPago token;
      if (Entorno.modoDemo) {
        token = const TokenPago('demo', null);
      } else {
        if (!mounted) return;
        token = await tokenizar(
          context,
          SolicitudToken(
            pasarela: Entorno.pasarela,
            publicKey: Entorno.pasarela == 'culqi'
                ? Entorno.culqiPublicKey
                : Entorno.mpPublicKey,
            metodo: _metodo,
            montoCent: pedido.totalCent,
            email: _email.text.isEmpty ? null : _email.text,
            celular: _yapeEnPantalla ? _celular.text.replaceAll(' ', '') : null,
            otp: _yapeEnPantalla ? _otp.text : null,
          ),
        );
      }

      final r = await repo.pagar(
        pedidoId: pedido.id,
        token: token.token,
        metodo: _metodo,
        metodoPagoId: token.metodoPagoId,
        email: _email.text.isEmpty ? null : _email.text,
      );
      if (!mounted) return;
      if (r.estado == EstadoPago.rechazado) {
        // El pedido sigue pendiente: puede reintentar con otro método (misma clave).
        setState(() => _error = r.mensaje ?? 'El pago fue rechazado.');
        return;
      }
      HapticFeedback.mediumImpact();
      ref.read(carritoProvider.notifier).vaciar();
      _clave = const Uuid().v4();
      context.go('/pedido/${pedido.id}');
    } on PagoCancelado {
      // El cliente cerró la ventana de pago: no es un error.
    } on ErrorPedido catch (e) {
      setState(() => _error = e.mensaje);
    } catch (e) {
      setState(
        () => _error = 'No pudimos completar el pago. Intenta de nuevo.',
      );
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.abba;
    final carrito = ref.watch(carritoProvider);
    final t = ref.watch(totalesProvider);
    final mesa = ref.watch(mesaProvider);
    if (carrito.vacio && !_procesando) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Tu pedido está vacío.')),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Pagar')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    carrito.modalidad == Modalidad.mesa
                        ? Icons.table_restaurant_outlined
                        : Icons.shopping_bag_outlined,
                    color: c.marca,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      carrito.modalidad == Modalidad.mesa
                          ? 'Llega a tu mesa $mesa'
                          : 'Para llevar · recoges en la barra',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text('${carrito.cantidad} prod.'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            '¿Cómo pagas?',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          _Metodo(
            titulo: 'Yape',
            subtitulo: 'Pagas aquí mismo, sin salir de la app',
            logo: const _LogoYape(),
            elegido: _metodo == 'yape',
            alElegir: () => setState(() => _metodo = 'yape'),
            extra: _yapeEnPantalla
                ? Column(
                    children: [
                      const SizedBox(height: 12),
                      TextField(
                        controller: _celular,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Celular Yape',
                          prefixText: '+51 ',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _otp,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        decoration: const InputDecoration(
                          labelText: 'Código de aprobación',
                          helperText:
                              'Lo ves en tu app Yape → "Código de aprobación"',
                        ),
                      ),
                    ],
                  )
                : null,
          ),
          const SizedBox(height: 10),
          _Metodo(
            titulo: 'Tarjeta',
            subtitulo: 'Débito o crédito',
            logo: Icon(Icons.credit_card, color: c.terracota),
            elegido: _metodo == 'tarjeta',
            alElegir: () => setState(() => _metodo = 'tarjeta'),
          ),
          const SizedBox(height: 22),
          const Text(
            'Comprobante',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final (id, txt) in const [
                ('boleta', 'Boleta'),
                ('factura', 'Factura'),
              ])
                ChoiceChip(
                  label: Text(txt),
                  selected: _comprobante == id,
                  onSelected: (_) => setState(() => _comprobante = id),
                ),
            ],
          ),
          if (_comprobante == 'factura') ...[
            const SizedBox(height: 10),
            TextField(
              controller: _ruc,
              keyboardType: TextInputType.number,
              maxLength: 11,
              decoration: const InputDecoration(labelText: 'RUC'),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Correo para tu comprobante (opcional)',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.terracota.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _error!,
                style: TextStyle(
                  color: c.terracota,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Al confirmar aceptas los términos de Abba. Tu pago se procesa de forma segura '
            'con ${Entorno.pasarela == 'culqi' ? 'Culqi' : 'Mercado Pago'}; '
            'no guardamos los datos de tu tarjeta ni de tu Yape.',
            style: TextStyle(color: c.atenuado, fontSize: 12.5),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: _procesando ? null : _pagar,
          child: _procesando
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.sobreMarca,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _metodo == 'yape'
                          ? 'Validando tu pago Yape…'
                          : 'Procesando pago…',
                    ),
                  ],
                )
              : Row(
                  children: [
                    const Text('Confirmar y pagar'),
                    const Spacer(),
                    Text(soles(t.totalCent)),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Metodo extends StatelessWidget {
  const _Metodo({
    required this.titulo,
    required this.subtitulo,
    required this.logo,
    required this.elegido,
    required this.alElegir,
    this.extra,
  });
  final String titulo;
  final String subtitulo;
  final Widget logo;
  final bool elegido;
  final VoidCallback alElegir;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final c = context.abba;
    return Semantics(
      selected: elegido,
      button: true,
      child: InkWell(
        onTap: alElegir,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.superficie,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: elegido ? c.marca : c.linea,
              width: elegido ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  SizedBox(width: 44, height: 44, child: Center(child: logo)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titulo,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          subtitulo,
                          style: TextStyle(color: c.atenuado, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    elegido ? Icons.check_circle : Icons.circle_outlined,
                    color: elegido ? c.marca : c.linea,
                  ),
                ],
              ),
              if (elegido && extra != null) extra!,
            ],
          ),
        ),
      ),
    );
  }
}

class _LogoYape extends StatelessWidget {
  const _LogoYape();

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: const Color(0xFF742284),
      borderRadius: BorderRadius.circular(12),
    ),
    child: const Text(
      'yape',
      style: TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w800,
        fontStyle: FontStyle.italic,
      ),
    ),
  );
}

import 'package:abba_core/abba_core.dart';
import 'package:test/test.dart';

const leche = GrupoOpcion(
  id: 'leche',
  titulo: 'Leche',
  tipo: TipoGrupo.una,
  opciones: [
    Opcion(id: 'entera', nombre: 'Entera', porDefecto: true),
    Opcion(id: 'avena', nombre: 'Avena', extraCent: 200),
    Opcion(id: 'almendra', nombre: 'Almendra', extraCent: 200, agotada: true),
  ],
);
const agranda = GrupoOpcion(
  id: 'agranda',
  titulo: 'Tamaño',
  tipo: TipoGrupo.varias,
  opciones: [Opcion(id: 'grande', nombre: 'Agrandar', extraCent: 200)],
);
const sabor = GrupoOpcion(
  id: 'sabor',
  titulo: 'Sabor',
  tipo: TipoGrupo.una,
  obligatorio: true,
  opciones: [
    Opcion(id: 'vainilla', nombre: 'Vainilla'),
    Opcion(id: 'nutella', nombre: 'Nutella', extraCent: 200),
  ],
);

const latte = Producto(
  id: 'c4',
  categoriaId: 'cafe',
  nombre: 'Latte',
  precioCent: 1000,
  grupos: [leche, agranda],
);
const frappe = Producto(
  id: 'z1',
  categoriaId: 'frappes',
  nombre: 'Frappé',
  precioCent: 1700,
  grupos: [sabor],
);

void main() {
  group('soles', () {
    test('formatea céntimos', () {
      expect(soles(1250), 'S/ 12.50');
      expect(soles(5), 'S/ 0.05');
      expect(soles(0), 'S/ 0.00');
      expect(soles(192000000), 'S/ 1,920,000.00');
      expect(soles(-100), '-S/ 1.00');
    });
    test('extra corto', () {
      expect(extraCorto(200), '+S/ 2');
      expect(extraCorto(150), '+S/ 1.50');
      expect(extraCorto(0), '');
    });
  });

  group('selección', () {
    test('la selección inicial usa las opciones por defecto', () {
      expect(latte.seleccionInicial, {
        'leche': {'entera'},
        'agranda': <String>{},
      });
    });
    test('grupo obligatorio vacío es error', () {
      final e = validarSeleccion(frappe, {'sabor': {}});
      expect(e, hasLength(1));
      expect(e.first.mensaje, 'Elige sabor');
    });
    test('más de una opción en grupo "una" es error', () {
      final e = validarSeleccion(latte, {
        'leche': {'entera', 'avena'},
      });
      expect(e.map((x) => x.mensaje), contains('Solo una opción'));
    });
    test('opción agotada o desconocida es error', () {
      expect(
        validarSeleccion(latte, {
          'leche': {'almendra'},
        }),
        hasLength(1),
      );
      expect(
        validarSeleccion(latte, {
          'leche': {'soya'},
        }),
        hasLength(1),
      );
      expect(
        validarSeleccion(latte, {
          'otro': {'x'},
        }),
        hasLength(1),
      );
    });
    test('selección válida', () {
      expect(
        validarSeleccion(latte, {
          'leche': {'avena'},
          'agranda': {'grande'},
        }),
        isEmpty,
      );
      expect(
        validarSeleccion(frappe, {
          'sabor': {'nutella'},
        }),
        isEmpty,
      );
    });
  });

  group('precios y comisión', () {
    test('precio unitario suma extras', () {
      expect(
        precioUnitario(latte, {
          'leche': {'avena'},
          'agranda': {'grande'},
        }),
        1400,
      );
      expect(
        precioUnitario(frappe, {
          'sabor': {'nutella'},
        }),
        1900,
      );
    });

    test('2 lattes + 1 frappé en mesa: comisión S/ 0.60', () {
      final t = calcularTotales(
        [
          const LineaPedido(
            producto: latte,
            cantidad: 2,
            seleccion: {
              'leche': {'entera'},
            },
          ),
          const LineaPedido(
            producto: frappe,
            cantidad: 1,
            seleccion: {
              'sabor': {'nutella'},
            },
          ),
        ],
        modalidad: Modalidad.mesa,
        empaqueCent: 100,
        comisionPorProductoCent: 20,
      );
      expect(t.subtotalCent, 3900);
      expect(t.empaqueCent, 0);
      expect(t.totalCent, 3900);
      expect(t.productosCant, 3);
      expect(t.comisionCent, 60);
    });

    test('para llevar suma empaque y no cuenta para la comisión', () {
      final t = calcularTotales(
        [const LineaPedido(producto: latte, cantidad: 1)],
        modalidad: Modalidad.llevar,
        empaqueCent: 100,
        comisionPorProductoCent: 20,
      );
      expect(t.totalCent, 1100);
      expect(t.comisionCent, 20);
    });

    test('carrito vacío no cobra empaque', () {
      final t = calcularTotales(
        const [],
        modalidad: Modalidad.llevar,
        empaqueCent: 100,
        comisionPorProductoCent: 20,
      );
      expect(t.totalCent, 0);
      expect(t.comisionCent, 0);
    });
  });
}

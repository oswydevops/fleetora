import 'package:fleetora/datos/almacen.dart';
import 'package:fleetora/datos/modelos.dart';
import 'package:fleetora/pantallas/admin/viaje_formularios.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> abrir(WidgetTester t) async {
    // La fuente de los tests es más ancha que la real: ignora solo los avisos de desbordamiento.
    final anterior = FlutterError.onError;
    FlutterError.onError = (e) {
      if (!e.toString().contains('overflowed')) anterior?.call(e);
    };
    addTearDown(() => FlutterError.onError = anterior);
    await t.binding.setSurfaceSize(const Size(420, 2600));
    await t.pumpWidget(const MaterialApp(home: AdCrearViaje()));
    await t.pumpAndSettle();
  }

  testWidgets('Una empresa nueva sin clientes puede abrir Crear viaje', (t) async {
    cuentas = ServicioCuentasLocal();
    await cuentas.crearEmpresa(
      nombreEmpresa: 'Nueva',
      sede: const Sede(pais: 'México', moneda: 'MXN'),
      nombre: 'Dueña',
      correo: 'duena@nueva.test',
      clave: 'clave12345',
    );
    await abrir(t);
    expect(t.takeException(), isNull);
    expect(find.text('Aún no tienes clientes'), findsOneWidget);
    expect(find.text('MXN'), findsOneWidget);
    await t.tap(find.text('Guardar sin asignar'));
    await t.pump();
    expect(find.text('Registra primero un cliente'), findsOneWidget);
    expect(almacen.viajes, isEmpty);
  });

  testWidgets('Crear un viaje lo guarda pendiente con la moneda de la empresa', (t) async {
    cuentas = ServicioCuentasLocal();
    await cuentas.iniciarSesion('laura.mendez@transcaribe.example', 'demo1234');
    final antes = almacen.viajes.length;
    final codigo = almacen.siguienteCodigo;
    await abrir(t);
    final campos = find.byType(TextField);
    await t.enterText(campos.at(0), 'La Habana, Almacén Central');
    await t.enterText(campos.at(1), 'Matanzas, Puerto');
    await t.enterText(campos.at(2), 'Cemento');
    await t.enterText(campos.at(3), '0');
    await t.enterText(campos.at(4), '950,5');
    await t.tap(find.text('Guardar sin asignar'));
    await t.pump();
    expect(find.text('El peso debe ser mayor que 0'), findsOneWidget);
    expect(almacen.viajes.length, antes);

    await t.enterText(campos.at(3), '8');
    await t.tap(find.text('Guardar sin asignar'));
    await t.pumpAndSettle();
    expect(almacen.viajes.length, antes + 1);
    final v = almacen.viaje(codigo);
    expect(v.estado, EstadoViaje.pendiente);
    expect(v.precio, 950.5);
    expect(v.moneda, 'USD');
    expect(v.salida, matches(RegExp(r'^\d\d/\d\d 08:00$')));
    expect(v.llegadaEstimada, matches(RegExp(r'^\d\d/\d\d 12:00$')));
  });
}

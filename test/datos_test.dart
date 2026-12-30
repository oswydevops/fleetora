import 'package:fleetora/datos/almacen.dart';
import 'package:fleetora/datos/modelos.dart';
import 'package:fleetora/idiomas/idioma.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Los datos se guardan y se recuperan al volver a abrir la app', () async {
    SharedPreferences.setMockInitialValues({});
    cuentas = ServicioCuentasLocal();
    await cuentas.iniciarSesion('laura.mendez@transcaribe.example', 'demo1234');
    final antes = Almacen();
    antes.guardar(() {
      antes.admin.sede = antes.admin.sede.copyWith(pais: 'México', moneda: 'MXN');
      antes.choferes.first.licencia = 'LIC-999';
      antes.ajustes['idioma'] = 'fr';
    });
    await cuentas.actualizarContacto('usr-laura', correo: 'nuevo@flota.test');
    antes.guardar(() {
      antes.admin
        ..separarNombre('Laura Beatriz', 'Méndez Ruiz')
        ..documento = '80010112345';
    });
    antes.cancelar(antes.viajes.first, 'Prueba');
    await antes.guardarAhora();

    // Simula cerrar y abrir la app: servicio y almacén nuevos.
    cuentas = ServicioCuentasLocal(conDemo: false);
    final despues = Almacen();
    await despues.cargar();
    expect(cuentas.usuarioActual?.correo, 'nuevo@flota.test');
    expect(despues.admin.sede.pais, 'México');
    expect(cuentas.empresaActual!.moneda, 'MXN');
    expect(despues.choferes.first.licencia, 'LIC-999');
    expect(despues.choferes.first.telefono, '+5355550107');
    expect(despues.viajes.first.estado, EstadoViaje.cancelado);
    expect(despues.viajes.first.historial.last.nota, 'Prueba');
    expect(despues.viajes.first.historial.last.actor, 'Laura Méndez');
    expect(despues.idioma, 'fr');
    expect(despues.admin.nombrePila, 'Laura Beatriz');
    expect(despues.admin.apellidos, 'Méndez Ruiz');
    expect(despues.admin.documento, '80010112345');
  });

  test('Cada empresa ve solo su flota y el chofer solo sus viajes', () async {
    cuentas = ServicioCuentasLocal();
    final a = Almacen();
    await cuentas.iniciarSesion('+5355550107', 'demo1234');
    expect(a.choferActual.completo, 'Ana Gómez');
    expect(a.viajesDelChofer, isNotEmpty);
    expect(a.viajesDelChofer.every((v) => v.chofer == 'Ana Gómez'), isTrue);
    await cuentas.cerrarSesion();
    await cuentas.crearEmpresa(
      nombreEmpresa: 'Nueva',
      sede: const Sede(),
      nombre: 'Dueño',
      correo: 'dueno@nueva.test',
      clave: 'clave12345',
    );
    // Sin separar todavía: nombre y apellidos salen del nombre completo.
    expect(a.admin.nombrePila, 'Dueño');
    expect(a.admin.apellidos, '');
    expect(a.camiones, isEmpty);
    expect(a.choferes, isEmpty);
    expect(a.siguienteCodigo, 'TRP-0001');
  });

  test('Los paquetes de idioma traducen y rellenan los datos', () async {
    await cargarIdioma('en');
    expect(tr('Guardar cambios'), 'Save changes');
    expect(tr('Llamada simulada a {tel}', {'tel': '+53 5'}), 'Simulated call to +53 5');
    expect(tr('Estado'), 'Status');
    expect(tr('Estado@division'), 'State');
    expect(tr(kErrorDesactivada), 'Your account is disabled. Contact your company');
    await cargarIdioma('fr');
    expect(tr('Guardar cambios'), 'Enregistrer les modifications');
    await cargarIdioma('es');
    expect(tr('Estado@division'), 'Estado');
    expect(tr('Texto sin traducir'), 'Texto sin traducir');
  });
}

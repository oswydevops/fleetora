import 'package:fleetora/datos/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime ahora;
  late ServicioCuentasLocal s;

  setUp(() {
    ahora = DateTime(2026, 12, 12, 10);
    s = ServicioCuentasLocal(reloj: () => ahora);
  });

  /// Comprueba que la acción falla con ese mensaje.
  Future<void> fallaCon(String mensaje, Future<Object?> Function() accion) async {
    await expectLater(accion(), throwsA(isA<ErrorCuenta>().having((e) => e.mensaje, 'mensaje', mensaje)));
  }

  Future<Usuario> nuevaEmpresa() => s.crearEmpresa(
    nombreEmpresa: 'Fletes Norte',
    sede: const Sede(pais: 'México', moneda: 'MXN', zonaHoraria: 'America/Mexico_City'),
    nombre: 'Rosa Villalobos',
    correo: 'Rosa@FletesNorte.test',
    clave: 'clave12345',
  );

  test('crear empresa deja al Propietario con la sesión abierta', () async {
    final u = await nuevaEmpresa();
    expect(u.rol, Rol.propietario);
    expect(u.estado, EstadoCuenta.activa);
    expect(u.correo, 'rosa@fletesnorte.test');
    expect(u.claveHash, isNot(contains('clave12345')));
    expect(s.usuarioActual, u);
    expect(s.empresaActual!.nombre, 'Fletes Norte');
    expect(s.empresaActual!.moneda, 'MXN');
    await s.cerrarSesion();
    expect((await s.iniciarSesion('rosa@fletesnorte.test', 'clave12345')).id, u.id);
  });

  test('login con teléfono y con correo, sin importar espacios ni mayúsculas', () async {
    expect((await s.iniciarSesion('+53 5555-0107', 'demo1234')).nombre, 'Ana Gómez');
    expect((await s.iniciarSesion('LAURA.MENDEZ@transcaribe.example', 'demo1234')).rol, Rol.propietario);
  });

  test('credenciales incorrectas dan siempre el mismo mensaje', () async {
    await fallaCon(kErrorCredenciales, () => s.iniciarSesion('+5355550107', 'otra-clave'));
    await fallaCon(kErrorCredenciales, () => s.iniciarSesion('nadie@x.com', 'demo1234'));
  });

  test('una cuenta inactiva no puede entrar', () async {
    await fallaCon(kErrorDesactivada, () => s.iniciarSesion('+5355550110', 'demo1234'));
    await s.desactivar('usr-ana');
    await fallaCon(kErrorDesactivada, () => s.iniciarSesion('+5355550107', 'demo1234'));
    await s.reactivar('usr-ana');
    expect((await s.iniciarSesion('+5355550107', 'demo1234')).nombre, 'Ana Gómez');
  });

  test('código válido: se acepta en minúsculas y sin guion, y activa la cuenta', () async {
    expect((await s.validarCodigo('flt-rms', TipoCodigo.activacion)).nombre, 'Luis Ramos');
    expect((await s.validarCodigo(' FLTRMS ', TipoCodigo.activacion)).id, 'usr-luis');
    final u = await s.activarCuenta(codigo: 'flt rms', telefono: '+53 5 555 0109', clave: 'luis12345');
    expect(u.estado, EstadoCuenta.activa);
    expect(s.usuarioActual, u);
    await s.cerrarSesion();
    expect((await s.iniciarSesion('+5355550109', 'luis12345')).nombre, 'Luis Ramos');
  });

  test('código ya usado', () async {
    await s.activarCuenta(codigo: 'FLT-RMS', correo: 'luis@correo.test', clave: 'luis12345');
    await fallaCon(kErrorCodigoUsado, () => s.validarCodigo('FLT-RMS', TipoCodigo.activacion));
  });

  test('código vencido a los 7 días', () async {
    ahora = ahora.add(const Duration(days: 7, minutes: 1));
    await fallaCon(kErrorCodigoVencido, () => s.validarCodigo('FLT-RMS', TipoCodigo.activacion));
  });

  test('código inexistente', () async {
    await fallaCon(kErrorCodigoNoExiste, () => s.validarCodigo('ZZZ-ZZZ', TipoCodigo.activacion));
    // Un código de restablecimiento no sirve para activar ni al revés.
    await fallaCon(kErrorCodigoNoExiste, () => s.validarCodigo('FLT-RMS', TipoCodigo.restablecimiento));
  });

  test('los códigos generados tienen 6 caracteres sin 0, O, 1, I ni L', () async {
    await s.iniciarSesion('laura.mendez@transcaribe.example', 'demo1234');
    final u = await s.crearChofer(nombre: 'Pedro Sosa', telefono: '+53 5 555 0199');
    expect(u.estado, EstadoCuenta.pendiente);
    for (var i = 0; i < 50; i++) {
      final c = await s.generarCodigoActivacion(u.id);
      expect(c.codigo, matches(RegExp(r'^[A-HJKMNP-Z2-9]{6}$')));
      expect(c.visible, matches(RegExp(r'^.{3}-.{3}$')));
      expect(c.venceEn, ahora.add(kDuracionActivacion));
    }
  });

  test('un identificador duplicado se rechaza en todo el sistema', () async {
    await s.iniciarSesion('laura.mendez@transcaribe.example', 'demo1234');
    await fallaCon(kErrorIdentificadorUsado, () => s.crearChofer(nombre: 'Copia', telefono: '+53 5 555 0107'));
    await fallaCon(
      kErrorIdentificadorUsado,
      () => s.crearChofer(nombre: 'Copia', correo: 'LAURA.mendez@transcaribe.example'),
    );
    await fallaCon(kErrorSinContacto, () => s.crearChofer(nombre: 'Sin contacto'));
    // Tampoco lo puede usar otra empresa.
    await s.cerrarSesion();
    await fallaCon(
      kErrorIdentificadorUsado,
      () => s.crearEmpresa(
        nombreEmpresa: 'Otra',
        sede: const Sede(),
        nombre: 'X',
        telefono: '+5355550108',
        clave: 'clave12345',
      ),
    );
    // Al activar tampoco se puede tomar el de otra cuenta.
    await fallaCon(
      kErrorIdentificadorUsado,
      () => s.activarCuenta(codigo: 'FLT-RMS', telefono: '+5355550107', clave: 'luis12345'),
    );
  });

  test('"Reenviar código" anula el código anterior', () async {
    final nuevo = await s.generarCodigoActivacion('usr-luis');
    await fallaCon(kErrorCodigoUsado, () => s.validarCodigo('FLT-RMS', TipoCodigo.activacion));
    expect((await s.validarCodigo(nuevo.codigo.toLowerCase(), TipoCodigo.activacion)).id, 'usr-luis');
    expect((await s.codigoActivacionVigente('usr-luis'))!.codigo, nuevo.codigo);
  });

  test('restablecer la contraseña con código (24 horas, una sola vez)', () async {
    final c = await s.generarCodigoRestablecimiento('usr-ana');
    expect(c.venceEn, ahora.add(kDuracionRestablecimiento));
    await s.restablecerClave(codigo: c.visible, clave: 'nueva12345');
    await fallaCon(kErrorCredenciales, () => s.iniciarSesion('+5355550107', 'demo1234'));
    expect((await s.iniciarSesion('+5355550107', 'nueva12345')).id, 'usr-ana');
    await fallaCon(kErrorCodigoUsado, () => s.restablecerClave(codigo: c.codigo, clave: 'otra12345'));

    final vencido = await s.generarCodigoRestablecimiento('usr-carlos');
    ahora = ahora.add(const Duration(hours: 24, minutes: 1));
    await fallaCon(kErrorCodigoVencido, () => s.restablecerClave(codigo: vencido.codigo, clave: 'otra12345'));
  });

  test('un código de una cuenta desactivada no sirve', () async {
    final c = await s.generarCodigoRestablecimiento('usr-carlos');
    await s.desactivar('usr-carlos');
    await fallaCon(kErrorDesactivada, () => s.restablecerClave(codigo: c.codigo, clave: 'otra12345'));
  });

  test('contraseña de al menos 8 caracteres', () async {
    await fallaCon(kErrorClaveCorta, () => s.activarCuenta(codigo: 'FLT-RMS', telefono: '+5355550109', clave: 'corta'));
  });

  test('las cuentas se guardan y se recuperan sin la contraseña en claro', () async {
    final json = s.aJson();
    expect(json.toString(), isNot(contains('demo1234')));
    final otro = ServicioCuentasLocal(conDemo: false, reloj: () => ahora)..cargarJson(json);
    expect((await otro.iniciarSesion('+5355550107', 'demo1234')).nombre, 'Ana Gómez');
    expect((await otro.validarCodigo('FLT-RMS', TipoCodigo.activacion)).id, 'usr-luis');
  });
}

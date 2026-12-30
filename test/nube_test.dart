// La cola de cambios y la sincronización, con un servidor de mentira en memoria.
import 'dart:async';

import 'package:fleetora/datos/almacen.dart';
import 'package:fleetora/datos/cuentas_nube.dart';
import 'package:fleetora/datos/modelos.dart';
import 'package:fleetora/datos/nube.dart';
import 'package:fleetora/datos/push.dart';
import 'package:fleetora/datos/servidor.dart';
import 'package:fleetora/pantallas/admin/ajustes.dart';
import 'package:fleetora/pantallas/admin/clientes.dart';
import 'package:fleetora/pantallas/admin/flota.dart';
import 'package:fleetora/pantallas/admin/operaciones.dart';
import 'package:fleetora/pantallas/admin/panel.dart';
import 'package:fleetora/pantallas/admin/viaje_formularios.dart';
import 'package:fleetora/pantallas/admin/viajes.dart';
import 'package:fleetora/idiomas/idioma.dart';
import 'package:fleetora/pantallas/acceso.dart';
import 'package:fleetora/pantallas/admin/invitacion.dart';
import 'package:fleetora/pantallas/avisos.dart';
import 'package:fleetora/pantallas/chofer/inicio.dart';
import 'package:fleetora/pantallas/confirmar_correo.dart';
import 'package:fleetora/pantallas/chofer/perfil.dart';
import 'package:fleetora/pantallas/chofer/reportes.dart';
import 'package:fleetora/pantallas/chofer/viaje.dart';
import 'package:fleetora/pantallas/perfil_editar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const empresa = 'e1', dueno = 'p1', ana = 'p2';

class ServidorFalso implements Servidor {
  bool red = true;
  final hecho = <String>[];
  final tokens = <String>[];

  /// Próximo rechazo del servidor.
  String? rechazar;

  /// El servidor aplica el cambio, pero la respuesta se pierde.
  bool perderRespuesta = false;
  String yo = dueno;
  final perdida = StreamController<void>.broadcast();

  @override
  String? sesion;

  late final tablas = <String, List<Fila>>{
    'empresas': [
      {
        'id': empresa, 'nombre': 'Fletes', 'pais': 'Cuba', 'provincia': 'La Habana', 'municipio': 'Cerro', //
        'direccion': '', 'zona_horaria': 'America/Havana', 'moneda': 'CUP', 'unidades': 'km · kg',
      },
    ],
    'perfiles': [_perfil(dueno, 'propietario', 'Rosa', 'activa'), _perfil(ana, 'chofer', 'Ana', 'activa')],
    'camiones': [],
    'clientes': [],
    'viajes': [],
    'incidencias': [],
    'gastos': [],
    'notificaciones': [],
  };

  Fila _perfil(String id, String rol, String nombre, String estado) => {
    'id': id, 'auth_id': 'auth-$id', 'empresa_id': empresa, 'rol': rol, 'estado': estado, 'nombre': nombre, //
    'apellidos': 'Gil', 'nombre_completo': '$nombre Gil', 'telefono': '+5350000$id', 'correo': '$id@fleetora.test',
    'correo_confirmado': false, 'documento': '',
    'dom_provincia': '', 'dom_municipio': '', 'dom_direccion': '', 'licencia': '', 'categoria': 'C',
    'vencimiento': null, 'camion_habitual_id': null, 'foto_ruta': null, 'notificaciones': true,
  };

  Future<void> _hacer(String que, void Function() cambio) async {
    if (!red) throw const ErrorRed();
    if (rechazar case final r?) {
      rechazar = null;
      throw ErrorServidor(r);
    }
    cambio();
    hecho.add(que);
    if (perderRespuesta) {
      perderRespuesta = false;
      red = false;
      throw const ErrorRed();
    }
  }

  @override
  Stream<void> get sesionPerdida => perdida.stream;

  @override
  Future<Fila> cuentas(String accion, Fila datos) async {
    if (!red) throw const ErrorRed();
    if (datos['clave'] == 'mala') throw const ErrorServidor('credenciales');
    if (accion != 'iniciar_sesion') hecho.add(accion);
    final p = tablas['perfiles']!.where((p) => p['id'] == yo).firstOrNull;
    if (accion == 'pedir_confirmacion' && p!['correo_confirmado'] == true) {
      throw const ErrorServidor('correo_ya_confirmado');
    }
    if (accion == 'confirmar_correo') {
      if ('${datos['codigo']}'.replaceAll('-', '') != 'ABCDEF') throw const ErrorServidor('codigo_no_existe');
      p!['correo_confirmado'] = true;
    }
    return {'refresh_token': 'auth-$yo'};
  }

  @override
  Future<void> abrirSesion(String t) async => sesion = t;
  @override
  Future<void> cerrarSesion() async => sesion = null;

  @override
  Future<void> insertar(String tabla, Fila fila) => _hacer('insertar $tabla', () {
    if (tabla == 'viajes_precio') {
      tablas['viajes']!.last['viajes_precio'] = [fila];
      return;
    }
    if (tablas[tabla]!.any((f) => f['id'] == fila['id'])) throw const ErrorServidor('ya_existe');
    tablas[tabla]!.add({
      ...fila,
      if (tabla == 'viajes') ...{
        'codigo': 'TRP-0009', 'estado': 'pendiente', 'chofer_id': null, 'camion_id': null, 'archivado': false, //
      },
      if (tabla == 'incidencias') ...{'estado': 'abierta', 'resolucion': ''},
    });
  });

  @override
  Future<void> actualizar(String tabla, String id, Fila fila) =>
      _hacer('actualizar $tabla', () => tablas[tabla]!.firstWhere((f) => f['id'] == id).addAll(fila));

  @override
  Future<dynamic> rpc(String f, Fila a) => _hacer('$f ${a['accion'] ?? ''}'.trim(), () {
    if (f == 'registrar_dispositivo') return tokens.add(a['token']);
    if (f == 'leer_avisos') {
      for (final n in tablas['notificaciones']!) {
        if ('${n['creado_en']}'.compareTo(a['hasta']) <= 0) n['leida_en'] = a['hasta'];
      }
      return;
    }
    final v = tablas['viajes']!.firstWhere((v) => v['id'] == a['viaje']);
    if (f == 'asignar_viaje') v.addAll({'estado': 'asignado', 'chofer_id': a['chofer'], 'camion_id': a['camion']});
    if (a['accion'] == 'cancelar') v.addAll({'estado': 'cancelado', 'chofer_id': null, 'camion_id': null});
  });

  @override
  Future<Map<String, List<Fila>>> leerTodo() async {
    if (!red) throw const ErrorRed();
    return {
      for (final t in tablas.entries) t.key: [for (final f in t.value) Fila.of(f)],
    };
  }

  final archivos = <String, Uint8List>{};
  @override
  Future<void> subir(String ruta, Uint8List b) => _hacer('subir', () => archivos[ruta] = b);
  @override
  Future<void> borrar(String ruta) => _hacer('borrar', () => archivos.remove(ruta));
  @override
  Future<Uint8List> descargar(String ruta) async => archivos[ruta] ?? (throw const ErrorServidor('archivo'));
  @override
  void escuchar(void Function() f) {}
  @override
  void dejarDeEscuchar() {}
}

class PushFalso implements Push {
  final olvidos = <int>[];
  bool falla = false;
  final cambio = StreamController<void>.broadcast();
  @override
  Future<String> registrar() async => falla ? throw const ErrorRed() : 'telefono-de-prueba';
  @override
  Stream<void> get renovado => cambio.stream;
  @override
  Stream<void> get recibido => const Stream.empty();
  @override
  Future<bool> pedirPermiso() async => true;
  @override
  Future<void> olvidar() async => olvidos.add(1);
}

/// Los tests usan una fuente de cuadrados, más ancha que la real: con Barlow se ve si algo no cabe.
Future<void> cargarFuentes() async {
  final f = FontLoader('Barlow');
  for (final peso in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    f.addFont(rootBundle.load('assets/fonts/Barlow-$peso.ttf'));
  }
  await f.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(cargarFuentes);
  late ServidorFalso s;
  late Almacen a;
  late Nube nube;
  final avisos = <String>[];

  /// Como abrir la app: servicio, almacén y cola nuevos, con lo guardado en el teléfono.
  Future<void> abrirApp() async {
    final c = ServicioCuentasNube(s);
    cuentas = c;
    a = Almacen();
    nube = a.nube = Nube(s, c, a, reintento: null)..alAvisar = avisos.add;
    await a.cargar();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    avisos.clear();
    s = ServidorFalso();
    await abrirApp();
    await cuentas.iniciarSesion('rosa', 'clave12345');
  });

  Viaje viaje() => Viaje(
    codigo: a.siguienteCodigo,
    cliente: 'Agro',
    origen: 'A',
    destino: 'B',
    salidaEn: DateTime(2027, 1, 2, 8),
    llegadaEn: DateTime(2027, 1, 2, 12),
    peso: 3,
    precio: 900,
    moneda: 'CUP',
  );

  test('iniciar sesión descarga los datos y cerrarla no deja nada en el teléfono', () async {
    expect(cuentas.usuarioActual!.nombre, 'Rosa Gil');
    expect(cuentas.empresaActual!.moneda, 'CUP');
    expect(a.choferes.single.completo, 'Ana Gil');
    expect(a.flotaDemo, isFalse);
    await cuentas.cerrarSesion();
    expect(cuentas.usuarioActual, isNull);
    expect((await SharedPreferences.getInstance()).getString('fleetora.nube'), isNot(contains('Ana')));
  });

  test('un error del servidor o de la red se convierte en su mensaje', () async {
    await cuentas.cerrarSesion();
    Matcher falla(String m) => throwsA(isA<ErrorCuenta>().having((e) => e.mensaje, 'mensaje', m));
    await expectLater(cuentas.iniciarSesion('rosa', 'mala'), falla(kErrorCredenciales));
    s.red = false;
    await expectLater(cuentas.iniciarSesion('rosa', 'clave12345'), falla(kErrorConexion));
    expect(cuentas.usuarioActual, isNull);
  });

  test('sin conexión se trabaja igual, sobrevive a cerrar la app y se envía en orden', () async {
    s.red = false;
    final agro = Cliente(nombre: 'Agro');
    a.guardarCliente(agro);
    final camion = Camion(matricula: 'T-1', marca: '', modelo: '', anio: 2020, tipo: 'Rígido', capacidad: 5);
    a.guardarCamion(camion);
    final v = viaje();
    a.crearViaje(v);
    a.asignar(v, a.choferes.single, camion);
    await nube.sincronizar();
    expect(nube.enLinea, isFalse);
    expect(nube.cola, hasLength(5));
    expect(a.viaje(v.id).estado, EstadoViaje.asignado);
    await a.guardarAhora();

    await abrirApp();
    expect(nube.cola, hasLength(5));
    expect(a.viaje(v.id).chofer, 'Ana Gil');
    s.red = true;
    await nube.sincronizar();
    expect(s.hecho, [
      'insertar clientes',
      'insertar camiones',
      'insertar viajes',
      'insertar viajes_precio',
      'asignar_viaje',
    ]);
    expect(nube.cola, isEmpty);
    expect(nube.enLinea, isTrue);
    // El código definitivo lo pone el servidor; el viaje se sigue encontrando por su id.
    expect(a.viaje(v.id).codigo, 'TRP-0009');
    expect(a.viaje(v.id).precio, 900);
    expect(a.viaje(v.id).camion, 'T-1');
    expect(a.viaje(v.id).salida, '02/01 08:00');
  });

  test('si se pierde la respuesta, reenviar no duplica ni da error', () async {
    s.perderRespuesta = true;
    a.guardarCliente(Cliente(nombre: 'Agro'));
    await nube.sincronizar();
    expect(nube.cola, hasLength(1));
    s.red = true;
    await nube.sincronizar();
    expect(nube.cola, isEmpty);
    expect(a.clientes, hasLength(1));
    expect(avisos, isEmpty);
  });

  test('lo que el servidor rechaza se avisa y se deshace, conservando los objetos abiertos', () async {
    final c = Cliente(nombre: 'Agro');
    a.guardarCliente(c);
    await nube.sincronizar();
    s.rechazar = 'no_autorizado';
    a.guardarCliente(c..nombre = 'Otro');
    await nube.sincronizar();
    expect(avisos, ['No tienes permiso para hacer eso']);
    expect(nube.cola, isEmpty);
    expect(identical(a.clientes.single, c), isTrue);
    expect(c.nombre, 'Agro');
  });

  test('una cuenta desactivada pierde el acceso en la siguiente sincronización', () async {
    var expulsada = false;
    nube.alExpulsar = () => expulsada = true;
    s.tablas['perfiles']!.clear();
    await nube.sincronizar();
    expect(expulsada, isTrue);
    expect(cuentas.usuarioActual, isNull);
    expect(s.sesion, isNull);
  });

  test('un viaje que ya no llega (reasignado) no rompe la pantalla que lo tenía abierto', () async {
    a.guardarCliente(Cliente(nombre: 'Agro'));
    final v = viaje();
    a.crearViaje(v);
    await nube.sincronizar();
    s.tablas['viajes']!.clear();
    await nube.sincronizar();
    expect(a.viajes, isEmpty);
    expect(a.viaje(v.id).destino, 'B');
  });

  test('las fotos se suben antes que el registro que las usa y se pueden leer', () async {
    a.guardarCliente(Cliente(nombre: 'Agro'));
    final v = viaje();
    a.crearViaje(v);
    a.reportarIncidencia(v, 'Avería', 'Pinchazo', foto: Uint8List.fromList([1, 2, 3]), latitud: 22.5, longitud: -80);
    await nube.sincronizar();
    expect(s.hecho.skip(3), ['subir', 'insertar incidencias']);
    final i = a.incidencias.single;
    expect(i.fotoRuta, startsWith('$empresa/viajes/${v.id}/'));
    expect(a.incidenciaActiva(v), i);
    expect(await nube.foto(i.fotoRuta!), [1, 2, 3]);
  });

  /// Dibuja cada pantalla con ancho de móvil; un fallo o un desborde hace fallar el test.
  Future<void> dibujar(WidgetTester t, List<Widget> pantallas) async {
    await t.binding.setSurfaceSize(const Size(360, 2400));
    for (final p in pantallas) {
      await t.pumpWidget(MaterialApp(key: UniqueKey(), home: p));
      await t.pump(const Duration(milliseconds: 500));
      expect(t.takeException(), isNull, reason: '${p.runtimeType}');
      expect(find.textContaining('imulad'), findsNothing, reason: '${p.runtimeType}');
    }
    await t.pumpWidget(const SizedBox());
  }

  testWidgets('las pantallas se dibujan con datos de la nube y con la empresa vacía', (t) async {
    final anterior = almacen;
    almacen = a;
    addTearDown(() => almacen = anterior);
    await dibujar(t, const [AdDashboard(), AdViajes(), AdIncidencias(), AdGastos(), AdMas(), AdPerfil(), AdClientes()]);
    final camion = Camion(matricula: 'T-1', marca: '', modelo: '', anio: 2020, tipo: 'Rígido', capacidad: 5);
    a.guardarCliente(Cliente(nombre: 'Agro'));
    a.guardarCamion(camion);
    final v = viaje();
    a.crearViaje(v);
    await nube.sincronizar();
    await dibujar(t, [AdAsignar(v.id), AdCancelar(v.id), AdDetalle(v.id)]);
    a.asignar(v, a.choferes.single, camion);
    a.reportarIncidencia(v, 'Avería', 'Pinchazo');
    a.registrarGasto(v, categoria: 'Peaje', importe: 5, moneda: 'CUP', fecha: '29/12/2026');
    await nube.sincronizar();
    await dibujar(t, [
      const PantallaAvisos(),
      const AdDashboard(),
      const AdViajes(),
      const AdCamiones(),
      const AdChoferes(),
      const AdIncidencias(), //
      const AdGastos(), AdDetalle(v.id), AdRevisar(v.id), AdIncidenciaDetalle(a.incidencias.single),
      AdCamionDetalle(camion), AdCamionForm(camion: camion), AdChoferDetalle(a.choferes.single),
      AdChoferForm(chofer: a.choferes.single), EditarPerfil(a.admin), const ChSinConexion(),
    ]);

    // El mismo viaje, visto por su chofer y sin conexión.
    await cuentas.cerrarSesion();
    s.yo = ana;
    await cuentas.iniciarSesion('ana', 'clave12345');
    s.red = false;
    a.aceptar(a.viaje(v.id));
    a.iniciar(a.viaje(v.id));
    await nube.sincronizar();
    expect(nube.cola, hasLength(2));
    await dibujar(t, [
      const PantallaConfirmarCorreo(),
      PantallaCompartirCodigo(
        CodigoAcceso(codigo: 'ABCDEF', tipo: TipoCodigo.activacion, usuarioId: ana, venceEn: DateTime(2027)),
      ),
      const PantallaAvisos(),
      const ChInicio(),
      const ChViajes(),
      const ChHistorial(),
      const ChPerfil(),
      const ChSinConexion(), //
      ChDetalle(v.id), ChProgreso(v.id), ChEntrega(v.id), ChIncidencia(v.id), ChGasto(v.id),
      EditarPerfil(a.choferActual), const PantallaLogin(), const PantallaRecuperar(),
    ]);
    await t.pumpWidget(const MaterialApp(home: ChInicio()));
    expect(find.text(tr('Sin conexión')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('confirmar el correo desde el panel', (t) async {
    final anterior = almacen;
    almacen = a;
    addTearDown(() => almacen = anterior);
    await t.binding.setSurfaceSize(const Size(360, 1400));
    await t.pumpWidget(const MaterialApp(home: AdDashboard()));
    await t.tap(find.text(tr('Confirma tu correo')));
    await t.pumpAndSettle();
    expect(s.hecho.last, 'pedir_confirmacion');

    await t.enterText(find.byType(TextField), 'ABCXYZ');
    await t.tap(find.text(tr('Confirmar')));
    await t.pumpAndSettle();
    expect(find.text(tr(kErrorCodigoNoExiste)), findsOneWidget);
    await t.enterText(find.byType(TextField), 'ABCDEF');
    await t.tap(find.text(tr('Confirmar')));
    await t.pumpAndSettle();
    expect(t.widgetList<Text>(find.byType(Text)).map((x) => x.data), contains(tr('Panel operativo')));
    expect(find.text(tr('Confirma tu correo')), findsNothing);

    // Al cambiar de correo hay que confirmarlo otra vez.
    await cuentas.actualizarContacto(dueno, telefono: '+5350000099', correo: 'otra@fleetora.test');
    expect(cuentas.usuarioActual!.correoConfirmado, isFalse);
    // Si ya se confirmó desde otro teléfono, el aviso desaparece.
    await expectLater(cuentas.enviarConfirmacion(), throwsA(isA<ErrorCuenta>()));
    expect(cuentas.usuarioActual!.correoConfirmado, isTrue);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1)); // deja terminar el guardado en el teléfono
  });

  testWidgets('recuperar la contraseña por correo pasa a pedir el código', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 1400));
    await t.pumpWidget(const MaterialApp(home: PantallaRecuperar()));
    await t.enterText(find.byType(TextField), 'rosa@fleetora.test');
    await t.tap(find.text(tr('Enviar código')));
    await t.pumpAndSettle();
    expect(s.hecho.last, 'pedir_restablecimiento');
    expect(find.text(tr('Revisa tu correo')), findsOneWidget);
    expect(find.text(tr('Cambiar contraseña')), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  Fila nota(int n, String tipo, Fila datos, [String? viaje]) => {
    'id': 'n$n', 'tipo': tipo, 'datos': datos, 'viaje_id': viaje, 'leida_en': null, //
    'creado_en': '2026-12-29T10:00:0$n.123456+00:00',
  };

  testWidgets('los avisos se cuentan, se abren, se marcan como leídos y se conservan', (t) async {
    final anterior = almacen;
    almacen = a;
    addTearDown(() => almacen = anterior);
    a.guardarCliente(Cliente(nombre: 'Agro'));
    final v = viaje();
    a.crearViaje(v);
    a.reportarIncidencia(v, 'Avería', 'Pinchazo');
    await nube.sincronizar();
    s.tablas['notificaciones']!.addAll([
      nota(1, 'viajeAceptado', {'codigo': 'TRP-0009', 'chofer': 'Ana Gil', 'nota': ''}, v.id),
      nota(2, 'incidencia', {'codigo': 'TRP-0009', 'tipo': 'Avería', 'incidencia': a.incidencias.single.id}, v.id),
      nota(3, 'tipoFuturo', {}),
    ]);
    await nube.sincronizar();
    expect(a.avisosSinLeer, 3);
    expect(avisos.single, startsWith(tr('Aviso')));
    expect(a.avisos.last.detalle, 'TRP-0009 · Ana Gil');
    expect(destinoDe(a.avisos[1]), isA<AdIncidenciaDetalle>());
    expect(destinoDe(a.avisos[2]), isA<AdDetalle>());
    expect(destinoDe(a.avisos[0]), isNull);

    await t.binding.setSurfaceSize(const Size(360, 1400));
    await t.pumpWidget(const MaterialApp(home: AdDashboard()));
    expect(find.text('3'), findsOneWidget);
    await t.tap(find.byIcon(Icons.notifications_none));
    await t.pumpAndSettle();
    expect(find.text(tr('Viaje aceptado')), findsOneWidget);
    expect(t.takeException(), isNull);
    expect(a.avisosSinLeer, 0);
    await nube.sincronizar();
    expect(s.hecho.last, 'leer_avisos');
    expect(s.tablas['notificaciones']!.where((n) => n['leida_en'] == null), isEmpty);
    await t.tap(find.text(tr('Viaje aceptado')));
    await t.pumpAndSettle();
    expect(find.byType(AdDetalle), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    // Fuera del reloj falso: al abrir se lee del disco el paquete de idioma.
    await t.runAsync(() async {
      await a.guardarAhora();
      await abrirApp();
    });
    expect(a.avisos.map((x) => x.id), ['n3', 'n2', 'n1']);
    expect(a.avisosSinLeer, 0);
  });

  test('el teléfono se registra para los push, reintenta si falla y se olvida al salir', () async {
    final p = PushFalso()..falla = true;
    nube.push = p;
    s.tablas['perfiles']!.first['idioma'] = 'fr';
    await nube.sincronizar();
    await pumpEventQueue();
    expect(s.tokens, isEmpty);
    expect(s.tablas['perfiles']!.first['idioma'], a.idioma);
    p.falla = false;
    await nube.sincronizar();
    await pumpEventQueue();
    await nube.sincronizar();
    await pumpEventQueue();
    expect(s.tokens, hasLength(1));
    p.cambio.add(null);
    await pumpEventQueue();
    expect(s.tokens, hasLength(2));
    await cuentas.cerrarSesion();
    expect(p.olvidos, hasLength(1));
    await cuentas.iniciarSesion('rosa', 'clave12345');
    await pumpEventQueue();
    expect(s.tokens, hasLength(3));
  });

  test('fechas escritas a mano', () {
    expect(fechaIso('5/1/2027'), '2027-01-05');
    expect(leerFecha('31/02/2027'), isNull);
    expect(fechaIso(''), isNull);
    expect(nuevoId(), matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
  });
}

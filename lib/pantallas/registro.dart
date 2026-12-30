// Pantalla: Crear empresa. Paso 1: datos de la empresa (nombre, país, sede, moneda y
// zona horaria). Paso 2: datos del Propietario, que será el único administrador.
// Al elegir el país se cargan sus provincias y municipios, la zona horaria, la moneda
// y el prefijo telefónico.
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../datos/almacen.dart';
import '../datos/modelos.dart';
import '../datos/paises.dart';
import '../idiomas/idioma.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/perfil.dart';
import 'admin/panel.dart';

class PantallaRegistro extends StatefulWidget {
  const PantallaRegistro({super.key});

  @override
  State<PantallaRegistro> createState() => _PantallaRegistroState();
}

class _PantallaRegistroState extends State<PantallaRegistro> {
  final _empresa = TextEditingController();
  final _nombre = TextEditingController();
  final _correo = TextEditingController();
  final _telefono = TextEditingController();
  final _clave = TextEditingController();
  final _clave2 = TextEditingController();
  Uint8List? _foto;
  int _paso = 1;

  /// Null hasta que se elige el país.
  Sede? _sede;

  @override
  void dispose() {
    for (final t in [_empresa, _nombre, _correo, _telefono, _clave, _clave2]) {
      t.dispose();
    }
    super.dispose();
  }

  void _elegirPais(String nombre) {
    final anterior = _sede;
    if (anterior == null) {
      _telefono.text = '${pais(nombre).prefijo} ';
    } else {
      ajustarPrefijo(_telefono, anterior.pais, nombre);
    }
    setState(() => _sede = sedeDePais(nombre).copyWith(direccion: anterior?.direccion));
  }

  void _cambiarSede(Sede nueva) {
    if (nueva.pais != _sede!.pais) ajustarPrefijo(_telefono, _sede!.pais, nueva.pais);
    setState(() => _sede = nueva);
  }

  void _siguiente() {
    if (_empresa.text.trim().isEmpty) {
      aviso(context, 'Escribe el nombre de la empresa');
      return;
    }
    if (_sede == null) {
      aviso(context, 'Elige el país de la empresa');
      return;
    }
    if (_sede!.municipio.trim().isEmpty) {
      aviso(context, 'Indica el municipio de la sede');
      return;
    }
    setState(() => _paso = 2);
  }

  Future<void> _crear() async {
    final sede = _sede!;
    if (_nombre.text.trim().isEmpty) {
      aviso(context, 'Escribe tu nombre');
      return;
    }
    final telefono = telefonoOVacio(_telefono.text, prefijo: pais(sede.pais).prefijo);
    final correo = correoOVacio(_correo.text);
    final error = validarContacto(telefono: telefono, correo: correo) ?? validarClave(_clave.text, _clave2.text);
    if (error != null) {
      aviso(context, error);
      return;
    }
    final ok = await intentar(
      context,
      () => cuentas.crearEmpresa(
        nombreEmpresa: _empresa.text,
        sede: sede,
        nombre: _nombre.text,
        telefono: telefono,
        correo: correo,
        clave: _clave.text,
      ),
    );
    if (!ok || !mounted) return;
    if (_foto != null) almacen.guardarPerfil(almacen.admin, documento: '', foto: _foto);
    irA(context, const AdDashboard());
    aviso(context, 'Empresa creada. ¡Bienvenido a Fleetora!');
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return PopScope(
      // En el paso 2, "atrás" vuelve al paso 1 sin perder lo escrito.
      canPop: _paso == 1,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) setState(() => _paso = 1);
      },
      child: Pantalla(
        titulo: 'Crear empresa',
        subtitulo: _paso == 1 ? 'Paso 1 de 2 · Datos de la empresa' : 'Paso 2 de 2 · Tus datos (Propietario)',
        atras: true,
        contenido: (context) => _paso == 1 ? _paso1() : _paso2(),
      ),
    );
  }

  List<Widget> _paso1() {
    final sede = _sede;
    return [
      Campo('Nombre de la empresa', control: _empresa, ayuda: 'Transportes del Norte'),
      Text(tr('¿En qué país opera tu flota?'), style: estilo(18, FontWeight.w700)),
      const TextoGris(
        'Según el país se cargan sus provincias y municipios, la zona horaria y la moneda. '
        'Podrás cambiarlas después.',
      ),
      SelectorPais(elegido: sede?.pais, alElegir: _elegirPais),
      if (sede != null) ...[
        const Seccion('Sede de la flota'),
        CamposSede(key: ValueKey(sede.pais), sede: sede, alCambiar: _cambiarSede),
      ],
      BotonPrincipal('Siguiente', _siguiente, icono: Icons.arrow_forward),
    ];
  }

  List<Widget> _paso2() => [
    Tarjeta(
      child: Fila(
        icono: Icons.business,
        titulo: _empresa.text.trim(),
        detalle: '${tr(_sede!.pais)} · ${_sede!.moneda} · ${tr(nombreZona(_sede!.zonaHoraria))}',
      ),
    ),
    const TextoGris('Serás el Propietario: el único administrador de la empresa.'),
    SelectorFoto(
      foto: _foto,
      iniciales: _nombre.text.trim().isEmpty ? '?' : iniciales(_nombre.text),
      alCambiar: (f) => setState(() => _foto = f),
    ),
    Campo('Nombre y apellidos', control: _nombre, alCambiar: (_) => setState(() {})),
    const TextoGris('Teléfono y/o correo: al menos uno. Con él iniciarás sesión.'),
    Campo('Teléfono', control: _telefono, teclado: TextInputType.phone),
    Campo('Correo', control: _correo, ayuda: 'nombre@empresa.com', teclado: TextInputType.emailAddress),
    CampoClave('Contraseña', control: _clave),
    CampoClave('Repetir contraseña', control: _clave2, alEnviar: _crear),
    BotonPrincipal('Crear empresa', _crear, icono: Icons.check),
    BotonSecundario('Volver al paso 1', () => setState(() => _paso = 1)),
    const TextoGris('Los choferes se unen después con un código de activación que generas tú.', centrado: true),
  ];
}

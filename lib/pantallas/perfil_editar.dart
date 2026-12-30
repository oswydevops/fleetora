// Pantalla: Editar perfil (la usan el Propietario y el chofer).
// Los dos: foto, nombre y apellidos, documento de identidad (según el país), teléfono y correo.
// Propietario, debajo: nombre de la empresa, provincia, municipio, dirección, moneda y unidades.
// Chofer, debajo: su domicilio; la empresa (nombre y dirección) solo se ve: la cambia el Propietario.
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../datos/almacen.dart';
import '../datos/modelos.dart';
import '../datos/paises.dart';
import '../idiomas/idioma.dart';
import '../widgets/comunes.dart';
import '../widgets/perfil.dart';

/// Unidades de distancia y peso que puede elegir la empresa.
const kUnidades = ['km · kg', 'mi · lb'];

class EditarPerfil extends StatefulWidget {
  const EditarPerfil(this.cuenta, {super.key, this.barra});
  final Cuenta cuenta;
  final Widget? barra;

  @override
  State<EditarPerfil> createState() => _EditarPerfilState();
}

class _EditarPerfilState extends State<EditarPerfil> {
  late final _correo = TextEditingController(text: widget.cuenta.correo);
  late final _telefono = TextEditingController(text: widget.cuenta.telefono);
  late Uint8List? _foto = widget.cuenta.foto;
  late final _nombre = TextEditingController(text: _admin?.nombrePila ?? _chofer?.nombre);
  late final _apellidos = TextEditingController(text: _admin?.apellidos ?? _chofer?.apellidos);
  late final _documento = TextEditingController(text: _admin?.documento ?? _chofer?.documento);

  // Solo del Propietario: la empresa.
  late final _empresa = TextEditingController(text: _admin?.empresa.nombre);
  late Sede _sede = widget.cuenta.sede;
  String _unidades = almacen.ajustes['unidades'] ?? kUnidades.first;

  // Solo del chofer: su domicilio.
  late Sede _domicilio = _chofer?.domicilio ?? domicilioInicial(widget.cuenta.sede);

  Administrador? get _admin => widget.cuenta is Administrador ? widget.cuenta as Administrador : null;
  Chofer? get _chofer => widget.cuenta is Chofer ? widget.cuenta as Chofer : null;

  /// País de la empresa: decide el prefijo, el documento y las provincias.
  Pais get _pais => pais(_sede.pais);

  @override
  void dispose() {
    for (final t in [_correo, _telefono, _empresa, _nombre, _apellidos, _documento]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    final admin = _admin, chofer = _chofer;
    final nombre = _nombre.text.trim(), apellidos = _apellidos.text.trim();
    if (nombre.isEmpty || apellidos.isEmpty) return aviso(context, 'Completa nombre y apellidos');

    // El chofer tiene que tener documento y domicilio; para el Propietario el documento es opcional,
    // pero si lo escribe tiene que tener la forma de su país.
    if (chofer != null) {
      final datos = errorDatosChofer(_pais, _documento.text, _domicilio);
      if (datos != null) return aviso(context, datos);
    } else if (_documento.text.trim().isNotEmpty) {
      final error = _pais.documento.validar(_documento.text);
      if (error != null) return aviso(context, tr(error, {'documento': tr(_pais.documento.etiqueta)}));
    }

    final telefono = telefonoOVacio(_telefono.text, prefijo: _pais.prefijo);
    final correo = correoOVacio(_correo.text);
    final error = validarContacto(telefono: telefono, correo: correo);
    if (error != null) return aviso(context, error);

    if (admin != null) {
      if (_empresa.text.trim().isEmpty) return aviso(context, 'Escribe el nombre de la empresa');
      if (_sede.municipio.trim().isEmpty) return aviso(context, 'Indica el municipio de la sede');
    }

    final id = widget.cuenta.usuarioId;
    if (id == null) return;
    final ok = await intentar(
      context,
      () => cuentas.actualizarContacto(id, nombre: nombre, apellidos: apellidos, telefono: telefono, correo: correo),
    );
    if (!ok || !mounted) return;
    almacen.guardar(() {
      if (admin != null) {
        admin.separarNombre(nombre, apellidos);
        admin.empresa.nombre = _empresa.text.trim();
        admin.sede = _sede; // guarda la empresa entera
        if (almacen.ajustes['unidades'] != _unidades) almacen.cambiarUnidades(_unidades);
      }
      if (chofer != null) {
        chofer
          ..nombre = nombre
          ..apellidos = apellidos;
      }
    });
    almacen.guardarPerfil(
      widget.cuenta,
      documento: normalizarDocumento(_documento.text),
      domicilio: chofer == null ? null : _domicilio,
      foto: _foto,
    );
    aviso(context, 'Perfil actualizado');
    volver(context);
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final c = widget.cuenta;
    final doc = _pais.documento;
    return Pantalla(
      titulo: 'Editar perfil',
      subtitulo: c.nombreCompleto,
      atras: true,
      barra: widget.barra,
      contenido: (context) => [
        SelectorFoto(foto: _foto, iniciales: iniciales(c.nombreCompleto), alCambiar: (f) => setState(() => _foto = f)),
        const Seccion('Tus datos'),
        Par(Campo('Nombre', control: _nombre), Campo('Apellidos', control: _apellidos)),
        Campo(
          _admin != null ? tr('{documento} (opcional)', {'documento': tr(doc.etiqueta)}) : doc.etiqueta,
          control: _documento,
          ayuda: tr(doc.ayuda),
        ),
        const TextoGris('Teléfono y/o correo: al menos uno. Son los datos con los que inicias sesión.'),
        Campo('Teléfono', control: _telefono, teclado: TextInputType.phone),
        Campo('Correo', control: _correo, teclado: TextInputType.emailAddress),
        if (_admin != null) ...[
          const Seccion('Empresa'),
          Campo('Nombre de la empresa', control: _empresa),
          CamposSede(sede: _sede, edicionEmpresa: true, alCambiar: (s) => setState(() => _sede = s)),
          Selector(
            'Unidades de distancia y peso',
            valor: _unidades,
            opciones: kUnidades,
            alCambiar: (v) => setState(() => _unidades = v),
          ),
          TextoGris(tr('País: {pais}. La zona horaria se ajusta sola según la provincia.', {'pais': tr(_sede.pais)})),
        ],
        if (_chofer != null) ...[
          const Seccion('Tu domicilio'),
          CamposSede(sede: _domicilio, domicilio: true, alCambiar: (d) => setState(() => _domicilio = d)),
          const Seccion('Tu empresa'),
          const TextoGris('Solo el Propietario de la empresa puede cambiar estos datos.'),
          _SoloLectura('Empresa', cuentas.empresaActual?.nombre ?? '—'),
          _SoloLectura('Dirección de la empresa', _sede.resumenSinPais),
        ],
        BotonPrincipal('Guardar cambios', _guardar, icono: Icons.check),
        BotonSecundario('Cancelar', () => volver(context)),
      ],
    );
  }
}

/// Campo apagado que solo muestra un dato.
class _SoloLectura extends StatefulWidget {
  const _SoloLectura(this.etiqueta, this.valor);
  final String etiqueta, valor;

  @override
  State<_SoloLectura> createState() => _SoloLecturaState();
}

class _SoloLecturaState extends State<_SoloLectura> {
  late final _control = TextEditingController(text: widget.valor);

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Campo(widget.etiqueta, control: _control, soloLectura: true, lineas: null);
}

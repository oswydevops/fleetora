// Piezas de los formularios de cuenta: foto de perfil y sede (país, provincia,
// municipio, dirección, zona horaria y moneda).
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/almacen.dart';
import '../datos/modelos.dart';
import '../idiomas/idioma.dart';
import '../datos/paises.dart';
import '../tema.dart';
import 'comunes.dart';

/// Pide una foto (galería o cámara). [actual] permite quitarla. Devuelve [actual] si se cancela.
Future<Uint8List?> elegirFoto(
  BuildContext context, {
  Uint8List? actual,
  double lado = 1600,
  int calidad = 75,
  CameraDevice camara = CameraDevice.rear,
}) async {
  Widget opcion(BuildContext context, IconData icono, String texto, String valor, [Color color = C.texto]) => ListTile(
    leading: Icon(icono, color: color),
    title: Text(tr(texto), style: estilo(15, FontWeight.w600, color)),
    onTap: () => Navigator.of(context).pop(valor),
  );
  final origen = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: C.tarjeta,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            opcion(context, Icons.photo_library_outlined, 'Elegir de la galería', 'galeria'),
            opcion(context, Icons.photo_camera_outlined, 'Tomar foto', 'camara'),
            if (actual != null) opcion(context, Icons.delete_outline, 'Quitar foto', 'quitar', C.rojo),
          ],
        ),
      ),
    ),
  );
  if (origen == null) return actual;
  if (origen == 'quitar') return null;
  try {
    final imagen = await ImagePicker().pickImage(
      source: origen == 'camara' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: lado,
      maxHeight: lado,
      imageQuality: calidad,
      preferredCameraDevice: camara,
    );
    return imagen == null ? actual : await imagen.readAsBytes();
  } catch (_) {
    if (context.mounted) {
      aviso(context, origen == 'camara' ? 'No se pudo abrir la cámara' : 'No se pudo abrir la galería');
    }
    return actual;
  }
}

/// Botón para adjuntar una foto a un reporte, un gasto o una entrega.
class BotonAdjunto extends StatelessWidget {
  const BotonAdjunto(this.texto, {super.key, required this.foto, required this.alCambiar});
  final String texto;
  final Uint8List? foto;
  final ValueChanged<Uint8List?> alCambiar;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final puesta = foto != null;
    return Bloque(espacio: 8, [
      BotonSecundario(
        puesta ? 'Foto adjunta' : texto,
        () async => alCambiar(await elegirFoto(context, actual: foto)),
        icono: puesta ? Icons.check : Icons.photo_camera_outlined,
        color: puesta ? C.verde : C.texto,
      ),
      if (puesta)
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.memory(foto!, height: 140, width: double.infinity, fit: BoxFit.cover),
        ),
    ]);
  }
}

/// Foto guardada en el servidor, por su ruta. Si no hay, muestra [vacia].
class FotoGuardada extends StatefulWidget {
  FotoGuardada(this.titulo, this.ruta, {this.vacia = 'Sin foto'}) : super(key: ValueKey(ruta));
  final String titulo, vacia;
  final String? ruta;

  @override
  State<FotoGuardada> createState() => _FotoGuardadaState();
}

class _FotoGuardadaState extends State<FotoGuardada> {
  late final Future<Uint8List?> _foto = widget.ruta == null
      ? Future.value()
      : almacen.nube?.foto(widget.ruta!) ?? Future.value();

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return FutureBuilder(
      future: _foto,
      builder: (context, s) {
        final bytes = s.data;
        final detalle = s.connectionState != ConnectionState.done ? 'Cargando…' : (bytes == null ? widget.vacia : '');
        return Tarjeta(
          child: Bloque(espacio: 10, [
            Fila(icono: Icons.photo_camera_outlined, titulo: widget.titulo, detalle: detalle),
            if (bytes != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.memory(bytes, width: double.infinity, fit: BoxFit.fitWidth),
              ),
          ]),
        );
      },
    );
  }
}

/// Foto de perfil editable: al tocarla se elige de la galería, se toma con la cámara o se quita.
class SelectorFoto extends StatelessWidget {
  const SelectorFoto({super.key, required this.foto, required this.iniciales, required this.alCambiar});
  final Uint8List? foto;
  final String iniciales;
  final ValueChanged<Uint8List?> alCambiar;

  Future<void> _elegir(BuildContext context) async {
    final nueva = await elegirFoto(context, actual: foto, lado: 512, calidad: 85, camara: CameraDevice.front);
    if (nueva != foto) alCambiar(nueva);
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Center(
      child: Column(
        spacing: 8,
        children: [
          GestureDetector(
            onTap: () => _elegir(context),
            child: Stack(
              children: [
                Avatar(iniciales, radio: 46, foto: foto),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: C.naranja,
                      shape: BoxShape.circle,
                      border: Border.all(color: C.fondo, width: 3),
                    ),
                    child: const Icon(Icons.photo_camera, size: 16, color: C.sobreNaranja),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _elegir(context),
            child: Text(
              tr(foto == null ? 'Añadir foto de perfil' : 'Cambiar foto'),
              style: estilo(13, FontWeight.w700, C.naranja),
            ),
          ),
        ],
      ),
    );
  }
}

/// Campos de la sede: país → provincia/estado → municipio, dirección, zona horaria y moneda.
/// Al cambiar de país se proponen su zona horaria y su moneda; ambas se pueden cambiar.
class CamposSede extends StatefulWidget {
  const CamposSede({
    super.key,
    required this.sede,
    required this.alCambiar,
    this.domicilio = false,
    this.edicionEmpresa = false,
  });
  final Sede sede;
  final ValueChanged<Sede> alCambiar;

  /// Domicilio de un chofer: el país es el de su empresa (no se elige) y no lleva zona horaria ni moneda.
  final bool domicilio;

  /// Datos de la empresa en "Editar perfil": el país no se cambia (decide provincias, documento y
  /// prefijo) y la zona horaria sigue a la provincia; sí se elige la moneda.
  final bool edicionEmpresa;

  @override
  State<CamposSede> createState() => _CamposSedeState();
}

class _CamposSedeState extends State<CamposSede> {
  late final _direccion = TextEditingController(text: widget.sede.direccion);
  late final _otro = TextEditingController(text: _enLista ? '' : widget.sede.municipio);
  late bool _escribiendoOtro = !_enLista;

  bool get _enLista {
    final s = widget.sede;
    return pais(s.pais).provincia(s.provincia).municipios.contains(s.municipio);
  }

  @override
  void dispose() {
    _direccion.dispose();
    _otro.dispose();
    super.dispose();
  }

  void _cambiarPais(String nombre) {
    _escribiendoOtro = false;
    _otro.clear();
    widget.alCambiar(sedeDePais(nombre).copyWith(direccion: widget.sede.direccion));
  }

  void _cambiarProvincia(String nombre) {
    final prov = pais(widget.sede.pais).provincia(nombre);
    _escribiendoOtro = false;
    _otro.clear();
    widget.alCambiar(
      widget.sede.copyWith(provincia: prov.nombre, municipio: prov.municipios.first, zonaHoraria: prov.zonaHoraria),
    );
  }

  void _cambiarMunicipio(String nombre) {
    setState(() => _escribiendoOtro = nombre == kOtroMunicipio);
    widget.alCambiar(widget.sede.copyWith(municipio: _escribiendoOtro ? _otro.text.trim() : nombre));
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final s = widget.sede;
    final p = pais(s.pais);
    final prov = p.provincia(s.provincia);
    final zonas = {...p.zonas.keys, s.zonaHoraria}.toList();
    final monedas = {...kMonedas, s.moneda}.toList();
    // Las claves obligan a los desplegables a mostrar el valor nuevo cuando cambia el país o la provincia.
    return Bloque(espacio: 14, [
      if (!widget.domicilio && !widget.edicionEmpresa)
        Selector(
          'País',
          key: ValueKey('pais-${s.pais}'),
          valor: p.nombre,
          opciones: [for (final x in kPaises) x.nombre],
          alCambiar: _cambiarPais,
        ),
      Selector(
        '${p.etiquetaProvincia}@division',
        key: ValueKey('prov-${s.pais}-${s.provincia}'),
        valor: prov.nombre,
        opciones: [for (final x in p.provincias) x.nombre],
        alCambiar: _cambiarProvincia,
      ),
      Selector(
        p.etiquetaMunicipio,
        key: ValueKey('mun-${s.pais}-${s.provincia}-$_escribiendoOtro'),
        valor: _escribiendoOtro ? kOtroMunicipio : s.municipio,
        opciones: [...prov.municipios, kOtroMunicipio],
        alCambiar: _cambiarMunicipio,
      ),
      if (_escribiendoOtro)
        Campo(
          p.etiquetaMunicipio == 'Municipio' ? 'Nombre del municipio' : 'Nombre de la ciudad',
          control: _otro,
          alCambiar: (t) => widget.alCambiar(widget.sede.copyWith(municipio: t.trim())),
        ),
      Campo(
        widget.domicilio ? 'Dirección' : 'Dirección de la sede',
        control: _direccion,
        ayuda: widget.domicilio ? 'Calle, número, apartamento' : 'Calle, número, nave o almacén',
        alCambiar: (t) => widget.alCambiar(widget.sede.copyWith(direccion: t.trim())),
      ),
      if (widget.edicionEmpresa)
        Selector(
          'Moneda',
          key: ValueKey('moneda-${s.pais}-${s.moneda}'),
          valor: s.moneda,
          opciones: monedas,
          alCambiar: (v) => widget.alCambiar(s.copyWith(moneda: v)),
        ),
      if (!widget.domicilio && !widget.edicionEmpresa)
        Par(
          Selector(
            'Zona horaria',
            key: ValueKey('zona-${s.pais}-${s.provincia}-${s.zonaHoraria}'),
            valor: nombreZona(s.zonaHoraria),
            opciones: [for (final z in zonas) nombreZona(z)],
            alCambiar: (v) => widget.alCambiar(s.copyWith(zonaHoraria: zonas.firstWhere((z) => nombreZona(z) == v))),
          ),
          Selector(
            'Moneda',
            key: ValueKey('moneda-${s.pais}-${s.moneda}'),
            valor: s.moneda,
            opciones: monedas,
            alCambiar: (v) => widget.alCambiar(s.copyWith(moneda: v)),
          ),
        ),
    ]);
  }
}

/// Comprueba el documento de identidad y el domicilio de un chofer. null si están bien.
String? errorDatosChofer(Pais pais, String documento, Sede domicilio) {
  final error = pais.documento.validar(documento);
  if (error != null) return tr(error, {'documento': tr(pais.documento.etiqueta)});
  if (domicilio.municipio.trim().isEmpty) {
    return tr('Indica tu {municipio}', {'municipio': tr(pais.etiquetaMunicipio).toLowerCase()});
  }
  if (domicilio.direccion.trim().isEmpty) return 'Escribe la dirección de tu domicilio';
  return null;
}

/// Domicilio inicial de un chofer: el de la sede de su empresa, sin calle.
Sede domicilioInicial(Sede sedeEmpresa) => sedeEmpresa.copyWith(direccion: '');

/// Sede inicial de un país: su provincia principal, el primer municipio, su zona horaria y su moneda.
Sede sedeDePais(String nombre) {
  final p = pais(nombre);
  final prov = p.provincia(p.provinciaInicial);
  return Sede(
    pais: p.nombre,
    provincia: prov.nombre,
    municipio: prov.municipios.first,
    zonaHoraria: prov.zonaHoraria,
    moneda: p.moneda,
  );
}

/// Los países disponibles como tarjetas grandes, para elegir al crear una cuenta.
class SelectorPais extends StatelessWidget {
  const SelectorPais({super.key, required this.alElegir, this.elegido});
  final ValueChanged<String> alElegir;
  final String? elegido;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.5,
      children: [
        for (final p in kPaises)
          Tarjeta(
            borde: p.nombre == elegido ? C.naranja : C.borde,
            alTocar: () => alElegir(p.nombre),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 6,
              children: [
                Text(p.bandera, style: const TextStyle(fontSize: 30)),
                Text(tr(p.nombre), style: estilo(14, FontWeight.w700), textAlign: TextAlign.center),
                TextoGris('${p.moneda} · ${p.prefijo}'),
              ],
            ),
          ),
      ],
    );
  }
}

/// Pone el prefijo telefónico del país nuevo si el teléfono está vacío o solo tenía el del anterior.
void ajustarPrefijo(TextEditingController telefono, String paisAnterior, String paisNuevo) {
  final antes = pais(paisAnterior).prefijo, ahora = pais(paisNuevo).prefijo;
  final t = telefono.text.trim();
  if (t.isEmpty) {
    telefono.text = '$ahora ';
  } else if (t.startsWith(antes) && antes != ahora) {
    telefono.text = '$ahora${t.substring(antes.length)}';
  }
}

/// Elige el idioma de la app. El cambio se aplica al momento y se guarda.
class SelectorIdioma extends StatelessWidget {
  const SelectorIdioma({super.key, this.compacto = false});

  /// true = pastillas pequeñas (pantalla de acceso); false = desplegable con etiqueta.
  final bool compacto;

  void _elegir(String nombre) {
    final codigo = kIdiomas.entries.firstWhere((e) => e.value == nombre).key;
    if (codigo != almacen.idioma) almacen.cambiarIdioma(codigo);
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final actual = kIdiomas[almacen.idioma] ?? kIdiomas.values.first;
    if (compacto) {
      return Pastillas(kIdiomas.values.toList(), elegida: actual, alElegir: _elegir);
    }
    return Selector(
      'Idioma',
      key: ValueKey('idioma-${almacen.idioma}'),
      valor: actual,
      opciones: kIdiomas.values.toList(),
      alCambiar: _elegir,
    );
  }
}

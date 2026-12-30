// Pantallas del chofer: Reportar incidencia y Registrar gasto.
import 'dart:async';
import 'dart:typed_data';

import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../idiomas/idioma.dart';
import '../../datos/almacen.dart';
import '../../datos/modelos.dart';
import '../../datos/paises.dart';
import '../../servicios/mapas.dart';
import '../../widgets/comunes.dart';
import '../../widgets/perfil.dart';

class ChIncidencia extends StatefulWidget {
  const ChIncidencia(this.id, {super.key});
  final String id;

  @override
  State<ChIncidencia> createState() => _ChIncidenciaState();
}

class _ChIncidenciaState extends State<ChIncidencia> {
  final _descripcion = TextEditingController();
  String _tipo = 'Avería';
  Uint8List? _foto;
  LatLng? _lugar;
  bool _buscando = true;

  @override
  void initState() {
    super.initState();
    unawaited(_ubicar());
  }

  Future<void> _ubicar() async {
    final p = await ubicacionActual();
    if (!mounted) return;
    setState(() {
      _lugar = p;
      _buscando = false;
    });
  }

  @override
  void dispose() {
    _descripcion.dispose();
    super.dispose();
  }

  void _enviar() {
    if (_descripcion.text.trim().isEmpty) {
      aviso(context, 'Describe qué pasó');
      return;
    }
    if (_descripcion.text.trim().length > 2000) return aviso(context, 'La descripción es demasiado larga');
    almacen.reportarIncidencia(
      almacen.viaje(widget.id),
      _tipo,
      _descripcion.text.trim(),
      foto: _foto,
      latitud: _lugar?.latitude,
      longitud: _lugar?.longitude,
    );
    aviso(context, 'Reporte guardado');
    volver(context);
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Reportar incidencia',
      subtitulo: '${almacen.viaje(widget.id).codigo} · ${almacen.viaje(widget.id).camion ?? '—'}',
      atras: true,
      contenido: (context) => [
        const Seccion('Tipo'),
        Pastillas(
          const ['Avería', 'Accidente', 'Retraso', 'Carga', 'Entrega', 'Carretera', 'Otro'],
          enVarias: true,
          elegida: _tipo,
          alElegir: (t) => setState(() => _tipo = t),
        ),
        Campo('Descripción', control: _descripcion, ayuda: '¿Qué pasó?', lineas: 4),
        Tarjeta(
          child: Fila(
            icono: _lugar == null ? Icons.gps_not_fixed : Icons.gps_fixed,
            titulo: _buscando
                ? 'Buscando tu ubicación…'
                : (_lugar == null ? 'Sin ubicación GPS' : 'Ubicación GPS adjunta'),
            detalle: _lugar == null
                ? 'El reporte se puede enviar igual.'
                : '${_lugar!.latitude.toStringAsFixed(4)}, ${_lugar!.longitude.toStringAsFixed(4)}',
          ),
        ),
        BotonAdjunto('Foto (opcional)', foto: _foto, alCambiar: (f) => setState(() => _foto = f)),
        const TextoGris('El viaje quedará marcado como Con incidencia, sin perder su estado actual.'),
        BotonPrincipal('Enviar reporte', _enviar, icono: Icons.send_outlined),
      ],
    );
  }
}

class ChGasto extends StatefulWidget {
  const ChGasto(this.id, {super.key});
  final String id;

  @override
  State<ChGasto> createState() => _ChGastoState();
}

class _ChGastoState extends State<ChGasto> {
  final _importe = TextEditingController();
  final _fecha = TextEditingController(text: fechaCorta(DateTime.now()));
  final _descripcion = TextEditingController();
  String _categoria = 'Combustible';
  String _moneda = cuentas.empresaActual?.moneda ?? 'USD';
  Uint8List? _comprobante;

  @override
  void dispose() {
    _importe.dispose();
    _fecha.dispose();
    _descripcion.dispose();
    super.dispose();
  }

  void _guardar() {
    final importe = double.tryParse(_importe.text.replaceAll(',', '.'));
    if (importe == null || importe <= 0) {
      aviso(context, 'Escribe un importe válido');
      return;
    }
    if (leerFecha(_fecha.text) == null) return aviso(context, 'Escribe la fecha como dd/mm/aaaa');
    almacen.registrarGasto(
      almacen.viaje(widget.id),
      categoria: _categoria,
      importe: importe,
      moneda: _moneda,
      fecha: _fecha.text.trim(),
      descripcion: _descripcion.text.trim(),
      comprobante: _comprobante,
    );
    aviso(context, 'Gasto guardado');
    volver(context);
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final v = almacen.viaje(widget.id);
    return Pantalla(
      titulo: 'Registrar gasto',
      subtitulo: 'Asociado a un viaje',
      atras: true,
      contenido: (context) => [
        const Seccion('Categoría'),
        Pastillas(
          const ['Combustible', 'Peajes', 'Reparación', 'Alimentación/dietas', 'Otros'],
          enVarias: true,
          elegida: _categoria,
          alElegir: (c) => setState(() => _categoria = c),
        ),
        Par(
          Campo(
            'Importe',
            control: _importe,
            ayuda: '45',
            teclado: const TextInputType.numberWithOptions(decimal: true),
          ),
          Selector(
            'Moneda',
            valor: _moneda,
            opciones: {...kMonedas, _moneda}.toList(),
            alCambiar: (m) => setState(() => _moneda = m),
          ),
        ),
        Campo('Fecha', control: _fecha),
        Selector('Viaje', valor: '${v.codigo} · ${v.ruta}', opciones: ['${v.codigo} · ${v.ruta}'], alCambiar: (_) {}),
        Campo('Descripción', control: _descripcion, ayuda: 'Peaje Sur', lineas: 2),
        BotonAdjunto('Comprobante (opcional)', foto: _comprobante, alCambiar: (f) => setState(() => _comprobante = f)),
        const TextoGris('También funciona sin Internet: se sincroniza al reconectar.'),
        BotonPrincipal('Guardar gasto', _guardar, icono: Icons.check),
      ],
    );
  }
}

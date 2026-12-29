// Pantallas del chofer: Reportar incidencia y Registrar gasto.
import 'package:material_ui/material_ui.dart';

import '../../idiomas/idioma.dart';
import '../../datos/almacen.dart';
import '../../datos/modelos.dart';
import '../../widgets/comunes.dart';

class ChIncidencia extends StatefulWidget {
  const ChIncidencia(this.codigo, {super.key});
  final String codigo;

  @override
  State<ChIncidencia> createState() => _ChIncidenciaState();
}

class _ChIncidenciaState extends State<ChIncidencia> {
  final _descripcion = TextEditingController();
  String _tipo = 'Avería';
  bool _foto = false;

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
    almacen.guardar(
      () => almacen.incidencias.insert(
        0,
        Incidencia(
          tipo: _tipo,
          viaje: widget.codigo,
          descripcion: _descripcion.text.trim(),
          fecha: almacen.ahora,
          conFoto: _foto,
        ),
      ),
    );
    aviso(context, 'Reporte enviado');
    volver(context);
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Pantalla(
      titulo: 'Reportar incidencia',
      subtitulo: '${widget.codigo} · ${almacen.viaje(widget.codigo).camion ?? '—'}',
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
        const Tarjeta(
          child: Fila(
            icono: Icons.gps_fixed,
            titulo: 'Ubicación GPS adjunta',
            detalle: '22.4061, -79.9647 · hace 20 s',
          ),
        ),
        BotonAdjunto('Foto (opcional)', adjunto: _foto, alTocar: () => setState(() => _foto = !_foto)),
        const TextoGris('El viaje quedará marcado como Con incidencia, sin perder su estado actual.'),
        BotonPrincipal('Enviar reporte', _enviar, icono: Icons.send_outlined),
      ],
    );
  }
}

class ChGasto extends StatefulWidget {
  const ChGasto(this.codigo, {super.key});
  final String codigo;

  @override
  State<ChGasto> createState() => _ChGastoState();
}

class _ChGastoState extends State<ChGasto> {
  final _importe = TextEditingController();
  final _fecha = TextEditingController(text: '08/12/2026');
  final _descripcion = TextEditingController();
  String _categoria = 'Combustible';
  String _moneda = 'USD';
  bool _comprobante = false;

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
    almacen.guardar(
      () => almacen.gastos.add(
        Gasto(
          viaje: widget.codigo,
          categoria: _categoria,
          importe: importe,
          moneda: _moneda,
          fecha: _fecha.text,
          descripcion: _descripcion.text.trim(),
          conComprobante: _comprobante,
        ),
      ),
    );
    aviso(context, 'Gasto guardado');
    volver(context);
  }

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    final v = almacen.viaje(widget.codigo);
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
            opciones: const ['USD', 'CUP', 'EUR'],
            alCambiar: (m) => setState(() => _moneda = m),
          ),
        ),
        Campo('Fecha', control: _fecha),
        Selector('Viaje', valor: '${v.codigo} · ${v.ruta}', opciones: ['${v.codigo} · ${v.ruta}'], alCambiar: (_) {}),
        Campo('Descripción', control: _descripcion, ayuda: 'Peaje Sur', lineas: 2),
        BotonAdjunto(
          'Comprobante (opcional)',
          adjunto: _comprobante,
          alTocar: () => setState(() => _comprobante = !_comprobante),
        ),
        const TextoGris('También funciona sin Internet: se sincroniza al reconectar.'),
        BotonPrincipal('Guardar gasto', _guardar, icono: Icons.check),
      ],
    );
  }
}

// Tarjeta de viaje usada en las listas.
import 'package:material_ui/material_ui.dart';

import '../idiomas/idioma.dart';
import '../datos/almacen.dart';
import '../datos/modelos.dart';
import '../tema.dart';
import 'comunes.dart';

class TarjetaViaje extends StatelessWidget {
  const TarjetaViaje(this.viaje, {super.key, required this.alTocar, required this.pie});
  final Viaje viaje;
  final VoidCallback alTocar;
  final String pie;

  @override
  Widget build(BuildContext context) {
    escucharIdioma(context);
    return Tarjeta(
      alTocar: alTocar,
      child: Bloque(espacio: 4, [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(viaje.codigo, style: estilo(14, FontWeight.w700, C.naranja)),
            Etiqueta(viaje.estado.nombre, viaje.estado.color),
            if (almacen.incidenciaActiva(viaje.codigo) != null) const Etiqueta('Con incidencia', C.ambar),
          ],
        ),
        Text(viaje.cliente, style: estilo(15, FontWeight.w700)),
        Text(viaje.ruta, style: estilo(13, FontWeight.w500)),
        TextoGris(pie),
      ]),
    );
  }
}

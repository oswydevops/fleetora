import 'package:fleetora/datos/modelos.dart';
import 'package:fleetora/datos/paises.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Cuba: carnet de identidad de 11 dígitos', () {
    final d = pais('Cuba').documento;
    expect(d.etiqueta, 'Carnet de identidad');
    expect(d.validar('85010112345'), isNull);
    expect(d.validar('850101 12345'), isNull);
    expect(d.validar('8501011234'), isNotNull);
    expect(d.validar('8501011234A'), isNotNull);
    expect(d.validar(''), isNotNull);
  });

  test('México: CURP de 18 caracteres', () {
    final d = pais('México').documento;
    expect(d.etiqueta, 'CURP');
    expect(d.validar('goma850101mdfrrn09'), isNull);
    expect(d.validar('GOMA-850101-MDFRRN09'), isNull);
    expect(d.validar('GOMA850101MDFRRN0'), isNotNull);
    expect(d.validar('85010112345'), isNotNull);
  });

  test('EE. UU. y Canadá: ID o pasaporte de 6 a 20 letras o números', () {
    for (final nombre in ['Estados Unidos', 'Canadá']) {
      final d = pais(nombre).documento;
      expect(d.validar('D1234567'), isNull);
      expect(d.validar('ab-123 456'), isNull);
      expect(d.validar('A123'), isNotNull);
    }
  });

  test('El domicilio se muestra sin el país', () {
    final c = Chofer(nombre: 'Ana', apellidos: 'Gómez');
    expect(c.domicilioResumen, '');
    c.domicilio = const Sede(municipio: 'Cerro', direccion: 'Calle Tulipán #512');
    expect(c.domicilioResumen, 'Calle Tulipán #512, Cerro, La Habana');
    expect(normalizarDocumento('goma-850101 mdf'), 'GOMA850101MDF');
  });
}

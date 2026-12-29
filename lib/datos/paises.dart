// Países donde opera Fleetora: provincias/estados, municipios, zona horaria y moneda.
// Cuba tiene sus 168 municipios completos. En México, EE. UU. y Canadá se listan los
// municipios/ciudades principales de cada estado o provincia; los demás se escriben
// con la opción "Otro…".

/// Opción del selector de municipio que permite escribir uno que no está en la lista.
const kOtroMunicipio = 'Otro…';

/// Monedas que se pueden elegir (el país solo propone la suya por defecto).
const kMonedas = ['USD', 'CUP', 'MXN', 'CAD', 'EUR'];

class Provincia {
  const Provincia(this.nombre, this.zonaHoraria, this.municipios);
  final String nombre;
  final String zonaHoraria;
  final List<String> municipios;
}

/// Documento de identidad que el chofer escribe al activar su cuenta (cambia según el país).
class DocumentoIdentidad {
  const DocumentoIdentidad(this.etiqueta, this.ayuda, this.patron, this.error);
  final String etiqueta;

  /// Ejemplo que se ve dentro del campo vacío.
  final String ayuda;

  /// Forma válida, después de [normalizarDocumento].
  final String patron;

  /// Mensaje si no tiene esa forma.
  final String error;

  /// null si es válido; si no, el mensaje de error.
  String? validar(String texto) {
    final t = normalizarDocumento(texto);
    if (t.isEmpty) return 'Escribe tu {documento}';
    return RegExp(patron).hasMatch(t) ? null : error;
  }
}

/// Sin espacios ni guiones y en mayúsculas: "gomA-850101 mdf" -> "GOMA850101MDF".
String normalizarDocumento(String texto) => texto.toUpperCase().replaceAll(RegExp(r'[\s\-.]'), '');

class Pais {
  const Pais({
    required this.nombre,
    required this.bandera,
    required this.prefijo,
    required this.moneda,
    required this.etiquetaProvincia,
    required this.etiquetaMunicipio,
    required this.provinciaInicial,
    required this.zonas,
    required this.provincias,
    required this.documento,
  });

  final String nombre;
  final String bandera;

  /// Prefijo telefónico internacional, p. ej. "+53".
  final String prefijo;

  /// Moneda por defecto (se puede cambiar).
  final String moneda;
  final String etiquetaProvincia;
  final String etiquetaMunicipio;
  final String provinciaInicial;

  /// Zonas horarias del país: identificador IANA -> nombre legible.
  final Map<String, String> zonas;
  final List<Provincia> provincias;
  final DocumentoIdentidad documento;

  Provincia provincia(String nombre) =>
      provincias.firstWhere((p) => p.nombre == nombre, orElse: () => provincia(provinciaInicial));
}

/// "America/Havana" -> "Cuba (UTC−5)"; si no se conoce, devuelve el identificador.
String nombreZona(String id) {
  for (final p in kPaises) {
    final n = p.zonas[id];
    if (n != null) return n;
  }
  return id;
}

Pais pais(String nombre) => kPaises.firstWhere((p) => p.nombre == nombre, orElse: () => kPaises.first);

// ---------------------------------------------------------------- Cuba
const _cuba = Pais(
  nombre: 'Cuba',
  bandera: '🇨🇺',
  prefijo: '+53',
  moneda: 'CUP',
  etiquetaProvincia: 'Provincia',
  etiquetaMunicipio: 'Municipio',
  provinciaInicial: 'La Habana',
  zonas: {'America/Havana': 'Cuba (UTC−5)'},
  documento: DocumentoIdentidad(
    'Carnet de identidad',
    '11 dígitos, p. ej. 85010112345',
    r'^\d{11}$',
    'El carnet de identidad tiene 11 dígitos',
  ),
  provincias: [
    Provincia('Pinar del Río', 'America/Havana', [
      'Consolación del Sur', 'Guane', 'La Palma', 'Los Palacios', 'Mantua', 'Minas de Matahambre', //
      'Pinar del Río', 'San Juan y Martínez', 'San Luis', 'Sandino', 'Viñales',
    ]),
    Provincia('Artemisa', 'America/Havana', [
      'Alquízar', 'Artemisa', 'Bahía Honda', 'Bauta', 'Caimito', 'Candelaria', 'Guanajay', //
      'Güira de Melena', 'Mariel', 'San Antonio de los Baños', 'San Cristóbal',
    ]),
    Provincia('La Habana', 'America/Havana', [
      'Arroyo Naranjo', 'Boyeros', 'Centro Habana', 'Cerro', 'Cotorro', 'Diez de Octubre', 'Guanabacoa', //
      'La Habana del Este', 'La Habana Vieja', 'La Lisa', 'Marianao', 'Playa', 'Plaza de la Revolución', //
      'Regla', 'San Miguel del Padrón',
    ]),
    Provincia('Mayabeque', 'America/Havana', [
      'Batabanó', 'Bejucal', 'Güines', 'Jaruco', 'Madruga', 'Melena del Sur', 'Nueva Paz', 'Quivicán', //
      'San José de las Lajas', 'San Nicolás', 'Santa Cruz del Norte',
    ]),
    Provincia('Matanzas', 'America/Havana', [
      'Calimete', 'Cárdenas', 'Ciénaga de Zapata', 'Colón', 'Jagüey Grande', 'Jovellanos', 'Limonar', //
      'Los Arabos', 'Martí', 'Matanzas', 'Pedro Betancourt', 'Perico', 'Unión de Reyes',
    ]),
    Provincia('Cienfuegos', 'America/Havana', [
      'Abreus', 'Aguada de Pasajeros', 'Cienfuegos', 'Cruces', 'Cumanayagua', 'Palmira', 'Rodas', //
      'Santa Isabel de las Lajas',
    ]),
    Provincia('Villa Clara', 'America/Havana', [
      'Caibarién', 'Camajuaní', 'Cifuentes', 'Corralillo', 'Encrucijada', 'Manicaragua', 'Placetas', //
      'Quemado de Güines', 'Ranchuelo', 'Remedios', 'Sagua la Grande', 'Santa Clara', 'Santo Domingo',
    ]),
    Provincia('Sancti Spíritus', 'America/Havana', [
      'Cabaiguán',
      'Fomento',
      'Jatibonico',
      'La Sierpe',
      'Sancti Spíritus',
      'Taguasco',
      'Trinidad',
      'Yaguajay',
    ]),
    Provincia('Ciego de Ávila', 'America/Havana', [
      'Baraguá', 'Bolivia', 'Chambas', 'Ciego de Ávila', 'Ciro Redondo', 'Florencia', 'Majagua', 'Morón', //
      'Primero de Enero', 'Venezuela',
    ]),
    Provincia('Camagüey', 'America/Havana', [
      'Camagüey', 'Carlos Manuel de Céspedes', 'Esmeralda', 'Florida', 'Guáimaro', 'Jimaguayú', 'Minas', //
      'Najasa', 'Nuevitas', 'Santa Cruz del Sur', 'Sibanicú', 'Sierra de Cubitas', 'Vertientes',
    ]),
    Provincia('Las Tunas', 'America/Havana', [
      'Amancio',
      'Colombia',
      'Jesús Menéndez',
      'Jobabo',
      'Las Tunas',
      'Majibacoa',
      'Manatí',
      'Puerto Padre',
    ]),
    Provincia('Holguín', 'America/Havana', [
      'Antilla', 'Báguanos', 'Banes', 'Cacocum', 'Calixto García', 'Cueto', 'Frank País', 'Gibara', //
      'Holguín', 'Mayarí', 'Moa', 'Rafael Freyre', 'Sagua de Tánamo', 'Urbano Noris',
    ]),
    Provincia('Granma', 'America/Havana', [
      'Bartolomé Masó', 'Bayamo', 'Buey Arriba', 'Campechuela', 'Cauto Cristo', 'Guisa', 'Jiguaní', //
      'Manzanillo', 'Media Luna', 'Niquero', 'Pilón', 'Río Cauto', 'Yara',
    ]),
    Provincia('Santiago de Cuba', 'America/Havana', [
      'Contramaestre', 'Guamá', 'Mella', 'Palma Soriano', 'San Luis', 'Santiago de Cuba', 'Segundo Frente', //
      'Songo-La Maya', 'Tercer Frente',
    ]),
    Provincia('Guantánamo', 'America/Havana', [
      'Baracoa', 'Caimanera', 'El Salvador', 'Guantánamo', 'Imías', 'Maisí', 'Manuel Tames', 'Niceto Pérez', //
      'San Antonio del Sur', 'Yateras',
    ]),
    Provincia('Isla de la Juventud', 'America/Havana', ['Isla de la Juventud']),
  ],
);

// ---------------------------------------------------------------- México
const _mxCentro = 'America/Mexico_City';
const _mexico = Pais(
  nombre: 'México',
  bandera: '🇲🇽',
  prefijo: '+52',
  moneda: 'MXN',
  etiquetaProvincia: 'Estado',
  etiquetaMunicipio: 'Municipio',
  provinciaInicial: 'Ciudad de México',
  documento: DocumentoIdentidad(
    'CURP',
    '18 caracteres, p. ej. GOMA850101MDFRRN09',
    r'^[A-Z]{4}\d{6}[HMX][A-Z]{5}[A-Z0-9]\d$',
    'La CURP tiene 18 caracteres: 4 letras, 6 números, H/M, 5 letras y 2 más',
  ),
  zonas: {
    'America/Mexico_City': 'Centro (UTC−6)',
    'America/Cancun': 'Sureste (UTC−5)',
    'America/Chihuahua': 'Chihuahua (UTC−6)',
    'America/Mazatlan': 'Pacífico (UTC−7)',
    'America/Hermosillo': 'Sonora (UTC−7)',
    'America/Tijuana': 'Noroeste (UTC−8)',
  },
  provincias: [
    Provincia('Aguascalientes', _mxCentro, [
      'Aguascalientes',
      'Calvillo',
      'Jesús María',
      'Pabellón de Arteaga',
      'Rincón de Romos',
    ]),
    Provincia('Baja California', 'America/Tijuana', [
      'Ensenada',
      'Mexicali',
      'Playas de Rosarito',
      'San Felipe',
      'San Quintín',
      'Tecate',
      'Tijuana',
    ]),
    Provincia('Baja California Sur', 'America/Mazatlan', ['Comondú', 'La Paz', 'Loreto', 'Los Cabos', 'Mulegé']),
    Provincia('Campeche', _mxCentro, ['Calakmul', 'Campeche', 'Carmen', 'Champotón', 'Escárcega']),
    Provincia('Chiapas', _mxCentro, [
      'Chiapa de Corzo',
      'Comitán de Domínguez',
      'Palenque',
      'San Cristóbal de las Casas',
      'Tapachula',
      'Tuxtla Gutiérrez',
    ]),
    Provincia('Chihuahua', 'America/Chihuahua', [
      'Chihuahua',
      'Cuauhtémoc',
      'Delicias',
      'Hidalgo del Parral',
      'Juárez',
      'Nuevo Casas Grandes',
    ]),
    Provincia('Ciudad de México', _mxCentro, [
      'Álvaro Obregón', 'Azcapotzalco', 'Benito Juárez', 'Coyoacán', 'Cuajimalpa de Morelos', 'Cuauhtémoc', //
      'Gustavo A. Madero', 'Iztacalco', 'Iztapalapa', 'La Magdalena Contreras', 'Miguel Hidalgo', 'Milpa Alta', //
      'Tláhuac', 'Tlalpan', 'Venustiano Carranza', 'Xochimilco',
    ]),
    Provincia('Coahuila', _mxCentro, [
      'Acuña',
      'Monclova',
      'Piedras Negras',
      'Ramos Arizpe',
      'Sabinas',
      'Saltillo',
      'Torreón',
    ]),
    Provincia('Colima', _mxCentro, ['Armería', 'Colima', 'Manzanillo', 'Tecomán', 'Villa de Álvarez']),
    Provincia('Durango', _mxCentro, ['Durango', 'Gómez Palacio', 'Lerdo', 'Pueblo Nuevo', 'Santiago Papasquiaro']),
    Provincia('Estado de México', _mxCentro, [
      'Chimalhuacán', 'Cuautitlán Izcalli', 'Ecatepec de Morelos', 'Metepec', 'Naucalpan de Juárez', //
      'Nezahualcóyotl', 'Texcoco', 'Tlalnepantla de Baz', 'Toluca',
    ]),
    Provincia('Guanajuato', _mxCentro, [
      'Celaya',
      'Guanajuato',
      'Irapuato',
      'León',
      'Salamanca',
      'San Miguel de Allende',
      'Silao de la Victoria',
    ]),
    Provincia('Guerrero', _mxCentro, [
      'Acapulco de Juárez',
      'Chilpancingo de los Bravo',
      'Iguala de la Independencia',
      'Taxco de Alarcón',
      'Zihuatanejo de Azueta',
    ]),
    Provincia('Hidalgo', _mxCentro, [
      'Mineral de la Reforma',
      'Pachuca de Soto',
      'Tizayuca',
      'Tula de Allende',
      'Tulancingo de Bravo',
    ]),
    Provincia('Jalisco', _mxCentro, [
      'Guadalajara',
      'Lagos de Moreno',
      'Puerto Vallarta',
      'San Pedro Tlaquepaque',
      'Tlajomulco de Zúñiga',
      'Tonalá',
      'Zapopan',
    ]),
    Provincia('Michoacán', _mxCentro, ['Apatzingán', 'Lázaro Cárdenas', 'Morelia', 'Pátzcuaro', 'Uruapan', 'Zamora']),
    Provincia('Morelos', _mxCentro, ['Cuautla', 'Cuernavaca', 'Jiutepec', 'Temixco', 'Yautepec']),
    Provincia('Nayarit', 'America/Mazatlan', [
      'Bahía de Banderas',
      'Compostela',
      'Santiago Ixcuintla',
      'Tepic',
      'Xalisco',
    ]),
    Provincia('Nuevo León', _mxCentro, [
      'Apodaca',
      'General Escobedo',
      'Guadalupe',
      'Monterrey',
      'San Nicolás de los Garza',
      'San Pedro Garza García',
      'Santa Catarina',
    ]),
    Provincia('Oaxaca', _mxCentro, [
      'Juchitán de Zaragoza',
      'Oaxaca de Juárez',
      'Salina Cruz',
      'San Juan Bautista Tuxtepec',
      'Santa Cruz Xoxocotlán',
      'Santo Domingo Tehuantepec',
    ]),
    Provincia('Puebla', _mxCentro, [
      'Atlixco',
      'Puebla',
      'San Andrés Cholula',
      'San Martín Texmelucan',
      'San Pedro Cholula',
      'Tehuacán',
    ]),
    Provincia('Querétaro', _mxCentro, ['Corregidora', 'El Marqués', 'Querétaro', 'San Juan del Río', 'Tequisquiapan']),
    Provincia('Quintana Roo', 'America/Cancun', [
      'Bacalar',
      'Benito Juárez',
      'Cozumel',
      'Othón P. Blanco',
      'Solidaridad',
      'Tulum',
    ]),
    Provincia('San Luis Potosí', _mxCentro, [
      'Ciudad Valles',
      'Matehuala',
      'Rioverde',
      'San Luis Potosí',
      'Soledad de Graciano Sánchez',
    ]),
    Provincia('Sinaloa', 'America/Mazatlan', ['Ahome', 'Culiacán', 'Guasave', 'Mazatlán', 'Navolato']),
    Provincia('Sonora', 'America/Hermosillo', [
      'Cajeme',
      'Guaymas',
      'Hermosillo',
      'Navojoa',
      'Nogales',
      'San Luis Río Colorado',
    ]),
    Provincia('Tabasco', _mxCentro, ['Cárdenas', 'Centro', 'Comalcalco', 'Huimanguillo', 'Macuspana', 'Paraíso']),
    Provincia('Tamaulipas', _mxCentro, [
      'Altamira',
      'Ciudad Madero',
      'Matamoros',
      'Nuevo Laredo',
      'Reynosa',
      'Tampico',
      'Victoria',
    ]),
    Provincia('Tlaxcala', _mxCentro, ['Apizaco', 'Calpulalpan', 'Chiautempan', 'Huamantla', 'Tlaxcala']),
    Provincia('Veracruz', _mxCentro, [
      'Boca del Río',
      'Coatzacoalcos',
      'Córdoba',
      'Minatitlán',
      'Orizaba',
      'Poza Rica de Hidalgo',
      'Veracruz',
      'Xalapa',
    ]),
    Provincia('Yucatán', _mxCentro, ['Kanasín', 'Mérida', 'Progreso', 'Tizimín', 'Umán', 'Valladolid']),
    Provincia('Zacatecas', _mxCentro, ['Fresnillo', 'Guadalupe', 'Jerez', 'Río Grande', 'Zacatecas']),
  ],
);

// ---------------------------------------------------------------- Estados Unidos
const _este = 'America/New_York',
    _centro = 'America/Chicago',
    _montana = 'America/Denver',
    _pacifico = 'America/Los_Angeles';
const _eeuu = Pais(
  nombre: 'Estados Unidos',
  bandera: '🇺🇸',
  prefijo: '+1',
  moneda: 'USD',
  etiquetaProvincia: 'Estado',
  etiquetaMunicipio: 'Ciudad',
  provinciaInicial: 'Florida',
  documento: DocumentoIdentidad(
    'Número de ID estatal o pasaporte',
    'Letras y números, p. ej. D1234567',
    r'^[A-Z0-9]{6,20}$',
    'Escribe entre 6 y 20 letras o números',
  ),
  zonas: {
    'America/New_York': 'Este (UTC−5)',
    'America/Chicago': 'Centro (UTC−6)',
    'America/Denver': 'Montaña (UTC−7)',
    'America/Phoenix': 'Arizona (UTC−7)',
    'America/Los_Angeles': 'Pacífico (UTC−8)',
    'America/Anchorage': 'Alaska (UTC−9)',
    'Pacific/Honolulu': 'Hawái (UTC−10)',
  },
  provincias: [
    Provincia('Alabama', _centro, ['Birmingham', 'Huntsville', 'Mobile', 'Montgomery', 'Tuscaloosa']),
    Provincia('Alaska', 'America/Anchorage', ['Anchorage', 'Fairbanks', 'Juneau', 'Wasilla']),
    Provincia('Arizona', 'America/Phoenix', ['Chandler', 'Flagstaff', 'Mesa', 'Phoenix', 'Scottsdale', 'Tucson']),
    Provincia('Arkansas', _centro, ['Fayetteville', 'Fort Smith', 'Jonesboro', 'Little Rock', 'Springdale']),
    Provincia('California', _pacifico, [
      'Bakersfield',
      'Fresno',
      'Long Beach',
      'Los Ángeles',
      'Oakland',
      'Sacramento',
      'San Diego',
      'San Francisco',
      'San José',
    ]),
    Provincia('Carolina del Norte', _este, ['Charlotte', 'Durham', 'Greensboro', 'Raleigh', 'Winston-Salem']),
    Provincia('Carolina del Sur', _este, ['Charleston', 'Columbia', 'Greenville', 'North Charleston', 'Rock Hill']),
    Provincia('Colorado', _montana, ['Aurora', 'Colorado Springs', 'Denver', 'Fort Collins', 'Pueblo']),
    Provincia('Connecticut', _este, ['Bridgeport', 'Hartford', 'New Haven', 'Stamford', 'Waterbury']),
    Provincia('Dakota del Norte', _centro, ['Bismarck', 'Fargo', 'Grand Forks', 'Minot']),
    Provincia('Dakota del Sur', _centro, ['Aberdeen', 'Pierre', 'Rapid City', 'Sioux Falls']),
    Provincia('Delaware', _este, ['Dover', 'Newark', 'Wilmington']),
    Provincia('Distrito de Columbia', _este, ['Washington']),
    Provincia('Florida', _este, [
      'Fort Lauderdale',
      'Hialeah',
      'Jacksonville',
      'Miami',
      'Orlando',
      'Tallahassee',
      'Tampa',
    ]),
    Provincia('Georgia', _este, ['Atlanta', 'Augusta', 'Columbus', 'Macon', 'Savannah']),
    Provincia('Hawái', 'Pacific/Honolulu', ['Hilo', 'Honolulu', 'Kailua']),
    Provincia('Idaho', _montana, ['Boise', 'Idaho Falls', 'Meridian', 'Nampa', 'Pocatello']),
    Provincia('Illinois', _centro, ['Aurora', 'Chicago', 'Joliet', 'Naperville', 'Rockford', 'Springfield']),
    Provincia('Indiana', _este, ['Bloomington', 'Evansville', 'Fort Wayne', 'Indianápolis', 'South Bend']),
    Provincia('Iowa', _centro, ['Cedar Rapids', 'Davenport', 'Des Moines', 'Iowa City', 'Sioux City']),
    Provincia('Kansas', _centro, ['Kansas City', 'Olathe', 'Overland Park', 'Topeka', 'Wichita']),
    Provincia('Kentucky', _este, ['Bowling Green', 'Covington', 'Lexington', 'Louisville', 'Owensboro']),
    Provincia('Luisiana', _centro, ['Baton Rouge', 'Lafayette', 'Lake Charles', 'Nueva Orleans', 'Shreveport']),
    Provincia('Maine', _este, ['Augusta', 'Bangor', 'Lewiston', 'Portland']),
    Provincia('Maryland', _este, ['Annapolis', 'Baltimore', 'Columbia', 'Germantown', 'Silver Spring']),
    Provincia('Massachusetts', _este, ['Boston', 'Cambridge', 'Lowell', 'Springfield', 'Worcester']),
    Provincia('Míchigan', _este, ['Ann Arbor', 'Detroit', 'Grand Rapids', 'Lansing', 'Warren']),
    Provincia('Minnesota', _centro, ['Bloomington', 'Duluth', 'Minneapolis', 'Rochester', 'Saint Paul']),
    Provincia('Misisipi', _centro, ['Biloxi', 'Gulfport', 'Hattiesburg', 'Jackson', 'Southaven']),
    Provincia('Misuri', _centro, ['Columbia', 'Independence', 'Kansas City', 'San Luis', 'Springfield']),
    Provincia('Montana', _montana, ['Billings', 'Bozeman', 'Great Falls', 'Helena', 'Missoula']),
    Provincia('Nebraska', _centro, ['Bellevue', 'Grand Island', 'Lincoln', 'Omaha']),
    Provincia('Nevada', _pacifico, ['Carson City', 'Henderson', 'Las Vegas', 'North Las Vegas', 'Reno']),
    Provincia('Nueva Jersey', _este, ['Elizabeth', 'Jersey City', 'Newark', 'Paterson', 'Trenton']),
    Provincia('Nueva York', _este, ['Albany', 'Buffalo', 'Nueva York', 'Rochester', 'Syracuse', 'Yonkers']),
    Provincia('Nuevo Hampshire', _este, ['Concord', 'Manchester', 'Nashua']),
    Provincia('Nuevo México', _montana, ['Albuquerque', 'Las Cruces', 'Rio Rancho', 'Santa Fe']),
    Provincia('Ohio', _este, ['Akron', 'Cincinnati', 'Cleveland', 'Columbus', 'Dayton', 'Toledo']),
    Provincia('Oklahoma', _centro, ['Broken Arrow', 'Lawton', 'Norman', 'Oklahoma City', 'Tulsa']),
    Provincia('Oregón', _pacifico, ['Bend', 'Eugene', 'Gresham', 'Portland', 'Salem']),
    Provincia('Pensilvania', _este, ['Allentown', 'Erie', 'Filadelfia', 'Harrisburg', 'Pittsburgh', 'Reading']),
    Provincia('Rhode Island', _este, ['Cranston', 'Pawtucket', 'Providence', 'Warwick']),
    Provincia('Tennessee', _centro, ['Chattanooga', 'Clarksville', 'Knoxville', 'Memphis', 'Nashville']),
    Provincia('Texas', _centro, [
      'Austin',
      'Corpus Christi',
      'Dallas',
      'El Paso',
      'Fort Worth',
      'Houston',
      'Laredo',
      'San Antonio',
    ]),
    Provincia('Utah', _montana, ['Ogden', 'Provo', 'Salt Lake City', 'West Jordan', 'West Valley City']),
    Provincia('Vermont', _este, ['Burlington', 'Montpelier', 'Rutland', 'South Burlington']),
    Provincia('Virginia', _este, ['Arlington', 'Chesapeake', 'Newport News', 'Norfolk', 'Richmond', 'Virginia Beach']),
    Provincia('Virginia Occidental', _este, ['Charleston', 'Huntington', 'Morgantown', 'Parkersburg']),
    Provincia('Washington', _pacifico, ['Bellevue', 'Olympia', 'Seattle', 'Spokane', 'Tacoma', 'Vancouver']),
    Provincia('Wisconsin', _centro, ['Green Bay', 'Kenosha', 'Madison', 'Milwaukee', 'Racine']),
    Provincia('Wyoming', _montana, ['Casper', 'Cheyenne', 'Gillette', 'Laramie']),
  ],
);

// ---------------------------------------------------------------- Canadá
const _canada = Pais(
  nombre: 'Canadá',
  bandera: '🇨🇦',
  prefijo: '+1',
  moneda: 'CAD',
  etiquetaProvincia: 'Provincia o territorio',
  etiquetaMunicipio: 'Municipio',
  provinciaInicial: 'Ontario',
  documento: DocumentoIdentidad(
    'Número de ID provincial o pasaporte',
    'Letras y números, p. ej. AB123456',
    r'^[A-Z0-9]{6,20}$',
    'Escribe entre 6 y 20 letras o números',
  ),
  zonas: {
    'America/St_Johns': 'Terranova (UTC−3:30)',
    'America/Halifax': 'Atlántico (UTC−4)',
    'America/Toronto': 'Este (UTC−5)',
    'America/Winnipeg': 'Centro (UTC−6)',
    'America/Regina': 'Saskatchewan (UTC−6)',
    'America/Edmonton': 'Montaña (UTC−7)',
    'America/Whitehorse': 'Yukón (UTC−7)',
    'America/Vancouver': 'Pacífico (UTC−8)',
  },
  provincias: [
    Provincia('Alberta', 'America/Edmonton', ['Calgary', 'Edmonton', 'Lethbridge', 'Red Deer', 'St. Albert']),
    Provincia('Columbia Británica', 'America/Vancouver', [
      'Burnaby',
      'Kelowna',
      'Richmond',
      'Surrey',
      'Vancouver',
      'Victoria',
    ]),
    Provincia('Isla del Príncipe Eduardo', 'America/Halifax', ['Charlottetown', 'Stratford', 'Summerside']),
    Provincia('Manitoba', 'America/Winnipeg', ['Brandon', 'Steinbach', 'Thompson', 'Winnipeg']),
    Provincia('Nuevo Brunswick', 'America/Halifax', ['Dieppe', 'Fredericton', 'Moncton', 'Saint John']),
    Provincia('Nueva Escocia', 'America/Halifax', ['Cape Breton', 'Halifax', 'Kentville', 'Truro']),
    Provincia('Nunavut', 'America/Toronto', ['Arviat', 'Iqaluit', 'Rankin Inlet']),
    Provincia('Ontario', 'America/Toronto', [
      'Brampton',
      'Hamilton',
      'Kitchener',
      'London',
      'Mississauga',
      'Ottawa',
      'Toronto',
      'Windsor',
    ]),
    Provincia('Quebec', 'America/Toronto', ['Gatineau', 'Laval', 'Longueuil', 'Montreal', 'Quebec', 'Sherbrooke']),
    Provincia('Saskatchewan', 'America/Regina', ['Moose Jaw', 'Prince Albert', 'Regina', 'Saskatoon']),
    Provincia('Terranova y Labrador', 'America/St_Johns', ['Corner Brook', 'Gander', 'Mount Pearl', "St. John's"]),
    Provincia('Territorios del Noroeste', 'America/Edmonton', ['Hay River', 'Inuvik', 'Yellowknife']),
    Provincia('Yukón', 'America/Whitehorse', ['Dawson', 'Watson Lake', 'Whitehorse']),
  ],
);

const kPaises = [_cuba, _canada, _eeuu, _mexico];

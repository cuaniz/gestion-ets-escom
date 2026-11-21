import '../../../features/catalogs/data/models/carrera_model.dart';
import '../../../features/catalogs/data/models/salon_model.dart';

/// Áreas de conocimiento que determinan en qué laboratorio/aula se aplica el
/// ETS de cada materia. Cada área tiene su propio pool de salones, de modo que
/// los exámenes caigan en el lugar correcto (laboratorios especializados o
/// aulas generales) y sin traslapes.
enum AreaEts { dsd, programacion, sistemas, redes, ia, general }

/// Datos semilla reales de **ESCOM-IPN (Zacatenco)** usados por el modo
/// *demo offline*: carreras, edificios/salones y los planes de estudio 2020
/// completos (mapa curricular oficial) de las tres carreras de la escuela.
///
/// El [SembradorDatos] los inserta una sola vez en sqflite para que toda la
/// app sea demostrable sin un backend en línea.
abstract final class DatosSemillaEscom {
  // --- Coordenadas del campus (Unidad Profesional Adolfo López Mateos) ---
  static const String _mapaCampusEscom =
      'https://www.google.com/maps/search/?api=1&query=19.504697,-99.146589';

  /// Las tres carreras que imparte la ESCOM.
  static const List<CarreraModel> carreras = <CarreraModel>[
    CarreraModel(
      id: 'isc',
      clave: 'ISC',
      nombre: 'Ingeniería en Sistemas Computacionales',
    ),
    CarreraModel(
      id: 'iia',
      clave: 'IIA',
      nombre: 'Ingeniería en Inteligencia Artificial',
    ),
    CarreraModel(
      id: 'lcd',
      clave: 'LCD',
      nombre: 'Licenciatura en Ciencia de Datos',
    ),
  ];

  // --- Salones de la ESCOM ---
  // Los laboratorios especializados tienen ubicación fija; el resto son aulas
  // generales numeradas como `EdificioPisoSalón` (p. ej. 3212 = Edificio 3,
  // piso 2, salón 12; la planta baja es piso 0).

  static const SalonModel _labDsd1 = SalonModel(
      id: 'lab-dsd-1', nombre: 'LAB DSD 1 · Salón 004', edificio: 'Edificio 3', direccionMapa: _mapaCampusEscom);
  static const SalonModel _labDsd2 = SalonModel(
      id: 'lab-dsd-2', nombre: 'LAB DSD 2 · Salón 004', edificio: 'Edificio 4', direccionMapa: _mapaCampusEscom);

  static const List<SalonModel> _labsProgra = <SalonModel>[
    SalonModel(id: 'lab-prog-1', nombre: 'LAB PROGRA 1 · Salón 105', edificio: 'Edificio 1', direccionMapa: _mapaCampusEscom),
    SalonModel(id: 'lab-prog-2', nombre: 'LAB PROGRA 2 · Salón 106', edificio: 'Edificio 1', direccionMapa: _mapaCampusEscom),
    SalonModel(id: 'lab-prog-3', nombre: 'LAB PROGRA 3 · Salón 107', edificio: 'Edificio 1', direccionMapa: _mapaCampusEscom),
    SalonModel(id: 'lab-prog-4', nombre: 'LAB PROGRA 4 · Salón 108', edificio: 'Edificio 1', direccionMapa: _mapaCampusEscom),
  ];

  static const List<SalonModel> _labsSistemas = <SalonModel>[
    SalonModel(id: 'lab-sis-1', nombre: 'LAB de Sistemas 1 · Salón 102', edificio: 'Edificio 2', direccionMapa: _mapaCampusEscom),
    SalonModel(id: 'lab-sis-2', nombre: 'LAB de Sistemas 2 · Salón 103', edificio: 'Edificio 2', direccionMapa: _mapaCampusEscom),
    SalonModel(id: 'lab-sis-3', nombre: 'LAB de Sistemas 3 · Salón 104', edificio: 'Edificio 2', direccionMapa: _mapaCampusEscom),
    SalonModel(id: 'lab-sis-4', nombre: 'LAB de Sistemas 4 · Salón 105', edificio: 'Edificio 2', direccionMapa: _mapaCampusEscom),
    SalonModel(id: 'lab-sis-5', nombre: 'LAB de Sistemas 5 · Salón 106', edificio: 'Edificio 2', direccionMapa: _mapaCampusEscom),
    SalonModel(id: 'lab-sis-6', nombre: 'LAB de Sistemas 6 · Salón 107', edificio: 'Edificio 2', direccionMapa: _mapaCampusEscom),
  ];

  static const SalonModel _labRedes = SalonModel(
      id: 'lab-redes', nombre: 'LAB de Redes · Salón 104', edificio: 'Edificio 1', direccionMapa: _mapaCampusEscom);

  static const SalonModel _labIa1 = SalonModel(
      id: 'lab-ia-1', nombre: 'LAB de IA 1 · Salón 013', edificio: 'Edificio 3', direccionMapa: _mapaCampusEscom);
  static const SalonModel _labIa2 = SalonModel(
      id: 'lab-ia-2', nombre: 'LAB de IA 2 · Salón 013', edificio: 'Edificio 4', direccionMapa: _mapaCampusEscom);

  /// Números de salón que ya ocupan los laboratorios (se excluyen de las aulas
  /// generales para no usar dos veces el mismo espacio físico).
  static const Set<int> _ocupadosPorLabs = <int>{
    3004, 4004, 1105, 1106, 1107, 1108, 2102, 2103, 2104, 2105, 2106, 2107, 1104, 3013, 4013,
  };

  /// Aulas generales: Edificios 1–4, pisos PB/1/2, salones 02–13, excluyendo
  /// los espacios de los laboratorios.
  static final List<SalonModel> _aulasGenerales = _generarAulasGenerales();

  static List<SalonModel> _generarAulasGenerales() {
    final List<SalonModel> aulas = <SalonModel>[];
    for (int edificio = 1; edificio <= 4; edificio++) {
      for (int piso = 0; piso <= 2; piso++) {
        for (int salon = 2; salon <= 13; salon++) {
          final int numero = edificio * 1000 + piso * 100 + salon;
          if (_ocupadosPorLabs.contains(numero)) {
            continue;
          }
          // Código del salón DENTRO del edificio (piso + número), sin repetir
          // el edificio: p. ej. piso 0 salón 5 -> "005", piso 2 salón 12 -> "212".
          final String codigo = (piso * 100 + salon).toString().padLeft(3, '0');
          aulas.add(SalonModel(
            id: 's-$numero',
            nombre: 'Salón $codigo',
            edificio: 'Edificio $edificio',
            direccionMapa: _mapaCampusEscom,
          ));
        }
      }
    }
    return aulas;
  }

  /// Catálogo completo de salones (laboratorios + aulas generales).
  static final List<SalonModel> salones = <SalonModel>[
    _labDsd1, _labDsd2,
    ..._labsProgra,
    ..._labsSistemas,
    _labRedes,
    _labIa1, _labIa2,
    ..._aulasGenerales,
  ];

  /// Pool de salones permitidos para los ETS de cada área.
  static final Map<AreaEts, List<SalonModel>> salonesPorArea = <AreaEts, List<SalonModel>>{
    AreaEts.dsd: <SalonModel>[_labDsd1, _labDsd2],
    AreaEts.programacion: _labsProgra,
    AreaEts.sistemas: _labsSistemas,
    AreaEts.redes: <SalonModel>[_labRedes],
    AreaEts.ia: <SalonModel>[_labIa1, _labIa2],
    AreaEts.general: _aulasGenerales,
  };

  // --- Clasificación de cada unidad de aprendizaje por área ---

  static const Set<String> _areaDsd = <String>{
    'Fundamentos de Diseño Digital',
    'Diseño de Sistemas Digitales',
    'Arquitectura de Computadoras',
    'Sistemas en Chip',
  };
  static const Set<String> _areaProgramacion = <String>{
    'Fundamentos de Programación',
    'Algoritmos y Estructuras de Datos',
    'Análisis y Diseño de Algoritmos',
    'Paradigmas de Programación',
    'Programación para Ciencia de Datos',
    'Compiladores',
    'Teoría de la Computación',
  };
  static const Set<String> _areaSistemas = <String>{
    'Bases de Datos',
    'Bases de Datos Avanzadas',
    'Sistemas Operativos',
    'Tecnologías para el Desarrollo de Aplicaciones Web',
    'Desarrollo de Aplicaciones Web',
    'Desarrollo de Aplicaciones Móviles Nativas',
    'Programación de Dispositivos Móviles',
    'Ingeniería de Software',
    'Ingeniería de Software para Sistemas Inteligentes',
    'Análisis y Diseño de Sistemas',
    'Desarrollo de Aplicaciones para Análisis de Datos',
  };
  static const Set<String> _areaRedes = <String>{
    'Redes de Computadoras',
    'Aplicaciones para Comunicaciones en Red',
    'Administración de Servicios en Red',
    'Sistemas Distribuidos',
    'Cómputo en la Nube',
    'Internet de las Cosas',
  };
  static const Set<String> _areaIa = <String>{
    'Inteligencia Artificial',
    'Fundamentos de Inteligencia Artificial',
    'Aprendizaje de Máquina',
    'Aprendizaje de Máquina e Inteligencia Artificial',
    'Visión Artificial',
    'Procesamiento Digital de Imágenes',
    'Algoritmos Bioinspirados',
    'Redes Neuronales y Aprendizaje Profundo',
    'Sistemas Multiagentes',
    'Reconocimiento de Voz',
    'Tecnologías de Lenguaje Natural',
    'Procesamiento de Lenguaje Natural',
    'Minería de Datos',
    'Modelado Predictivo',
    'Temas Selectos de Aprendizaje Profundo',
    'Temas Selectos de Inteligencia Artificial',
  };

  /// Determina el área (y por ende el pool de salones) de una materia. Las
  /// materias listadas tienen prioridad; las no listadas (p. ej. optativas
  /// nuevas) se clasifican por palabras clave y, si no encajan, van a aulas
  /// generales.
  static AreaEts areaDe(String materia) {
    if (_areaDsd.contains(materia)) return AreaEts.dsd;
    if (_areaProgramacion.contains(materia)) return AreaEts.programacion;
    if (_areaSistemas.contains(materia)) return AreaEts.sistemas;
    if (_areaRedes.contains(materia)) return AreaEts.redes;
    if (_areaIa.contains(materia)) return AreaEts.ia;

    final String n = _normalizar(materia);
    if (n.contains('inteligencia artificial') ||
        n.contains('aprendizaje') ||
        n.contains('neuronal') ||
        n.contains('vision artificial') ||
        n.contains('lenguaje natural') ||
        n.contains('reconocimiento de voz') ||
        n.contains('bioinspirad')) {
      return AreaEts.ia;
    }
    if (n.contains('redes de computadoras') ||
        n.contains('comunicaciones en red') ||
        n.contains('servicios en red') ||
        n.contains('distribuid') ||
        n.contains('en la nube')) {
      return AreaEts.redes;
    }
    if (n.contains('base de datos') ||
        n.contains('bases de datos') ||
        n.contains('aplicaciones web') ||
        n.contains('desarrollo de aplicaciones') ||
        n.contains('aplicaciones moviles') ||
        n.contains('dispositivos moviles') ||
        n.contains('sistema operativo') ||
        n.contains('sistemas operativos') ||
        n.contains('ingenieria de software')) {
      return AreaEts.sistemas;
    }
    if (n.contains('programacion') ||
        n.contains('algoritmo') ||
        n.contains('compilador') ||
        n.contains('paradigma')) {
      return AreaEts.programacion;
    }
    if (n.contains('diseno digital') ||
        n.contains('sistemas digitales') ||
        n.contains('arquitectura de computadora') ||
        n.contains('chip')) {
      return AreaEts.dsd;
    }
    return AreaEts.general;
  }

  /// Academia responsable del ETS según el área o nombre de la unidad de
  /// aprendizaje en la ESCOM-IPN.
  static String academiaDe(AreaEts area, String materia) {
    final String n = _normalizar(materia);
    switch (area) {
      case AreaEts.dsd:
        return 'Academia de Sistemas Digitales';
      case AreaEts.programacion:
        return 'Academia de Fundamentos de Programación y Algoritmia';
      case AreaEts.sistemas:
        return 'Academia de Ingeniería de Software y Bases de Datos';
      case AreaEts.redes:
        return 'Academia de Redes y Sistemas Distribuidos';
      case AreaEts.ia:
        return 'Academia de Inteligencia Artificial y Ciencia de Datos';
      case AreaEts.general:
        if (n.contains('calculo') ||
            n.contains('algebra') ||
            n.contains('ecuacion') ||
            n.contains('probabilidad') ||
            n.contains('estadistica') ||
            n.contains('matematic') ||
            n.contains('estocastic') ||
            n.contains('numerico')) {
          return 'Academia de Ciencias Básicas';
        }
        if (n.contains('circuito') ||
            n.contains('electronica') ||
            n.contains('senal') ||
            n.contains('instrumentacion') ||
            n.contains('mecanica')) {
          return 'Academia de Sistemas Electrónicos';
        }
        return 'Academia de Gestión y Formación Integral';
    }
  }

  /// Indicaciones estándar de ESCOM-IPN para presentar el ETS según el área.
  static String indicacionesDe(AreaEts area) {
    switch (area) {
      case AreaEts.dsd:
        return 'Presentar credencial IPN vigente y comprobante SAES impreso 20 min antes. '
            'Verifica con la academia si se requiere práctica o simulación previa en laboratorio.';
      case AreaEts.programacion:
        return 'Presentar credencial IPN vigente y comprobante SAES impreso 20 min antes. '
            'Evaluación teórico-práctica en laboratorio; consulta si la academia solicita proyecto previo.';
      case AreaEts.sistemas:
        return 'Presentar credencial IPN vigente y comprobante SAES impreso 20 min antes. '
            'Revisa los avisos de la academia por posible entrega o defensa de proyecto.';
      case AreaEts.redes:
        return 'Presentar credencial IPN vigente y comprobante SAES impreso 20 min antes. '
            'Verifica si la academia evalúa topología o práctica en laboratorio de redes.';
      case AreaEts.ia:
        return 'Presentar credencial IPN vigente y comprobante SAES impreso 20 min antes. '
            'Confirma con la academia si se requiere entrega previa de libreta o modelo entrenado.';
      case AreaEts.general:
        return 'Presentar credencial IPN vigente y comprobante SAES impreso 20 min antes. '
            'Lleva pluma, lápiz y calculadora científica no programable si la materia lo permite.';
    }
  }

  /// Normaliza texto (minúsculas, sin acentos) para la clasificación por
  /// palabras clave de [areaDe].
  static String _normalizar(String texto) {
    const Map<String, String> equivalencias = <String, String>{
      'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n',
    };
    final StringBuffer salida = StringBuffer();
    for (final int unidad in texto.toLowerCase().runes) {
      final String c = String.fromCharCode(unidad);
      salida.write(equivalencias[c] ?? c);
    }
    return salida.toString();
  }

  /// Profesor evaluador asignado a una **materia específica** (nombres reales
  /// de la planta docente de ESCOM, tomados del SAES). Tiene prioridad sobre
  /// el pool [profesores]; las materias que no aparezcan aquí usan el pool.
  ///
  /// La clave debe coincidir EXACTAMENTE con el nombre de la unidad de
  /// aprendizaje usado en [planesEstudio]. Como muchas materias se comparten
  /// entre carreras (p. ej. "Cálculo" en ISC, IIA y LCD), un mismo registro
  /// aplica a las tres.
  static const Map<String, String> profesoresPorMateria = <String, String>{
    // --- Tronco común / ISC (SAES, Plan 2020 Matutino) ---
    'Fundamentos de Programación': 'Reséndiz Muñoz Rocío',
    'Matemáticas Discretas': 'Herrera Yáñez Crispín',
    'Cálculo': 'Dorantes Villa Claudia Jisela',
    'Análisis Vectorial': 'Guzmán Aguilar Florencio',
    'Comunicación Oral y Escrita': 'Sánchez Moreno Adriana de la P.',
    'Álgebra Lineal': 'Guzmán Aguilar Florencio',
    'Cálculo Aplicado': 'Viveros Vela Karina',
    'Mecánica y Electromagnetismo': 'Salinas Hernández Encarnación',
    'Ingeniería, Ética y Sociedad': 'Arredondo Sánchez Ana Laura',
    'Fundamentos Económicos': 'Castillo Marrufo Juan Antonio',
    'Algoritmos y Estructuras de Datos': 'Tecla Parra Roberto',
    'Análisis y Diseño de Algoritmos': 'Díaz Santiago Ricardo Felipe',
    'Paradigmas de Programación': 'Dávalos López José Carlos',
    'Ecuaciones Diferenciales': 'Silva Martínez Jorge Javier',
    'Fundamentos de Diseño Digital': 'Díaz Toala Iván',
    'Circuitos Eléctricos': 'Alcántara Méndez Alberto Jesús',
    'Bases de Datos': 'Chavarría Báez Lorena',
    'Finanzas Empresariales': 'Galiñanes Rodríguez María Gabriela',
    'Teoría de la Computación': 'Juárez Martínez Genaro',
    'Probabilidad y Estadística': 'Chávez Lima Eduardo',
    'Matemáticas Avanzadas para la Ingeniería': 'Cervantes Espinosa Luis Moctezuma',
    'Diseño de Sistemas Digitales': 'Testa Nava Alexis',
    'Electrónica Analógica': 'Durán Camarillo Edmundo René',
    'Tecnologías para el Desarrollo de Aplicaciones Web': 'Bautista Rosales Sandra Ivette',
    'Sistemas Operativos': 'Cortés Galicia Jorge',
    'Compiladores': 'Ortigoza Campos Andrés',
    'Procesamiento Digital de Señales': 'Mújica Ascencio César',
    'Arquitectura de Computadoras': 'Gómez Mayorga Margarita Elizabeth',
    'Instrumentación y Control': 'Ortega González Rubén',
    'Análisis y Diseño de Sistemas': 'Peredo Valderrama Rubén',
    'Formulación y Evaluación de Proyectos Informáticos': 'Rodríguez Flores Eduardo',
    'Redes de Computadoras': 'Alcaraz Torres Juan Jesús',
    'Inteligencia Artificial': 'Román Godínez Rodrigo Francisco',
    'Sistemas en Chip': 'Aguilar Sánchez Fernando',
    'Métodos Cuantitativos para la Toma de Decisiones': 'Márquez Arreguín Guillermo',
    'Seguridad Informática': 'García Cortés Rocío',
    'Minería de Datos': 'Ocampo Botello Fabiola',
    'Ingeniería de Software': 'Rojas Mexicano Ismael',
    'Aplicaciones para Comunicaciones en Red': 'Moreno Cervantes Axel Ernesto',
    'Desarrollo de Aplicaciones Móviles Nativas': 'Rivera de la Rosa Mónica',
    'Introducción a la Criptografía': 'Cortez Duarte Nidia Asunción',
    'Internet de las Cosas': 'Lerma Magaña Carlos',
    'Sistemas Distribuidos': 'Carreto Arellano Chadwick',
    'Administración de Servicios en Red': 'Martínez Rosales Ricardo',
    'Desarrollo de Habilidades Sociales para la Alta Dirección': 'Dorantes Cordero Martha Margarita',
    'Gestión Empresarial': 'Maldonado Muñoz Miguel Ángel',
    'Liderazgo Personal': 'Centeno Arrazola María Soledad',

    // --- IIA (Inteligencia Artificial) ---
    'Cálculo Multivariable': 'Hernández Vásquez César',
    'Fundamentos de Inteligencia Artificial': 'Salazar Urbina Álvaro',
    'Procesamiento Digital de Imágenes': 'Cruz Meza María Elena',
    'Aprendizaje de Máquina': 'Martínez Hernández Guadalupe Ana Gabriela',
    'Visión Artificial': 'Serrano Talamantes J. Félix',
    'Procesamiento de Señales': 'Díaz Toala Iván',
    'Algoritmos Bioinspirados': 'Uriarte Arcia Abril Valeria',
    'Tecnologías de Lenguaje Natural': 'Moreno Galván Elizabeth',
    'Cómputo Paralelo': 'Gutiérrez Aldana Eduardo',
    'Redes Neuronales y Aprendizaje Profundo': 'García Salas Horacio Alberto',
    'Ingeniería de Software para Sistemas Inteligentes': 'Carreto Arellano Chadwick',
    'Metodología de la Investigación y Divulgación Científica': 'Celis Domínguez Adriana Berenice',
    'Cómputo en la Nube': 'Carreto Arellano Chadwick', // área afín: sistemas distribuidos
    'Sistemas Multiagentes': 'Ortiz Castillo Marco Antonio',
    'Reconocimiento de Voz': 'Carmona García Enrique Alfonso',
    'Interacción Humano-Máquina': 'Maldonado Castillo Idalia',
    'Programación de Dispositivos Móviles': 'Rivera de la Rosa Mónica', // área afín: apps móviles

    // --- LCD (Ciencia de Datos) ---
    'Introducción a la Ciencia de Datos': 'Rosas Carrillo Ary Shared',
    'Ética y Legalidad': 'Ramírez Guzmán Alicia Marcela',
    'Programación para Ciencia de Datos': 'Ramírez Morales Mario Augusto',
    'Probabilidad': 'Cruz Rojas Jorge Alberto',
    'Métodos Numéricos': 'Gutiérrez Aldana Eduardo',
    'Desarrollo de Aplicaciones Web': 'Bautista Rosales Sandra Ivette',
    'Cómputo de Alto Desempeño': 'Cruz Torres Benjamín',
    'Estadística': 'García Blanquel Claudia',
    'Bases de Datos Avanzadas': 'Portillo Cedillo Manuel',
    'Desarrollo de Aplicaciones para Análisis de Datos': 'López Gómez Alejandro',
    'Matemáticas Avanzadas para Ciencia de Datos': 'Díaz Sánchez Hugo',
    'Procesos Estocásticos': 'Rangel Nahum Carlos Alexis',
    'Aprendizaje de Máquina e Inteligencia Artificial': 'Reyes Vera Abdiel',
    'Analítica y Visualización de Datos': 'López Gómez Alejandro',
    'Modelado Predictivo': 'García Blanquel Claudia',
    'Procesamiento de Lenguaje Natural': 'Ortiz Castillo Marco Antonio',
    'Análisis de Series de Tiempo': 'García Blanquel Claudia',
    'Analítica Avanzada de Datos': 'Núñez Prado César Jesús',
    'Bioinformática Básica': 'García Blanquel Claudia', // área afín: análisis de datos
    'Sistemas de Información Geográfica': 'Torres Ruiz Miguel Jesús',
    'Big Data': 'Román Godínez Rodrigo Francisco',
    'Modelos Econométricos': 'Reyes Vera Abdiel',
    'Administración de Proyectos de TI': 'Guzmán Flores Jessie Paulina',
    'Temas Selectos de Aprendizaje Profundo': 'García Salas Horacio Alberto',
    'Temas Selectos de Inteligencia Artificial': 'Román Godínez Rodrigo Francisco', // área afín: IA
  };

  /// Pool de profesores evaluadores (nombres de ejemplo) repartidos entre las
  /// materias que aún no tienen un docente asignado en [profesoresPorMateria].
  static const List<String> profesores = <String>[
    'Ing. José Antonio Ortiz Ramírez',
    'Dra. Laura Méndez Castillo',
    'M. en C. Roberto Sánchez Pérez',
    'Dr. Miguel Ángel Rivera López',
    'M. en C. Ana Karen Torres Díaz',
    'Ing. Fernando Gutiérrez Rangel',
    'Dra. Patricia Hernández Soto',
    'M. en C. Luis Enrique Vargas Cruz',
    'Dr. Carlos Eduardo Núñez Mora',
    'Ing. Gabriela Ramírez Flores',
  ];

  /// Plan de estudios 2020 por carrera → semestre → unidades de aprendizaje.
  /// Fuente: mapas curriculares oficiales de la ESCOM (vigencia 2020).
  static const Map<String, Map<int, List<String>>> planesEstudio =
      <String, Map<int, List<String>>>{
    'isc': <int, List<String>>{
      1: <String>[
        'Cálculo',
        'Análisis Vectorial',
        'Matemáticas Discretas',
        'Comunicación Oral y Escrita',
        'Fundamentos de Programación',
      ],
      2: <String>[
        'Álgebra Lineal',
        'Cálculo Aplicado',
        'Mecánica y Electromagnetismo',
        'Ingeniería, Ética y Sociedad',
        'Fundamentos Económicos',
        'Algoritmos y Estructuras de Datos',
      ],
      3: <String>[
        'Ecuaciones Diferenciales',
        'Circuitos Eléctricos',
        'Fundamentos de Diseño Digital',
        'Bases de Datos',
        'Finanzas Empresariales',
        'Paradigmas de Programación',
        'Análisis y Diseño de Algoritmos',
      ],
      4: <String>[
        'Probabilidad y Estadística',
        'Matemáticas Avanzadas para la Ingeniería',
        'Electrónica Analógica',
        'Diseño de Sistemas Digitales',
        'Tecnologías para el Desarrollo de Aplicaciones Web',
        'Sistemas Operativos',
        'Teoría de la Computación',
      ],
      5: <String>[
        'Procesamiento Digital de Señales',
        'Instrumentación y Control',
        'Arquitectura de Computadoras',
        'Análisis y Diseño de Sistemas',
        'Formulación y Evaluación de Proyectos Informáticos',
        'Compiladores',
        'Redes de Computadoras',
      ],
      6: <String>[
        'Sistemas en Chip',
        'Seguridad Informática',
        'Minería de Datos',
        'Métodos Cuantitativos para la Toma de Decisiones',
        'Ingeniería de Software',
        'Inteligencia Artificial',
        'Aplicaciones para Comunicaciones en Red',
      ],
      7: <String>[
        'Desarrollo de Aplicaciones Móviles Nativas',
        'Introducción a la Criptografía',
        'Internet de las Cosas',
        'Sistemas Distribuidos',
        'Administración de Servicios en Red',
      ],
      8: <String>[
        'Desarrollo de Habilidades Sociales para la Alta Dirección',
        'Gestión Empresarial',
        'Liderazgo Personal',
      ],
    },
    'iia': <int, List<String>>{
      1: <String>[
        'Fundamentos de Programación',
        'Matemáticas Discretas',
        'Cálculo',
        'Mecánica y Electromagnetismo',
        'Fundamentos Económicos',
        'Comunicación Oral y Escrita',
      ],
      2: <String>[
        'Algoritmos y Estructuras de Datos',
        'Álgebra Lineal',
        'Cálculo Multivariable',
        'Fundamentos de Diseño Digital',
        'Ingeniería, Ética y Sociedad',
        'Finanzas Empresariales',
      ],
      3: <String>[
        'Análisis y Diseño de Algoritmos',
        'Paradigmas de Programación',
        'Ecuaciones Diferenciales',
        'Bases de Datos',
        'Diseño de Sistemas Digitales',
        'Liderazgo Personal',
      ],
      4: <String>[
        'Fundamentos de Inteligencia Artificial',
        'Probabilidad y Estadística',
        'Matemáticas Avanzadas para la Ingeniería',
        'Tecnologías para el Desarrollo de Aplicaciones Web',
        'Análisis y Diseño de Sistemas',
        'Procesamiento Digital de Imágenes',
      ],
      5: <String>[
        'Aprendizaje de Máquina',
        'Visión Artificial',
        'Teoría de la Computación',
        'Procesamiento de Señales',
        'Algoritmos Bioinspirados',
        'Tecnologías de Lenguaje Natural',
      ],
      6: <String>[
        'Cómputo Paralelo',
        'Redes Neuronales y Aprendizaje Profundo',
        'Ingeniería de Software para Sistemas Inteligentes',
        'Metodología de la Investigación y Divulgación Científica',
        'Cómputo en la Nube',
        'Sistemas Multiagentes',
      ],
      7: <String>[
        'Reconocimiento de Voz',
        'Formulación y Evaluación de Proyectos Informáticos',
        'Interacción Humano-Máquina',
        'Programación de Dispositivos Móviles',
      ],
      8: <String>[
        'Gestión Empresarial',
        'Desarrollo de Habilidades Sociales para la Alta Dirección',
      ],
    },
    'lcd': <int, List<String>>{
      1: <String>[
        'Fundamentos de Programación',
        'Matemáticas Discretas',
        'Cálculo',
        'Comunicación Oral y Escrita',
        'Introducción a la Ciencia de Datos',
      ],
      2: <String>[
        'Algoritmos y Estructuras de Datos',
        'Álgebra Lineal',
        'Cálculo Multivariable',
        'Ética y Legalidad',
        'Fundamentos Económicos',
      ],
      3: <String>[
        'Análisis y Diseño de Algoritmos',
        'Programación para Ciencia de Datos',
        'Probabilidad',
        'Bases de Datos',
        'Métodos Numéricos',
        'Finanzas Empresariales',
      ],
      4: <String>[
        'Desarrollo de Aplicaciones Web',
        'Cómputo de Alto Desempeño',
        'Estadística',
        'Bases de Datos Avanzadas',
        'Desarrollo de Aplicaciones para Análisis de Datos',
        'Liderazgo Personal',
      ],
      5: <String>[
        'Minería de Datos',
        'Matemáticas Avanzadas para Ciencia de Datos',
        'Procesos Estocásticos',
        'Aprendizaje de Máquina e Inteligencia Artificial',
        'Analítica y Visualización de Datos',
        'Metodología de la Investigación y Divulgación Científica',
      ],
      6: <String>[
        'Modelado Predictivo',
        'Procesamiento de Lenguaje Natural',
        'Análisis de Series de Tiempo',
        'Analítica Avanzada de Datos',
        'Bioinformática Básica',
        'Sistemas de Información Geográfica',
      ],
      7: <String>[
        'Big Data',
        'Modelos Econométricos',
        'Administración de Proyectos de TI',
        'Temas Selectos de Aprendizaje Profundo',
        'Temas Selectos de Inteligencia Artificial',
      ],
      8: <String>[
        'Desarrollo de Habilidades Sociales para la Alta Dirección',
        'Gestión Empresarial',
      ],
    },
  };
}

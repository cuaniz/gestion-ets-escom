/// Scraper del calendario oficial de ETS de ESCOM-IPN.
library;

export 'src/modelos.dart';
export 'src/normalizadores.dart'
    show
        normalizarTexto,
        corregirMayusculas,
        claveEntrada,
        parsearHorario,
        parsearSalon,
        SalonInterpretado,
        parsearFecha,
        parsearTitulo,
        limpiarUrl,
        validarCorreo,
        detectarRequiereProyecto,
        detectarRequiereCorreo;
export 'src/parser_calendario.dart'
    show parsearCalendario, urlCalendarioOficial;
export 'src/firestore/almacen_calendario.dart';
export 'src/firestore/conexion.dart';
export 'src/firestore/valores_firestore.dart';
export 'src/frecuencia.dart';
export 'src/guias.dart';
export 'src/sincronizador.dart';
export 'src/descarga.dart';

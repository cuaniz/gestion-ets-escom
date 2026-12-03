/// Scraper del calendario oficial de ETS de ESCOM-IPN.
library;

export 'src/modelos.dart';
export 'src/normalizadores.dart'
    show
        normalizarTexto,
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
export 'src/parser_calendario.dart' show parsearCalendario, urlCalendarioOficial;

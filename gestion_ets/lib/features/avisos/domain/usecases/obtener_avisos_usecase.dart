import '../../../../core/error/failures.dart';
import '../entities/aviso.dart';
import '../repositories/avisos_repository.dart';

/// Avisos guardados en el teléfono y cuándo se descargaron.
class AvisosGuardados {
  const AvisosGuardados({required this.avisos, required this.guardadoEn});

  final List<Aviso> avisos;
  final DateTime guardadoEn;
}

/// Dónde se guardan los últimos avisos para verlos sin internet.
abstract interface class AvisosCache {
  Future<AvisosGuardados?> leer();
  Future<void> guardar(AvisosGuardados guardados);
}

/// Resultado para la pantalla: los avisos y si vienen de la caché (sin
/// conexión) junto con la fecha de esa copia.
class TablonAvisos {
  const TablonAvisos({
    required this.avisos,
    this.sinConexion = false,
    this.guardadoEn,
  });

  final List<Aviso> avisos;
  final bool sinConexion;
  final DateTime? guardadoEn;
}

/// **Tablón de avisos** offline-first: descarga de la nube y guarda una
/// copia; si no hay internet, muestra la copia guardada.
class ObtenerAvisosUseCase {
  const ObtenerAvisosUseCase({
    required AvisosRepository repositorio,
    required AvisosCache cache,
    DateTime Function()? reloj,
  })  : _repositorio = repositorio,
        _cache = cache,
        _reloj = reloj ?? DateTime.now;

  final AvisosRepository _repositorio;
  final AvisosCache _cache;
  final DateTime Function() _reloj;

  Future<TablonAvisos> ejecutar() async {
    try {
      final List<Aviso> avisos = await _repositorio.listar();
      await _cache.guardar(AvisosGuardados(avisos: avisos, guardadoEn: _reloj()));
      return TablonAvisos(avisos: avisos);
    } on Failure {
      final AvisosGuardados? guardados = await _cache.leer();
      if (guardados == null) {
        rethrow;
      }
      return TablonAvisos(
        avisos: ordenarAvisos(guardados.avisos),
        sinConexion: true,
        guardadoEn: guardados.guardadoEn,
      );
    }
  }
}

/// Fechas clave de todos los avisos desde [hoy] en adelante, en orden, con
/// el aviso al que pertenecen.
List<({FechaClave fecha, Aviso aviso})> proximasFechasClave(
  Iterable<Aviso> avisos,
  DateTime hoy,
) {
  final DateTime dia = DateTime(hoy.year, hoy.month, hoy.day);
  return <({FechaClave fecha, Aviso aviso})>[
    for (final Aviso a in avisos)
      for (final FechaClave f in a.fechasClave)
        if (!f.fecha.isBefore(dia)) (fecha: f, aviso: a),
  ]..sort((a, b) => a.fecha.fecha.compareTo(b.fecha.fecha));
}

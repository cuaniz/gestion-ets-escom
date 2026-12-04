import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/local/app_database.dart';
import '../../domain/repositories/examen_repository.dart';
import '../models/examen_model.dart';

/// Estado de sincronización de un examen guardado en la caché local.
///
/// - [sincronizado]: coincide con el backend; se reemplaza en cada sincronización.
/// - [pendiente]: alta o cambio hecho sin conexión que falta subir.
/// - [eliminado]: baja hecha sin conexión que falta aplicar en el backend
///   (se oculta en consultas pero se conserva hasta confirmarla).
enum EstadoSync {
  sincronizado('sincronizado'),
  pendiente('pendiente'),
  eliminado('eliminado');

  const EstadoSync(this.valor);

  final String valor;

  static EstadoSync desdeValor(Object? valor) => EstadoSync.values.firstWhere(
        (EstadoSync e) => e.valor == valor,
        orElse: () => EstadoSync.sincronizado,
      );
}

/// Cambio local pendiente de subir al backend.
class CambioPendiente {
  const CambioPendiente(this.examen, this.estado);

  final ExamenModel examen;
  final EstadoSync estado;
}

/// Fuente de datos local: caché *offline-first* de la oferta de exámenes
/// respaldada por sqflite. Permite que el buscador y el panel administrativo
/// sigan funcionando sin conexión a internet.
class ExamenLocalDataSource {
  const ExamenLocalDataSource(this._bd);

  final AppDatabase _bd;

  static const String _columnaEstado = 'estado_sync';
  static final String _soloVisibles =
      "$_columnaEstado != '${EstadoSync.eliminado.valor}'";

  Future<List<ExamenModel>> obtenerTodos() async {
    try {
      final Database db = await _bd.bd;
      final List<Map<String, dynamic>> filas = await db.query(
        AppConstants.tableExamenes,
        where: _soloVisibles,
        orderBy: 'fecha ASC',
      );
      return filas.map(ExamenModel.desdeFilaLocal).toList();
    } on DatabaseException {
      throw const CacheException(
          'No fue posible leer la oferta de exámenes guardada');
    }
  }

  Future<List<ExamenModel>> buscar(FiltrosExamen filtros) async {
    try {
      final Database db = await _bd.bd;
      final List<String> condiciones = <String>[_soloVisibles];
      final List<Object?> argumentos = <Object?>[];

      if (filtros.carreraId != null) {
        condiciones.add('carrera_id = ?');
        argumentos.add(filtros.carreraId);
      }
      if (filtros.semestre != null) {
        // Semestre 0 = desconocido (materias que no aparecen en los planes,
        // como las optativas): el filtro no las oculta.
        condiciones.add('(semestre = ? OR semestre = 0)');
        argumentos.add(filtros.semestre);
      }
      if (filtros.turno != null) {
        condiciones.add('turno = ?');
        argumentos.add(filtros.turno!.etiqueta);
      }
      if (filtros.tipoPeriodo != null) {
        condiciones.add('tipo_periodo = ?');
        argumentos.add(filtros.tipoPeriodo!.etiqueta);
      }

      final List<Map<String, dynamic>> filas = await db.query(
        AppConstants.tableExamenes,
        where: condiciones.join(' AND '),
        whereArgs: argumentos.isEmpty ? null : argumentos,
        orderBy: 'fecha ASC',
      );

      List<ExamenModel> modelos = filas
          .map(ExamenModel.desdeFilaLocal)
          // La fecha se compara en hora local (en SQLite está en UTC).
          .where((ExamenModel e) => filtros.coincideFecha(e.fecha))
          .toList();

      // El filtro por materia se aplica aquí (no en SQL) para que sea
      // insensible a acentos y mayúsculas: así "Calculo" encuentra "Cálculo".
      final String? unidad = filtros.unidadAprendizaje?.trim();
      if (unidad != null && unidad.isNotEmpty) {
        final String consulta = _normalizar(unidad);
        modelos = modelos
            .where((ExamenModel e) =>
                _normalizar(e.unidadAprendizaje).contains(consulta))
            .toList();
      }
      return modelos;
    } on DatabaseException {
      throw const CacheException(
          'No fue posible filtrar la oferta de exámenes guardada');
    }
  }

  /// Normaliza un texto para búsquedas tolerantes (minúsculas y sin acentos).
  /// Expuesto para pruebas del buscador inteligente.
  @visibleForTesting
  String normalizarParaBusqueda(String texto) => _normalizar(texto);

  /// Normaliza un texto para búsquedas tolerantes: minúsculas y sin acentos.
  String _normalizar(String texto) {
    const Map<String, String> equivalencias = <String, String>{
      'á': 'a',
      'à': 'a',
      'ä': 'a',
      'â': 'a',
      'é': 'e',
      'è': 'e',
      'ë': 'e',
      'ê': 'e',
      'í': 'i',
      'ì': 'i',
      'ï': 'i',
      'î': 'i',
      'ó': 'o',
      'ò': 'o',
      'ö': 'o',
      'ô': 'o',
      'ú': 'u',
      'ù': 'u',
      'ü': 'u',
      'û': 'u',
      'ñ': 'n',
    };
    final StringBuffer salida = StringBuffer();
    for (final int unidad in texto.toLowerCase().runes) {
      final String caracter = String.fromCharCode(unidad);
      salida.write(equivalencias[caracter] ?? caracter);
    }
    return salida.toString();
  }

  Future<ExamenModel?> obtenerPorId(String id) async {
    try {
      final Database db = await _bd.bd;
      final List<Map<String, dynamic>> filas = await db.query(
        AppConstants.tableExamenes,
        where: 'id = ? AND $_soloVisibles',
        whereArgs: <Object?>[id],
        limit: 1,
      );
      if (filas.isEmpty) {
        return null;
      }
      return ExamenModel.desdeFilaLocal(filas.first);
    } on DatabaseException {
      throw const CacheException('No fue posible leer el examen guardado');
    }
  }

  /// Sustituye toda la tabla — usado tras sincronizar con el backend.
  Future<void> reemplazarTodo(List<ExamenModel> examenes) async {
    try {
      await _bd.reemplazarTabla(
        AppConstants.tableExamenes,
        examenes.map((ExamenModel e) => e.aFilaLocal()).toList(),
      );
    } on DatabaseException {
      throw const CacheException(
          'No fue posible guardar la oferta de exámenes');
    }
  }

  /// Guarda o reemplaza un examen. Con [estado] = [EstadoSync.pendiente] el
  /// cambio queda en la cola para subirse en la próxima sincronización.
  Future<void> guardarUno(
    ExamenModel examen, {
    EstadoSync estado = EstadoSync.sincronizado,
  }) async {
    try {
      final Database db = await _bd.bd;
      await db.insert(
        AppConstants.tableExamenes,
        <String, Object?>{...examen.aFilaLocal(), _columnaEstado: estado.valor},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } on DatabaseException {
      throw const CacheException('No fue posible guardar el examen');
    }
  }

  /// Borra físicamente el examen de la caché.
  Future<void> eliminar(String id) async {
    try {
      final Database db = await _bd.bd;
      await db.delete(
        AppConstants.tableExamenes,
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    } on DatabaseException {
      throw const CacheException('No fue posible eliminar el examen guardado');
    }
  }

  /// Baja hecha sin conexión: oculta el examen y la deja en la cola.
  Future<void> marcarEliminado(String id) async {
    try {
      final Database db = await _bd.bd;
      await db.update(
        AppConstants.tableExamenes,
        <String, Object?>{_columnaEstado: EstadoSync.eliminado.valor},
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    } on DatabaseException {
      throw const CacheException('No fue posible eliminar el examen guardado');
    }
  }

  /// Altas, cambios y bajas hechas sin conexión que faltan por subir.
  Future<List<CambioPendiente>> obtenerPendientes() async {
    try {
      final Database db = await _bd.bd;
      final List<Map<String, dynamic>> filas = await db.query(
        AppConstants.tableExamenes,
        where: '$_columnaEstado != ?',
        whereArgs: <Object?>[EstadoSync.sincronizado.valor],
      );
      return filas
          .map(
            (Map<String, dynamic> fila) => CambioPendiente(
              ExamenModel.desdeFilaLocal(fila),
              EstadoSync.desdeValor(fila[_columnaEstado]),
            ),
          )
          .toList();
    } on DatabaseException {
      throw const CacheException('No fue posible leer los cambios pendientes');
    }
  }

  /// Marca un cambio pendiente como aplicado en el backend: elimina la fila
  /// local [idLocal] y, si se recibe, guarda la versión del servidor.
  Future<void> confirmarSincronizado(
      String idLocal, ExamenModel? remoto) async {
    try {
      final Database db = await _bd.bd;
      await db.transaction((Transaction txn) async {
        await txn.delete(
          AppConstants.tableExamenes,
          where: 'id = ?',
          whereArgs: <Object?>[idLocal],
        );
        if (remoto != null) {
          await txn.insert(
            AppConstants.tableExamenes,
            <String, Object?>{
              ...remoto.aFilaLocal(),
              _columnaEstado: EstadoSync.sincronizado.valor,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      });
    } on DatabaseException {
      throw const CacheException('No fue posible actualizar la caché local');
    }
  }

  /// Aplica la oferta del backend sin perder los cambios pendientes: solo
  /// reemplaza las filas ya sincronizadas y respeta las que siguen en cola.
  Future<void> aplicarSincronizados(List<ExamenModel> remotos) async {
    try {
      final Database db = await _bd.bd;
      await db.transaction((Transaction txn) async {
        await txn.delete(
          AppConstants.tableExamenes,
          where: '$_columnaEstado = ?',
          whereArgs: <Object?>[EstadoSync.sincronizado.valor],
        );
        for (final ExamenModel examen in remotos) {
          await txn.insert(
            AppConstants.tableExamenes,
            <String, Object?>{
              ...examen.aFilaLocal(),
              _columnaEstado: EstadoSync.sincronizado.valor,
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      });
    } on DatabaseException {
      throw const CacheException(
          'No fue posible guardar la oferta de exámenes');
    }
  }
}

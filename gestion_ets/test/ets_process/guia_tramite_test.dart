import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/constants/app_constants.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/features/ets_process/data/ets_proceso_local_datasource.dart';
import 'package:gestion_ets/features/ets_process/data/guia_repository.dart';
import 'package:gestion_ets/features/ets_process/domain/entities/ets_proceso_models.dart';
import 'package:gestion_ets/features/ets_process/presentation/providers/ets_proceso_provider.dart';
import 'package:gestion_ets/features/ets_process/presentation/screens/guia_contenido_admin_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RepoFalso implements GuiaRepository {
  _RepoFalso(this.respuesta);

  Object? respuesta;
  GuiaTramite? publicada;

  @override
  Future<GuiaTramite?> descargar() async {
    final Object? r = respuesta;
    if (r is Failure) {
      throw r;
    }
    return r as GuiaTramite?;
  }

  @override
  Future<void> publicar(GuiaTramite guia) async {
    final Object? r = respuesta;
    if (r is Failure) {
      throw r;
    }
    publicada = guia;
  }
}

void main() {
  group('GuiaTramite', () {
    test('por defecto tiene el trámite presencial de ESCOM y los documentos', () {
      final GuiaTramite g = GuiaTramite.porDefecto();
      expect(g.pasos.map((PasoChecklistInfo p) => p.id), <String>[
        'elegir_materias',
        'pagar',
        'ventanilla',
        'verificar_saes',
        'presentarse',
      ]);
      expect(g.documentos.map((DocumentoRequisito d) => d.titulo), contains('Credencial vigente'));
    });

    test('ida y vuelta por JSON', () {
      final GuiaTramite g = GuiaTramite.porDefecto().copyWith(
        convocatoria: ConvocatoriaEts.porDefecto().copyWith(costoPorExamen: 250),
        documentos: const <DocumentoRequisito>[
          DocumentoRequisito(id: 'x', titulo: 'Otro documento'),
        ],
      );
      final GuiaTramite leida =
          GuiaTramite.fromJson(jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>);
      expect(leida.convocatoria.costoPorExamen, 250);
      expect(leida.documentos.single.titulo, 'Otro documento');
      expect(leida.pasos.length, 5);
    });

    test('lo que falta o viene vacío se toma de la de por defecto', () {
      final GuiaTramite g = GuiaTramite.fromJson(<String, dynamic>{
        'pasos': <Object?>[],
        'documentos': <Object?>[
          <String, Object?>{'id': '', 'titulo': 'sin id'},
        ],
      });
      expect(g.pasos, ChecklistOficialEts.pasos);
      expect(g.documentos, ChecklistOficialEts.documentos);
      expect(g.convocatoria.periodo, ConvocatoriaEts.porDefecto().periodo);
    });

    test('idNuevo quita acentos y no repite', () {
      expect(idNuevo('Constancia de inscripción', <String>[]), 'constancia_de_inscripcion');
      expect(idNuevo('Pagar', <String>['pagar']), 'pagar_2');
      expect(idNuevo('¿?', <String>[]), 'elemento');
    });
  });

  group('copia local y sincronización', () {
    late SharedPreferences prefs;

    ProviderContainer contenedor(GuiaRepository repo) {
      final ProviderContainer c = ProviderContainer(overrides: <Override>[
        preferenciasProvider.overrideWithValue(prefs),
        guiaRepositoryProvider.overrideWithValue(repo),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
    });

    test('sin copia, usa la de por defecto con la convocatoria editada antes', () async {
      await prefs.setString(
        AppConstants.prefConvocatoriaEts,
        jsonEncode(ConvocatoriaEts.porDefecto().copyWith(costoPorExamen: 300).toJson()),
      );
      final GuiaTramite g = EtsProcesoLocalDataSource(prefs).leerGuia();
      expect(g.convocatoria.costoPorExamen, 300);
      expect(g.pasos, ChecklistOficialEts.pasos);
    });

    test('con internet descarga la guía publicada y la guarda', () async {
      final GuiaTramite publicada = GuiaTramite.porDefecto().copyWith(
        convocatoria: ConvocatoriaEts.porDefecto().copyWith(costoPorExamen: 275),
      );
      final ProviderContainer c = contenedor(_RepoFalso(publicada));

      expect(await c.read(guiaTramiteProvider.notifier).sincronizar(), isTrue);
      expect(c.read(convocatoriaEtsProvider).costoPorExamen, 275);
      expect(EtsProcesoLocalDataSource(prefs).leerGuia().convocatoria.costoPorExamen, 275);
    });

    test('sin internet se queda con la copia', () async {
      final ProviderContainer c =
          contenedor(_RepoFalso(const SinConexionFailure('Sin conexión')));
      final double antes = c.read(convocatoriaEtsProvider).costoPorExamen;

      expect(await c.read(guiaTramiteProvider.notifier).sincronizar(), isFalse);
      expect(c.read(convocatoriaEtsProvider).costoPorExamen, antes);
    });

    test('publicar actualiza la nube, la copia y la pantalla', () async {
      final _RepoFalso repo = _RepoFalso(null);
      final ProviderContainer c = contenedor(repo);
      await c.read(guiaTramiteProvider.notifier).actualizarConvocatoria(
            ConvocatoriaEts.porDefecto().copyWith(costoPorExamen: 199),
          );
      expect(repo.publicada!.convocatoria.costoPorExamen, 199);
      expect(c.read(convocatoriaEtsProvider).costoPorExamen, 199);
    });

    test('si publicar falla no cambia nada', () async {
      final ProviderContainer c =
          contenedor(_RepoFalso(const ServerFailure('No tienes permiso para esta acción')));
      final double antes = c.read(convocatoriaEtsProvider).costoPorExamen;
      await expectLater(
        c.read(guiaTramiteProvider.notifier).actualizarConvocatoria(
              ConvocatoriaEts.porDefecto().copyWith(costoPorExamen: 1),
            ),
        throwsA(isA<ServerFailure>()),
      );
      expect(c.read(convocatoriaEtsProvider).costoPorExamen, antes);
    });

    test('el checklist de documentos se guarda por cuenta', () async {
      final EtsProcesoLocalDataSource local = EtsProcesoLocalDataSource(prefs);
      await local.guardarChecklist(
        'ana',
        <String, bool>{'credencial': true},
        clave: AppConstants.prefChecklistDocumentos,
      );
      expect(local.leerChecklist('ana', clave: AppConstants.prefChecklistDocumentos),
          <String, bool>{'credencial': true});
      expect(local.leerChecklist('beto', clave: AppConstants.prefChecklistDocumentos),
          isEmpty);
      expect(local.leerChecklist('ana'), isEmpty, reason: 'no se mezcla con los pasos');
    });
  });
}

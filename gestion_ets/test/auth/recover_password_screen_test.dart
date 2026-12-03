import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/features/auth/domain/entities/usuario.dart';
import 'package:gestion_ets/features/auth/domain/repositories/auth_repository.dart';
import 'package:gestion_ets/features/auth/domain/usecases/recuperar_contrasena_usecase.dart';
import 'package:gestion_ets/features/auth/presentation/providers/auth_provider.dart';
import 'package:gestion_ets/features/auth/presentation/screens/recover_password_screen.dart';

class _SinSesion extends SesionAuth {
  @override
  Usuario? build() => null;
}

/// Solo implementa lo que usa la pantalla de recuperación.
class _RepoRecuperacion extends Fake implements AuthRepository {
  String? correoEnviado;
  bool sinInternet = false;

  @override
  Future<void> enviarCorreoRecuperacion(String correo) async {
    if (sinInternet) {
      throw const SinConexionFailure('Necesitas internet para recibir el correo.');
    }
    correoEnviado = correo;
  }

  @override
  Future<String> obtenerPreguntaSeguridad(String correo) async =>
      '¿Primera mascota?';
}

void main() {
  late _RepoRecuperacion repo;

  Future<void> abrir(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sesionAuthProvider.overrideWith(_SinSesion.new),
          recuperarContrasenaUseCaseProvider
              .overrideWithValue(RecuperarContrasenaUseCase(repo)),
        ],
        child: const MaterialApp(home: RecoverPasswordScreen()),
      ),
    );
    await tester.enterText(find.byType(TextFormField), 'ana@example.test');
  }

  setUp(() => repo = _RepoRecuperacion());

  testWidgets('con internet envía el enlace y muestra la confirmación',
      (WidgetTester tester) async {
    await abrir(tester);

    await tester.tap(find.text('Enviar enlace a mi correo'));
    await tester.pumpAndSettle();

    expect(repo.correoEnviado, 'ana@example.test');
    expect(find.textContaining('te enviamos un enlace'), findsOneWidget);
    expect(find.text('Volver a iniciar sesión'), findsOneWidget);
  });

  testWidgets('sin internet muestra el error y ofrece la pregunta de seguridad',
      (WidgetTester tester) async {
    repo.sinInternet = true;
    await abrir(tester);

    await tester.tap(find.text('Enviar enlace a mi correo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Necesitas internet'), findsOneWidget);

    await tester.tap(find.text('Sin internet: usar mi pregunta de seguridad'));
    await tester.pumpAndSettle();
    expect(find.text('¿Primera mascota?'), findsOneWidget);
    expect(find.textContaining('solo en este teléfono'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:strider/telas/tela_login.dart';

class AuthDeTeste extends Fake implements GoTrueClient {
  final tokens = <String>[];
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #signInWithOtp) return Future<void>.value();
    if (invocation.memberName == #verifyOTP) {
      tokens.add(invocation.namedArguments[#token] as String);
      return Future<AuthResponse>.error(
        const AuthException('Código de teste inválido.'),
      );
    }
    return super.noSuchMethod(invocation);
  }
}

class ClienteDeTeste extends Fake implements SupabaseClient {
  @override
  final AuthDeTeste auth = AuthDeTeste();
}

void main() {
  testWidgets(
    'login aceita seis dígitos completos e recusa cinco antes de enviar ao servidor',
    (tester) async {
      final cliente = ClienteDeTeste();
      await tester.pumpWidget(MaterialApp(home: TelaLogin(cliente: cliente)));
      await tester.enterText(find.byType(TextField), 'teste@example.com');
      await tester.tap(find.text('ENVIAR CÓDIGO POR E-MAIL'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).maxLength, 6);
      tester
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
          .removeCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '12345');
      await tester.tap(find.text('VALIDAR E ENTRAR NO APP'));
      await tester.pumpAndSettle();
      expect(cliente.auth.tokens, isEmpty);
      expect(
        find.text('O código precisa ter exatamente 6 dígitos.'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), '0a1234567');
      await tester.tap(find.text('VALIDAR E ENTRAR NO APP'));
      await tester.pumpAndSettle();
      expect(cliente.auth.tokens, ['012345']);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

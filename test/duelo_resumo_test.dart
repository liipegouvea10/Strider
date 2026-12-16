import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/telas/historico_duelos.dart';
import 'package:strider/ui/aviso_duelo.dart';
import 'package:strider/ui/cores_strider.dart';
import 'package:strider/ui/strider_ui.dart';
import 'feed_amigos_test.dart' show FakeFeed;

class ResumoFake extends FakeFeed {
  int paginas = 0;
  @override
  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    paginas++;
    if (params['p_before_id'] == null) {
      return {
        'items': [
          for (int i = 0; i < 50; i++)
            {
              'id': '$i',
              'ends_at': '2026-12-01',
              'status': 'finished',
              'winner_side': i.isEven ? 0 : 1,
              'profile_side': 1,
            },
        ],
      };
    }
    return {
      'items': [
        {
          'id': 'draw',
          'ends_at': '2026-11-01',
          'status': 'draw',
          'profile_side': 1,
        },
      ],
    };
  }
}

void main() {
  test('duel totals load all pages and use runner perspective', () async {
    final service = ResumoFake();
    expect(await totaisHistoricoDuelos(service, 'person'), (25, 25, 1));
    expect(service.paginas, 2);
  });
  testWidgets('quota error is red with green PRO action', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: const Scaffold(
          body: AvisoDuelo(
            'Você atingiu o limite de duelos simultâneos do seu plano.',
          ),
        ),
      ),
    );
    final button = t.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Conhecer planos PRO'),
    );
    expect(button.style!.backgroundColor!.resolve({}), verdeStrider);
    final message = t.widget<Text>(
      find.text('Você atingiu o limite de duelos simultâneos do seu plano.'),
    );
    expect(message.style!.color, const Color(0xFFFF7373));
  });
}

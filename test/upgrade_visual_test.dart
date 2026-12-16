import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:strider/servico_social.dart';
import 'package:strider/convites_strider.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/telas/tela_boas_vindas.dart';
import 'package:strider/telas/tela_splash.dart';
import 'package:strider/telas/telas_social.dart';

void main() {
  testWidgets('Arena oferece quatro períodos sem seletores de apostas', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: const TelaCriarDuelo(clans: []),
      ),
    );
    expect(find.text('Diário'), findsOneWidget);
    expect(find.text('Fim de semana'), findsOneWidget);
    expect(find.text('Semanal'), findsOneWidget);
    await tester.ensureVisible(find.text('Fim de semana'));
    await tester.tap(find.text('Fim de semana'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Fim de semana'))
          .selected,
      isTrue,
    );
    expect(find.text('MOEDAS VIRTUAIS EM JOGO'), findsNothing);
    expect(find.byType(ChoiceChip), findsNWidgets(4));
    final publicar = find.widgetWithText(FilledButton, 'PUBLICAR NA ARENA');
    final convidar = find.widgetWithText(OutlinedButton, 'CONVIDAR SEGUIDOR');
    await tester.ensureVisible(convidar);
    expect(
      tester.getTopLeft(convidar).dy - tester.getBottomLeft(publicar).dy,
      closeTo(12, 0.01),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'visualizador fecha um story expirado sem continuar exibindo a mídia',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TelaStory(
                      stories: [
                        {
                          'name': 'Teste',
                          'path': 'expirado',
                          'expires_at': DateTime.now()
                              .subtract(const Duration(seconds: 1))
                              .toIso8601String(),
                        },
                      ],
                    ),
                  ),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Abrir'), findsOneWidget);
      expect(find.text('Este story expirou.'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  test('foto de perfil vira PNG circular de 512 px sem perder o centro', () {
    final source = img.Image(width: 80, height: 40, numChannels: 4);
    img.fill(source, color: img.ColorRgba8(20, 120, 80, 255));
    final result = img.decodePng(
      prepararFoto({
        'bytes': Uint8List.fromList(img.encodePng(source)),
        'circle': true,
      }),
    )!;
    expect(result.width, 512);
    expect(result.height, 512);
    expect(result.getPixel(0, 0).a, 0);
    expect(result.getPixel(256, 256).a, 255);
    expect(result.getPixel(256, 256).g, 120);
  });
  test('story preserva proporção e não recebe máscara circular', () {
    final source = img.Image(width: 80, height: 40);
    img.fill(source, color: img.ColorRgb8(20, 120, 80));
    final result = img.decodePng(
      prepararFoto({
        'bytes': Uint8List.fromList(img.encodePng(source)),
        'circle': false,
      }),
    )!;
    expect(result.width, 1024);
    expect(result.height, 512);
    expect(result.getPixel(0, 0).a, 255);
  });
  test(
    'convites aceitam apenas identificadores válidos e domínio do projeto',
    () {
      const id = '11111111-1111-4111-8111-111111111111';
      expect(ConvitesStrider.interpretar('strider://duel/$id')?.host, 'duel');
      expect(
        ConvitesStrider.interpretar(
          'https://kmocmybjhlcqxwujfbsq.supabase.co/functions/v1/strider-public/invite?clan=$id',
        )?.host,
        'clan',
      );
      expect(
        ConvitesStrider.interpretar('https://outro.site/?duel=$id'),
        isNull,
      );
      expect(
        ConvitesStrider.interpretar('strider://duel/../../qualquer'),
        isNull,
      );
    },
  );
  testWidgets('boas-vindas cabe em tela pequena com texto ampliado', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: TelaBoasVindas(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('COMEÇAR AGORA  →'));
    expect(find.text('COMEÇAR AGORA  →'), findsOneWidget);
    final pulse = find.byKey(const ValueKey('pulso-comecar'));
    final initial = tester.widget<ScaleTransition>(pulse).scale.value;
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.widget<ScaleTransition>(pulse).scale.value, isNot(initial));
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
  testWidgets('boas-vindas respeita a preferência de reduzir animações', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: TelaBoasVindas(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ScaleTransition>(find.byKey(const ValueKey('pulso-comecar')))
          .scale
          .value,
      1,
    );
    expect(find.text('STRIDER'), findsOneWidget);
    expect(find.text('Explorar como visitante'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('splash mostra S e segue para o destino após a entrada', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: const TelaSplash(destino: Scaffold(body: Text('Destino'))),
      ),
    );
    expect(find.bySemanticsLabel('Logotipo Strider'), findsOneWidget);
    expect(find.text('Destino'), findsNothing);
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();
    expect(find.text('Destino'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

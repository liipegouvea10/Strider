import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/servico_assinatura.dart';
import 'package:strider/servico_competicao.dart';
import 'package:strider/telas/tela_planos.dart';
import 'package:strider/telas/tela_store.dart';
import 'package:strider/ui/strider_ui.dart';

class _PlanService extends ServicoCompeticao {
  @override
  Future<PlanoStrider> plano() async => const PlanoStrider();
}

class _StoreFixture implements GatewayAssinatura {
  @override
  Future<List<ProdutoAssinatura>> produtos() async => const [
    ProdutoAssinatura(plano: 'pro1', preco: 'R\$ 39,90', id: 'fixture.pro'),
    ProdutoAssinatura(plano: 'pro2', preco: 'R\$ 79,90', id: 'fixture.elite'),
    ProdutoAssinatura(plano: 'pro3', preco: 'R\$ 149,90', id: 'fixture.legend'),
  ];
  @override
  Future<SituacaoAssinatura?> situacao(String plano) async => null;

  @override
  Future<ResultadoCompra> comprar(String plano, {bool upgrade = false}) async =>
      ResultadoCompra.cancelada;
  @override
  Future<void> atualizar() async {}
  @override
  Future<void> gerenciar() async {}
  @override
  Future<void> restaurar() async {}
}

void main() {
  testWidgets(
    'dois planos e loja cabem em telas estreitas sem cobrança ativa',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fonts = FontLoader(StriderUI.font);
      for (final weight in [
        'Regular',
        'Medium',
        'SemiBold',
        'Bold',
        'ExtraBold',
      ]) {
        fonts.addFont(
          rootBundle.load('assets/fonts/sport/PlusJakartaSans-$weight.ttf'),
        );
      }
      await fonts.load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      const output = String.fromEnvironment('STRIDER_VISUAL_OUTPUT');
      for (final entry in <String, Widget>{
        'planos': TelaPlanos(gateway: _StoreFixture(), service: _PlanService()),
        'loja': const TelaStore(),
      }.entries) {
        final boundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: StriderUI.theme,
              home: entry.value,
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (entry.key == 'planos') {
          expect(find.text('Pro 1'), findsOneWidget);
          expect(find.text('Pro 2'), findsOneWidget);
          expect(find.text('Pro 3'), findsNothing);
        } else {
          expect(find.text('Planos'), findsOneWidget);
          expect(find.text('Molduras de Conquista'), findsNothing);
          expect(find.text('Pacote de Molduras'), findsOneWidget);
          expect(find.text('EM BREVE'), findsNothing);
        }
        expect(tester.takeException(), isNull);
        if (output.isNotEmpty) {
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await render.toImage(pixelRatio: 1.5);
            final bytes = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            await File(
              '$output/strider-economia-${entry.key}.png',
            ).writeAsBytes(bytes.buffer.asUint8List());
            image.dispose();
          });
        }
      }
    },
  );
}

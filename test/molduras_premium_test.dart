import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strider/servico_armazenamento.dart';
import 'package:strider/telas/tela_molduras.dart';
import 'package:strider/ui/moldura_premium.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('restrições de listas mantêm retrato e moldura circulares', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 70,
              height: 48,
              child: StriderAvatar(avatar: '🏃', frameId: 'Ouro', radius: 25),
            ),
          ),
        ),
      ),
    );
    final painter = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.foregroundPainter is PintorMolduraPremium,
    );
    final size = tester.getSize(painter);
    expect(size.width, size.height);
    expect(tester.takeException(), isNull);
  });

  testWidgets('todos os temas deixam intacta a área circular do rosto', (
    tester,
  ) async {
    final signatures = <int>{};
    await tester.runAsync(() async {
      for (final style in EstiloMoldura.catalogo) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawCircle(
          const Offset(100, 100),
          80,
          Paint()..color = const Color(0xFFFF0000),
        );
        PintorMolduraPremium(
          id: style.id,
          margem: 20,
          story: true,
          corPadrao: Colors.green,
        ).paint(canvas, const Size(200, 200));
        final picture = recorder.endRecording();
        final image = await picture.toImage(200, 200);
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        var signature = 0;
        for (var y = 0; y < 200; y++) {
          for (var x = 0; x < 200; x++) {
            final offset = (y * 200 + x) * 4;
            if ((x - 100) * (x - 100) + (y - 100) * (y - 100) < 78 * 78) {
              expect(
                bytes.getUint32(offset),
                0xff0000ff,
                reason: 'Rosto coberto em ${style.id}',
              );
            } else {
              signature =
                  (signature + bytes.getUint32(offset) * (x + y + 1)) &
                  0x7fffffff;
            }
          }
        }
        signatures.add(signature);
        image.dispose();
        picture.dispose();
      }
    });
    expect(signatures.length, EstiloMoldura.catalogo.length);
  });

  group('vitrine e inventário', () {
    late Directory folder;
    setUp(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      folder = await Directory.systemTemp.createTemp('strider_frames_');
      await databaseFactory.setDatabasesPath(folder.path);
      SharedPreferences.setMockInitialValues({
        'moedas': 3500,
        'crystals': 3500,
        'moldurasCompradas': ['Padrao', 'Ouro'],
        'molduraEquipada': 'Ouro',
      });
      ServicoArmazenamento.identificarUsuario = () => null;
      ServicoArmazenamento.remoto = null;
      await ServicoArmazenamento.carregarDados();
    });
    tearDown(() async {
      await ServicoArmazenamento.fechar();
      await folder.delete(recursive: true);
    });

    Future<void> settle(WidgetTester tester) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'Imortal permite prévia mas não compra nem equipa antes do prestígio 5',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(theme: StriderUI.theme, home: const TelaMolduras()),
        );
        await settle(tester);
        await tester.scrollUntilVisible(find.text('Moldura Imortal'), 300);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Moldura Imortal'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Moldura Imortal'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('PRÉVIA NO SEU PERFIL'),
          -300,
        );
        await tester.pumpAndSettle();
        final button = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'EXIGE PRESTÍGIO 5'),
        );
        expect(button.onPressed, isNull);
        final dados = await tester.runAsync(ServicoArmazenamento.carregarDados);
        expect(dados!['moedas'], 3500);
        expect(
          (dados['moldurasCompradas'] as List).contains('Imortal'),
          isFalse,
        );
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'experimentar não compra; adquirir debita uma vez e equipar não debita',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(theme: StriderUI.theme, home: const TelaMolduras()),
        );
        await settle(tester);
        await tester.scrollUntilVisible(find.text('Velocidade Neon'), 250);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Velocidade Neon'));
        await tester.pumpAndSettle();
        expect(
          (await tester.runAsync(
            ServicoArmazenamento.carregarDados,
          ))!['moedas'],
          3500,
        );
        await tester.scrollUntilVisible(
          find.text('PRÉVIA NO SEU PERFIL'),
          -250,
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widgetList<StriderAvatar>(find.byType(StriderAvatar))
              .first
              .frameId,
          'Neon',
        );
        await tester.scrollUntilVisible(
          find.text('PRÉVIA NO SEU PERFIL'),
          -250,
        );
        await tester.pumpAndSettle();
        final buy = find.text('ADQUIRIR E EQUIPAR · 3000 🪙');
        await tester.ensureVisible(buy);
        await tester.pumpAndSettle();
        await tester.tap(buy);
        await settle(tester);
        var data = (await tester.runAsync(ServicoArmazenamento.carregarDados))!;
        expect(data['crystals'], 500);
        expect(data['moedas'], 3500);
        expect(data['molduraEquipada'], 'Neon');
        await tester.scrollUntilVisible(find.text('Maratonista Ouro'), 250);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Maratonista Ouro'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('EQUIPAR MOLDURA'), -250);
        await tester.pumpAndSettle();
        await tester.tap(find.text('EQUIPAR MOLDURA'));
        await settle(tester);
        data = (await tester.runAsync(ServicoArmazenamento.carregarDados))!;
        expect(data['crystals'], 500);
        expect(data['moedas'], 3500);
        expect(data['molduraEquipada'], 'Ouro');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'vitrine cabe em 320px com texto ampliado e bloqueia saldo insuficiente',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        await tester.runAsync(() async {
          final dados = await ServicoArmazenamento.carregarDados();
          dados['crystals'] = 0;
          final db = await databaseFactory.openDatabase(
            '${folder.path}/strider.db',
          );
          await db.update(
            'estados',
            {'dados': jsonEncode(dados)},
            where: 'conta = ?',
            whereArgs: ['visitante'],
          );
        });
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            theme: StriderUI.theme,
            home: const MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
              child: TelaMolduras(),
            ),
          ),
        );
        await settle(tester);
        for (final frame in ['Cyberpunk Sprint', 'Chama do Asfalto']) {
          await tester.scrollUntilVisible(find.text(frame), 250);
          await tester.pumpAndSettle();
          await tester.tap(find.text(frame));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        // A prévia também respeita a ampliação, sem cortar texto ou botões.
        await tester.scrollUntilVisible(
          find.text('PRÉVIA NO SEU PERFIL'),
          -250,
        );
        await tester.pumpAndSettle();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.text('Faltam 12000 cristais. Obtenha cristais na loja.'),
          findsOneWidget,
        );
      },
    );
  });
}

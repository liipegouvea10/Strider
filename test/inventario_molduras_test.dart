import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:strider/servico_armazenamento.dart';
import 'package:strider/telas/tela_planos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strider/telas/tela_molduras.dart';
import 'package:strider/ui/moldura_premium.dart';

void main() {
  testWidgets(
    'inventário separa o progresso e atualiza o acesso ao voltar da loja',
    (t) async {
      var temPacote = false;
      var consultas = 0;
      SharedPreferences.setMockInitialValues({});
      final pasta = await t.runAsync(() async {
        sqfliteFfiInit();
        databaseFactory = databaseFactoryFfiNoIsolate;
        final pasta = await Directory.systemTemp.createTemp(
          'strider_molduras_',
        );
        await databaseFactory.setDatabasesPath(pasta.path);
        await Supabase.initialize(
          url: 'https://strider-test.invalid',
          publishableKey: 'test-key',
          httpClient: MockClient((request) async {
            final pacote = request.url.path.endsWith('strider_my_frame_pack');
            if (pacote) consultas++;
            return http.Response(
              pacote ? temPacote.toString() : 'null',
              200,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }),
          authOptions: const FlutterAuthClientOptions(
            localStorage: EmptyLocalStorage(),
            autoRefreshToken: false,
            detectSessionInUri: false,
          ),
        );
        ServicoArmazenamento.identificarUsuario = () => 'corredor-teste';
        await ServicoArmazenamento.salvarCorrida(
          id: 'treino-32',
          distanciaKm: 32,
          segundosTotais: 11520,
          paceMedio: '6:00',
          rota: [],
        );
        return pasta;
      });
      addTearDown(() async {
        await Supabase.instance.dispose();
        await ServicoArmazenamento.fechar();
        ServicoArmazenamento.identificarUsuario = () => null;
        await pasta!.delete(recursive: true);
      });

      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);

      await t.runAsync(() async {
        await t.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery.withClampedTextScaling(
              minScaleFactor: 1.5,
              maxScaleFactor: 1.5,
              child: child!,
            ),
            home: const TelaMolduras(
              somenteInventario: true,
              avatarPreview: '🚀',
            ),
          ),
        );
        await ServicoArmazenamento.carregarDados();
      });
      await t.pumpAndSettle();
      await t.runAsync(
        () => t
            .widget<RefreshIndicator>(find.byType(RefreshIndicator))
            .onRefresh(),
      );
      await t.pumpAndSettle();

      expect(find.text('32 de 50 km'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Equipada'), 140);
      expect(find.text('Equipada'), findsOneWidget);
      t.state<ScrollableState>(find.byType(Scrollable)).position.jumpTo(0);
      await t.pumpAndSettle();
      expect(find.text('Aura neon'), findsNothing);
      await t.tap(find.text('Exclusivas'));
      await t.pumpAndSettle();
      expect(find.text('32 de 50 km'), findsNothing);
      expect(find.text('Sem moldura'), findsNothing);
      expect(find.text('Ver planos PRO'), findsOneWidget);
      expect(find.text('Ver molduras'), findsOneWidget);

      await t.scrollUntilVisible(
        find.text('Ver planos PRO').hitTestable(),
        120,
      );
      await t.pumpAndSettle();
      await t.runAsync(() => t.tap(find.text('Ver planos PRO')));
      await t.pumpAndSettle();
      expect(find.byType(TelaPlanos), findsOneWidget);
      Navigator.of(t.element(find.byType(TelaPlanos))).pop();
      await t.pumpAndSettle();

      await t.scrollUntilVisible(find.text('Aura neon').hitTestable(), 120);
      await t.pumpAndSettle();
      await t.runAsync(() => t.tap(find.text('Aura neon')));
      await t.pumpAndSettle();
      final previa = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(MolduraPremium),
      );
      expect(t.widget<MolduraPremium>(previa).id, 'paid_neon_cyber');
      await t.runAsync(
        () => t.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Ver molduras'),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Pacote de Molduras'), findsOneWidget);

      temPacote = true;
      final consultasAntes = consultas;
      Navigator.of(t.element(find.byType(TelaMolduras).first)).pop();
      await t.pumpAndSettle();
      t.state<ScrollableState>(find.byType(Scrollable)).position.jumpTo(0);
      await t.pumpAndSettle();
      for (
        var i = 0;
        i < 20 && find.text('Ver molduras').evaluate().isNotEmpty;
        i++
      ) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await t.pump();
      }
      expect(consultas, greaterThan(consultasAntes));
      expect(find.text('Ver molduras'), findsNothing);
      expect(find.text('Ver planos PRO'), findsNothing);
      await t.scrollUntilVisible(find.text('Aurora'), 120);
      expect(find.text('Desbloqueada'), findsNWidgets(6));
      expect(t.takeException(), isNull);
    },
  );
}

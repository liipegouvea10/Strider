import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:strider/servico_permissoes_corrida.dart';
import 'package:strider/servico_competicao.dart';
import 'package:strider/telas/tela_aquecimento_permissoes.dart';
import 'package:strider/ui/prateleira_trofeus.dart';
import 'package:strider/ui/strider_ui.dart';

class _Permissions extends PermissoesCorrida {
  bool isAndroid = true;
  bool notifications = false;
  int battery = 0, settings = 0;
  @override
  bool get android => isAndroid;
  @override
  bool get ios => !isAndroid;
  @override
  Future<bool> gpsAtivo() async => true;
  @override
  Future<bool?> bateriaSemOtimizacao() async => false;
  @override
  Future<String> abrirBateria() async {
    battery++;
    return 'app';
  }

  @override
  Future<void> abrirConfiguracoes() async {
    settings++;
  }

  @override
  Future<bool?> notificacoesAtivas() async => notifications;
  LocationPermission value = LocationPermission.denied;
  int foreground = 0, background = 0;
  @override
  Future<LocationPermission> estado() async => value;
  @override
  Future<LocationPermission> solicitarDuranteUso() async {
    foreground++;
    return value = LocationPermission.whileInUse;
  }

  @override
  Future<void> solicitarNotificacoes() async {
    background++;
    notifications = true;
  }
}

class _Trophies extends ServicoCompeticao {
  @override
  Future<Map<String, dynamic>> ler(
    String rpc, [
    Map<String, dynamic> params = const {},
  ]) async => {
    'items': [
      {'id': 'rpg_storm', 'unlocked': true},
    ],
  };
}

void main() {
  testWidgets(
    'divulgação vem antes de qualquer diálogo; localização é incremental',
    (tester) async {
      final service = _Permissions();
      tester.view.physicalSize = const Size(430, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaAquecimentoPermissoes(service: service),
        ),
      );
      await tester.pumpAndSettle();
      expect(service.foreground, 0);
      expect(service.background, 0);
      await tester.scrollUntilVisible(find.text('Entendi e Permitir'), 300);
      await tester.tap(find.text('Entendi e Permitir'));
      await tester.pumpAndSettle();
      expect(service.foreground, 1);
      expect(service.background, 0);
      expect(find.text('COMEÇAR MEU TREINO'), findsOneWidget);
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'PERMITIR NOTIFICAÇÕES'),
      );
      await tester.tap(find.text('PERMITIR NOTIFICAÇÕES'));
      await tester.pumpAndSettle();
      expect(service.background, 1);
      expect(service.value, LocationPermission.whileInUse);
      expect(find.text('COMEÇAR MEU TREINO'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('recusa não solicita GPS e a divulgação cabe em tela pequena', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _Permissions();
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
          child: TelaAquecimentoPermissoes(service: service),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('AGORA NÃO'), 400);
    expect(service.foreground, 0);
    expect(service.background, 0);
    expect(tester.takeException(), isNull);
  });
  testWidgets('bateria exige explicação e abrir ajustes não concede isenção', (
    tester,
  ) async {
    final service = _Permissions()..value = LocationPermission.whileInUse;
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaAquecimentoPermissoes(service: service),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('REVISAR BATERIA'), 300);
    await tester.ensureVisible(find.text('REVISAR BATERIA'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('REVISAR BATERIA'));
    await tester.pumpAndSettle();
    expect(service.battery, 0);
    expect(find.text('Antes de abrir os ajustes'), findsOneWidget);
    await tester.tap(find.text('CANCELAR'));
    await tester.pumpAndSettle();
    expect(service.battery, 0);
    await tester.ensureVisible(find.text('REVISAR BATERIA'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('REVISAR BATERIA'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ABRIR AJUSTES'));
    await tester.pumpAndSettle();
    expect(service.battery, 1);
    expect(find.textContaining('Otimização padrão ativa'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('O atalho de bateria não está disponível.'),
      200,
    );
    expect(
      find.textContaining('O atalho de bateria não está disponível.'),
      findsOneWidget,
    );
  });
  testWidgets('iOS aceita Durante o Uso sem pedir Always nem notificações', (
    tester,
  ) async {
    final service = _Permissions()..isAndroid = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaAquecimentoPermissoes(service: service),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Entendi e Permitir'), 200);
    await tester.tap(find.text('Entendi e Permitir'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('COMEÇAR MEU TREINO'), 300);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'COMEÇAR MEU TREINO'),
          )
          .onPressed,
      isNotNull,
    );
    expect(service.value, LocationPermission.whileInUse);
    expect(service.background, 0);
    expect(find.text('PERMITIR NOTIFICAÇÕES'), findsNothing);
    expect(find.text('REVISAR BATERIA'), findsNothing);
  });
  testWidgets(
    'permissão negada permanentemente abre ajustes sem nova solicitação',
    (tester) async {
      final service = _Permissions()..value = LocationPermission.deniedForever;
      await tester.pumpWidget(
        MaterialApp(home: TelaAquecimentoPermissoes(service: service)),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('ABRIR CONFIGURAÇÕES'), 200);
      await tester.tap(find.text('ABRIR CONFIGURAÇÕES'));
      await tester.pumpAndSettle();
      expect(service.settings, 1);
      expect(service.foreground, 0);
      await tester.scrollUntilVisible(find.text('COMEÇAR MEU TREINO'), 300);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'COMEÇAR MEU TREINO'),
            )
            .onPressed,
        isNull,
      );
    },
  );
  testWidgets(
    'prateleira usa somente desbloqueios confirmados e mostra seis medalhas',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: PrateleiraTrofeus(service: _Trophies()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 de 6 medalhas conquistadas'), findsOneWidget);
      for (final item in trofeusCorrida) {
        expect(find.text(item['title']!), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );
}

import 'package:flutter_activity_recognition/flutter_activity_recognition.dart'
    as motion;
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:strider/servico_permissoes_corrida.dart';
import 'package:strider/ui/avisos_corrida.dart';

class Fake extends PermissoesCorrida {
  final statusGps = StreamController<ServiceStatus>.broadcast();
  bool isAndroid = true, notificacoes = true, gps = true;
  LocationPermission permission = LocationPermission.whileInUse;
  int requests = 0, settings = 0, locationSettings = 0;
  LocationPermission resposta = LocationPermission.whileInUse;
  @override
  bool get android => isAndroid;
  @override
  bool get ios => !isAndroid;
  @override
  Future<motion.ActivityPermission> estadoMovimento() async =>
      motion.ActivityPermission.DENIED;
  @override
  Future<LocationPermission> estado() async => permission;
  @override
  Future<bool> gpsAtivo() async => gps;
  @override
  Stream<ServiceStatus> get alteracoesGps => statusGps.stream;
  @override
  Future<void> abrirLocalizacao() async {
    locationSettings++;
  }

  @override
  Future<bool?> notificacoesAtivas() async => notificacoes;
  @override
  Future<LocationPermission> solicitarDuranteUso() async {
    requests++;
    return permission = resposta;
  }

  @override
  Future<void> solicitarNotificacoes() async {
    notificacoes = true;
  }

  @override
  Future<void> abrirConfiguracoes() async {
    settings++;
  }
}

Widget app(
  Fake f, {
  ThemeMode mode = ThemeMode.light,
  GlobalKey<AvisosCorridaState>? key,
  double textScale = 1,
}) => MaterialApp(
  theme: ThemeData.light(),
  darkTheme: ThemeData.dark(),
  themeMode: mode,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: Scaffold(
    body: Column(
      children: [
        AvisosCorrida(key: key, service: f, onLocalizacao: (_) {}),
        const Expanded(child: Center(child: Text('MAPA'))),
      ],
    ),
  ),
);
void main() {
  testWidgets(
    'painel libera continuar apenas após localizar e mantém alertas opcionais',
    (t) async {
      final f = Fake()
        ..permission = LocationPermission.denied
        ..notificacoes = false;
      addTearDown(f.statusGps.close);
      final key = GlobalKey<AvisosCorridaState>();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AvisosCorrida(
              key: key,
              service: f,
              usarPainel: true,
              onLocalizacao: (_) {},
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Preparar a corrida'));
      await t.pumpAndSettle();
      final continuar = find.byType(FilledButton);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(t.widget<FilledButton>(continuar).onPressed, isNull);
      await t.tap(find.text('Permitir localização'));
      await t.pumpAndSettle();
      expect(find.text('✓ Permitido'), findsOneWidget);
      expect(t.widget<FilledButton>(continuar).onPressed, isNotNull);
      await t.tap(continuar);
      await t.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(f.notificacoes, isFalse);
    },
  );

  testWidgets('autorizado abre direto no mapa, sem aviso nem solicitação', (
    t,
  ) async {
    final f = Fake();
    await t.pumpWidget(app(f));
    await t.pumpAndSettle();
    expect(find.text('Permitir localização'), findsNothing);
    expect(find.text('Configurar'), findsNothing);
    expect(f.requests, 0);
    expect(find.text('MAPA'), findsOneWidget);
  });
  testWidgets('aviso GPS discreto some após autorização nativa no iOS', (
    t,
  ) async {
    final f = Fake()
      ..isAndroid = false
      ..permission = LocationPermission.denied;
    await t.pumpWidget(app(f));
    await t.pumpAndSettle();
    expect(
      find.text(
        'Permita a localização para registrar sua corrida com precisão.',
      ),
      findsOneWidget,
    );
    expect(f.requests, 0);
    await t.tap(find.text('Permitir localização'));
    await t.pumpAndSettle();
    expect(f.requests, 1);
    expect(f.permission, LocationPermission.whileInUse);
    expect(find.text('Permitir localização'), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
  });
  testWidgets('aviso de acompanhamento some após configurar notificações', (
    t,
  ) async {
    final f = Fake()..notificacoes = false;
    await t.pumpWidget(app(f));
    await t.pumpAndSettle();
    expect(
      find.text(
        'Ative o segundo plano para continuar registrando sua corrida com a tela bloqueada.',
      ),
      findsOneWidget,
    );
    await t.tap(find.text('Configurar'));
    await t.pumpAndSettle();
    expect(find.text('Configurar'), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
  });
  testWidgets('negativa permanente só abre ajustes e não finge autorização', (
    t,
  ) async {
    final f = Fake()..permission = LocationPermission.deniedForever;
    await t.pumpWidget(app(f));
    await t.pumpAndSettle();
    await t.tap(find.text('Abrir configurações'));
    await t.pumpAndSettle();
    expect(f.settings, 1);
    expect(f.requests, 0);
    expect(find.text('Abrir configurações'), findsOneWidget);
  });
  testWidgets('ação de iniciar pede novamente após uma recusa', (t) async {
    final f = Fake()
      ..permission = LocationPermission.denied
      ..resposta = LocationPermission.denied;
    final key = GlobalKey<AvisosCorridaState>();
    await t.pumpWidget(app(f, key: key));
    await t.pumpAndSettle();
    expect(await key.currentState!.recuperarParaIniciar(), isFalse);
    f.resposta = LocationPermission.whileInUse;
    expect(await key.currentState!.recuperarParaIniciar(), isTrue);
    await t.pumpAndSettle();
    expect(f.requests, 2);
  });

  testWidgets('aviso cabe com texto ampliado em tema claro e escuro', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    for (final mode in ThemeMode.values) {
      final f = Fake()..permission = LocationPermission.denied;
      await t.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
          child: app(f, mode: mode, textScale: 1.6),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
  });
  testWidgets('verificação ao retornar remove aviso sem novo pedido', (
    t,
  ) async {
    final f = Fake()..permission = LocationPermission.denied;
    final key = GlobalKey<AvisosCorridaState>();
    await t.pumpWidget(app(f, key: key));
    await t.pumpAndSettle();
    f.permission = LocationPermission.whileInUse;
    await key.currentState!.verificar();
    await t.pumpAndSettle();
    expect(find.text('Permitir localização'), findsNothing);
    expect(f.requests, 0);
  });
  testWidgets('GPS desligado abre ajustes e volta sem pedir nova permissão', (
    t,
  ) async {
    final f = Fake();
    addTearDown(f.statusGps.close);
    final key = GlobalKey<AvisosCorridaState>();
    await t.pumpWidget(app(f, key: key));
    await t.pumpAndSettle();

    f.gps = false;
    f.statusGps.add(ServiceStatus.disabled);
    await t.pumpAndSettle();
    expect(find.text('Ativar localização'), findsOneWidget);
    expect(await key.currentState!.recuperarParaIniciar(), isFalse);
    expect(f.locationSettings, 1);

    f.gps = true;
    f.statusGps.add(ServiceStatus.enabled);
    await t.pumpAndSettle();
    expect(find.text('Ativar localização'), findsNothing);
    expect(await key.currentState!.recuperarParaIniciar(), isTrue);
    expect(f.requests, 0);
  });
}

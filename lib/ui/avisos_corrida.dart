import 'package:strider/l10n/texto_strider.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../servico_permissoes_corrida.dart';

/// Small contextual notices; recording and distance calculations stay in TelaGps.
class AvisosCorrida extends StatefulWidget {
  const AvisosCorrida({super.key, required this.onLocalizacao, this.service});
  final ValueChanged<bool> onLocalizacao;
  final PermissoesCorrida? service;
  @override
  State<AvisosCorrida> createState() => AvisosCorridaState();
}

class AvisosCorridaState extends State<AvisosCorrida>
    with WidgetsBindingObserver {
  late final service = widget.service ?? PermissoesCorrida();
  LocationPermission? permission;
  bool? gps, notifications;
  bool busy = false;
  int revision = 0;
  bool? lastAvailable;
  StreamSubscription<ServiceStatus>? _alteracoesGps;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _alteracoesGps = service.alteracoesGps.listen(
      (_) => verificar(),
      onError: (Object error) {
        // A verificação ao retornar ao app continua disponível.
        debugPrint('Strider: monitoramento do GPS indisponível.');
      },
    );
    verificar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_alteracoesGps?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) verificar();
  }

  Future<void> verificar() async {
    final rev = ++revision;
    try {
      final p = await service.estado();
      final g = await service.gpsAtivo();
      if (!mounted || rev != revision) return;
      final available =
          [
            LocationPermission.whileInUse,
            LocationPermission.always,
          ].contains(p) &&
          g;
      setState(() {
        permission = p;
        gps = g;
      });
      if (lastAvailable != available) {
        lastAvailable = available;
        widget.onLocalizacao(available);
      }
      if (service.android) {
        final n = await service.notificacoesAtivas();
        if (mounted && rev == revision && n != notifications) {
          setState(() => notifications = n);
        }
      }
    } catch (_) {
      if (mounted && rev == revision) {
        mensagem('Não foi possível verificar o GPS. Tente novamente.');
      }
    }
  }

  void mensagem(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> executar(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
      await verificar();
    } catch (_) {
      mensagem(
        'Não foi possível abrir os ajustes. Confira as permissões do Strider no aparelho.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> recuperarParaIniciar() async {
    if (busy) return false;
    await verificar();
    if (!mounted || busy || permission == null) return false;
    if (lastAvailable != true) {
      if (gps == true && permission == LocationPermission.denied) {
        mensagem('Permita a localização para registrar sua corrida.');
      }
      await permitir();
    }
    return mounted && lastAvailable == true;
  }

  Future<void> permitir() => executar(() async {
    if (gps == false) {
      if (service.ios) {
        mensagem(
          'Abra Ajustes → Privacidade e Segurança → Serviços de Localização.',
        );
      } else {
        mensagem('Ative Localização nos ajustes do aparelho.');
        await service.abrirLocalizacao();
      }
    } else if (permission == LocationPermission.deniedForever) {
      mensagem(
        service.ios
            ? 'Ajustes do Strider → Localização → Durante o Uso do App.'
            : 'Permissões → Localização → Permitir durante o uso.',
      );
      await service.abrirConfiguracoes();
    } else {
      final novaPermissao = await service.solicitarDuranteUso();
      if (novaPermissao == LocationPermission.deniedForever) {
        mensagem('Libere a localização nos ajustes do Strider.');
      }
    }
  });
  Future<void> configurar() async {
    if (service.android && notifications == false) {
      await executar(service.solicitarNotificacoes);
      if (!mounted || notifications == true) return;
    }
    final diagnostic = service.android
        ? await service.diagnosticoAndroid()
        : null;
    final manufacturer =
        (diagnostic ?? const <String, dynamic>{})['manufacturer']
            ?.toString()
            .toLowerCase() ??
        '';
    final passos = manufacturer.contains('samsung')
        ? 'Strider → Bateria → Sem restrições. Confira também apps em suspensão; os nomes variam por versão.'
        : ['xiaomi', 'redmi', 'poco'].any(manufacturer.contains)
        ? 'Procure Economia de bateria → Sem restrições. Se houver, confira Inicialização automática. Os nomes variam por versão.'
        : manufacturer.contains('motorola') || manufacturer.contains('google')
        ? 'Apps → Strider → Uso da bateria. Procure Permitir uso em segundo plano; os nomes variam por versão.'
        : 'Procure Strider → Não otimizar ou Sem restrições. Os nomes variam por fabricante.';
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextoStrider(
                'Acompanhamento da corrida',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              if (service.android) ...[
                if (notifications != true)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const TextoStrider('Notificações'),
                    subtitle: const TextoStrider(
                      'Ative as notificações do Strider e o canal de corrida.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.pop(ctx);
                      executar(service.abrirNotificacoes);
                    },
                  ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const TextoStrider('Bateria · opcional'),
                  subtitle: Text('Se o treino for interrompido: $passos'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(ctx);
                    executar(() async {
                      final result = await service.abrirBateria();
                      if (result != 'battery') {
                        mensagem(
                          'Configurações → Apps → Strider → Bateria. Procure Sem restrições; os nomes podem variar.',
                        );
                      }
                    });
                  },
                ),
              ] else
                const TextoStrider(
                  'Inicie o treino com o app aberto. A localização continua com a tela bloqueada, respeitando o iOS. Não é necessário autorizar “Sempre”. Encerrar o app à força pode interromper o treino.',
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget aviso(String text, String action, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(text, style: Theme.of(context).textTheme.bodySmall),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: TextButton(
                onPressed: busy ? null : onTap,
                child: Text(action, textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (permission == null) return const SizedBox.shrink();
    if (gps == false) {
      return aviso(
        'Ative a localização do aparelho para registrar sua corrida.',
        service.ios ? 'Como ativar' : 'Ativar localização',
        permitir,
      );
    }
    if (![
      LocationPermission.whileInUse,
      LocationPermission.always,
    ].contains(permission)) {
      return aviso(
        'Permita a localização para registrar sua corrida com precisão.',
        permission == LocationPermission.deniedForever
            ? 'Abrir configurações'
            : 'Permitir localização',
        permitir,
      );
    }
    if (service.android && notifications == false) {
      return aviso(
        'Ative o segundo plano para continuar registrando sua corrida com a tela bloqueada.',
        'Configurar',
        configurar,
      );
    }
    return const SizedBox.shrink();
  }
}

import '../social/servico_push.dart';
import 'cores_strider.dart';
import 'strider_ui.dart';
import 'package:flutter_activity_recognition/flutter_activity_recognition.dart'
    as motion;
import 'package:strider/l10n/texto_strider.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../servico_permissoes_corrida.dart';

/// Small contextual notices; recording and distance calculations stay in TelaGps.
class AvisosCorrida extends StatefulWidget {
  const AvisosCorrida({
    super.key,
    required this.onLocalizacao,
    this.service,
    this.usarPainel = false,
  });
  final ValueChanged<bool> onLocalizacao;
  final PermissoesCorrida? service;
  final bool usarPainel;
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
  final _painel = ValueNotifier<int>(0);
  bool _painelAberto = false;
  motion.ActivityPermission? _movimento;
  bool _notificacaoSolicitada = false;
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
    _painel.dispose();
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
      } else if (widget.usarPainel && service.ios && ServicoPush.configurado) {
        final n = await ServicoPush.estaAtivo();
        if (mounted && rev == revision) setState(() => notifications = n);
      }
      if (widget.usarPainel && (service.android || service.ios)) {
        try {
          final estado = await service.estadoMovimento();
          if (mounted && rev == revision) _movimento = estado;
        } catch (_) {
          // Os sensores de movimento são opcionais.
        }
      }
    } catch (_) {
      if (mounted && rev == revision) {
        mensagem('Não foi possível verificar o GPS. Tente novamente.');
      }
    } finally {
      if (mounted) _painel.value++;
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
    _painel.value++;
    try {
      await action();
      await verificar();
    } catch (_) {
      mensagem(
        'Não foi possível abrir os ajustes. Confira as permissões do Strider no aparelho.',
      );
    } finally {
      if (mounted) {
        setState(() => busy = false);
        _painel.value++;
      }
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

  Future<bool> preparar() async {
    if (_painelAberto) return false;
    _painelAberto = true;
    try {
      await verificar();
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return false;
      return await showModalBottomSheet<bool>(
            context: context,
            showDragHandle: true,
            isScrollControlled: true,
            builder: (sheet) => SafeArea(
              child: ListenableBuilder(
                listenable: _painel,
                builder: (context, _) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextoStrider(
                        'Preparar a corrida',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 14),
                      _permissao(
                        Icons.location_on_outlined,
                        'Localização · necessária',
                        'Registra rota, distância e ritmo durante a corrida, inclusive com a tela bloqueada. Para medir melhor, permita localização precisa.',
                        lastAvailable == true,
                        gps == false
                            ? (service.ios
                                  ? 'Como ativar'
                                  : 'Ativar localização')
                            : permission == LocationPermission.deniedForever
                            ? 'Abrir ajustes'
                            : 'Permitir localização',
                        permitir,
                      ),
                      if (_movimento != null)
                        _permissao(
                          Icons.directions_run_rounded,
                          'Movimento · opcional',
                          'Ajuda a identificar quando você está parado ou em um veículo.',
                          _movimento == motion.ActivityPermission.GRANTED,
                          _movimento ==
                                  motion.ActivityPermission.PERMANENTLY_DENIED
                              ? 'Abrir ajustes'
                              : 'Permitir',
                          () => executar(() async {
                            if (_movimento ==
                                motion.ActivityPermission.PERMANENTLY_DENIED) {
                              await service.abrirConfiguracoes();
                            } else {
                              await service.solicitarMovimento();
                            }
                          }),
                        ),
                      if (service.android ||
                          (service.ios && ServicoPush.configurado))
                        _permissao(
                          Icons.notifications_none_rounded,
                          'Notificações · opcional',
                          service.android
                              ? 'Mostram o aviso de corrida em andamento no Android.'
                              : 'Receba os alertas do Strider no seu aparelho.',
                          notifications == true,
                          _notificacaoSolicitada ? 'Abrir ajustes' : 'Permitir',
                          () => executar(() async {
                            if (_notificacaoSolicitada) {
                              if (service.android) {
                                await service.abrirNotificacoes();
                              } else {
                                await service.abrirConfiguracoes();
                              }
                            } else if (service.android) {
                              await service.solicitarNotificacoes();
                              _notificacaoSolicitada = true;
                            } else {
                              final resultado = await ServicoPush.ativar();
                              _notificacaoSolicitada =
                                  resultado == ResultadoPush.permissaoNegada;
                              if (resultado == ResultadoPush.falha) {
                                mensagem(
                                  'Não foi possível ativar as notificações.',
                                );
                              }
                            }
                          }),
                        ),
                      const SizedBox(height: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: verdeStrider,
                          foregroundColor: Colors.black,
                        ),
                        onPressed: lastAvailable == true && !busy
                            ? () => Navigator.pop(sheet, true)
                            : null,
                        child: const TextoStrider('Continuar'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ) ??
          false;
    } finally {
      _painelAberto = false;
    }
  }

  Widget _permissao(
    IconData icone,
    String titulo,
    String descricao,
    bool concedida,
    String acao,
    VoidCallback onTap,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: PremiumCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icone, color: concedida ? verdeStrider : Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: TextoStrider(
                  titulo,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextoStrider(
            descricao,
            style: const TextStyle(color: StriderUI.secondary, fontSize: 12),
          ),
          if (concedida)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: TextoStrider(
                '✓ Permitido',
                style: TextStyle(color: verdeStrider),
              ),
            )
          else
            TextButton(
              onPressed: busy ? null : onTap,
              child: TextoStrider(acao),
            ),
        ],
      ),
    ),
  );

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
    if (widget.usarPainel) {
      return lastAvailable == true
          ? const SizedBox.shrink()
          : aviso(
              'Ative a localização para registrar sua corrida.',
              'Preparar a corrida',
              preparar,
            );
    }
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

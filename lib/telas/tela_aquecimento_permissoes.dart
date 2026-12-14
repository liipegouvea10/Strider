import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../servico_permissoes_corrida.dart';
import '../ui/strider_ui.dart';

class TelaAquecimentoPermissoes extends StatefulWidget {
  const TelaAquecimentoPermissoes({super.key, this.service});
  final PermissoesCorrida? service;
  @override
  State<TelaAquecimentoPermissoes> createState() =>
      _TelaAquecimentoPermissoesState();
}

class _TelaAquecimentoPermissoesState extends State<TelaAquecimentoPermissoes>
    with WidgetsBindingObserver {
  late final _service = widget.service ?? PermissoesCorrida();
  LocationPermission? _estado;
  bool? _gps, _notificacoes, _bateria;
  bool _busy = false;
  int _consulta = 0;
  String? _erro, _aviso;
  bool get _autorizado => [
    LocationPermission.whileInUse,
    LocationPermission.always,
  ].contains(_estado);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _atualizar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _atualizar();
  }

  Future<void> _atualizar() async {
    final consulta = ++_consulta;
    try {
      final permission = await _service.estado();
      bool? gps;
      try {
        gps = await _service.gpsAtivo();
      } catch (_) {
        /* Unknown is not a confirmed grant. */
      }
      final notifications = _service.android
          ? await _service.notificacoesAtivas()
          : null;
      final battery = _service.android
          ? await _service.bateriaSemOtimizacao()
          : null;
      if (mounted && consulta == _consulta) {
        setState(() {
          _estado = permission;
          _gps = gps;
          _notificacoes = notifications;
          _bateria = battery;
        });
      }
    } catch (_) {
      if (mounted && consulta == _consulta) {
        setState(
          () => _erro =
              'Não foi possível verificar as permissões. Tente novamente.',
        );
      }
    }
  }

  Future<void> _acao(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _erro = null;
    });
    try {
      await action();
      await _atualizar();
    } catch (_) {
      if (mounted) {
        setState(
          () => _erro =
              'Não foi possível abrir ou alterar essa opção. Confira os ajustes do Strider no aparelho.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _localizacao() => _acao(() async {
    if (_gps == false) {
      await _service.abrirLocalizacao();
      return;
    }
    if (_estado == LocationPermission.deniedForever) {
      await _service.abrirConfiguracoes();
      return;
    }
    if (!_autorizado) await _service.solicitarDuranteUso();
  });
  Future<void> _bateriaAjuda() async {
    final abrir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const TextoStrider('Antes de abrir os ajustes'),
        content: const SingleChildScrollView(
          child: Text(
            '1. Procure Strider na lista. Se necessário, selecione “Todos os apps”.\n\n2. Abra as opções de bateria. Os nomes podem ser “Não otimizar”, “Sem restrições” ou “Permitir atividade em segundo plano”.\n\n3. Volte ao Strider para conferir o estado.\n\nAs telas variam conforme o fabricante. Se a lista não abrir, tentaremos as configurações gerais do Strider. Este ajuste é opcional e pode aumentar o consumo de bateria.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const TextoStrider('CANCELAR'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const TextoStrider('ABRIR AJUSTES'),
          ),
        ],
      ),
    );
    if (abrir != true || !mounted) return;
    await _acao(() async {
      final destino = await _service.abrirBateria();
      if (!mounted) return;
      setState(
        () => _aviso = switch (destino) {
          'battery' =>
            'Ao voltar, verificaremos a otimização padrão do Android. Restrições extras do fabricante podem exigir revisão manual.',
          'app' =>
            'O atalho de bateria não está disponível. Nas configurações do Strider, procure Bateria → Sem restrições. Os nomes podem variar.',
          _ =>
            'Não foi possível abrir os ajustes. Abra Configurações → Apps → Strider → Bateria no aparelho.',
        },
      );
    });
  }

  Widget _cartao({
    required IconData icon,
    required String title,
    required String text,
    required String status,
    Widget? action,
    bool? confirmado,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: StriderUI.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            text,
            style: const TextStyle(color: Colors.white70, height: 1.5),
          ),
          const SizedBox(height: 12),
          Text(
            status,
            style: TextStyle(
              color: confirmado == true
                  ? StriderUI.activeText
                  : confirmado == false
                  ? StriderUI.emphasis
                  : Colors.white60,
              fontSize: 12,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 12), action],
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const TextoStrider('Prepare sua corrida')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Icon(Icons.route_rounded, size: 64, color: StriderUI.primary),
          const SizedBox(height: 20),
          const TextoStrider(
            'SUA CORRIDA.\nCADA PASSO CONTA.',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 16),
          const TextoStrider(
            'Durante um treino iniciado por você, o Strider usa sua localização com a tela bloqueada para registrar a rota, calcular distância e pace e confirmar recompensas. O rastreamento termina ao encerrar o treino; não acompanhamos você fora da corrida.',
            style: TextStyle(color: Colors.white70, height: 1.5),
          ),
          const SizedBox(height: 24),
          _cartao(
            icon: Icons.location_on_outlined,
            title: '1 · Localização',
            confirmado: _estado == null ? null : _autorizado && _gps != false,
            text: _service.ios
                ? 'Permita o GPS para registrar seu percurso. No iPhone, “Durante o Uso do App” permite iniciar a sessão; não exigimos “Sempre”.'
                : 'Permita a localização para registrar seu percurso. Comece a corrida com o Strider aberto; o serviço acompanha o treino com a tela bloqueada.',
            status: _gps == false
                ? 'Localização do aparelho desligada'
                : _autorizado
                ? 'Localização autorizada'
                : _estado == null
                ? 'Verificando permissão…'
                : 'Permissão de localização necessária',
            action: !_autorizado || _gps == false
                ? FilledButton(
                    onPressed: _busy ? null : _localizacao,
                    child: Text(
                      _gps == false
                          ? 'ATIVAR LOCALIZAÇÃO'
                          : _estado == LocationPermission.deniedForever
                          ? 'ABRIR CONFIGURAÇÕES'
                          : 'Entendi e Permitir',
                    ),
                  )
                : null,
          ),
          if (_service.android)
            _cartao(
              icon: Icons.notifications_active_outlined,
              title: '2 · Notificações',
              confirmado: _notificacoes,
              text:
                  'Veja tempo, distância e ritmo na notificação da corrida. A permissão de notificações é independente do GPS.',
              status: _notificacoes == true
                  ? 'Notificações da corrida autorizadas'
                  : _notificacoes == false
                  ? 'Notificações desativadas'
                  : 'Não foi possível confirmar as notificações',
              action: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_notificacoes != true)
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _acao(_service.solicitarNotificacoes),
                      child: const TextoStrider('PERMITIR NOTIFICAÇÕES'),
                    ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => _acao(_service.abrirNotificacoes),
                    child: const TextoStrider('ABRIR AJUSTES DE NOTIFICAÇÕES'),
                  ),
                ],
              ),
            ),
          _cartao(
            icon: Icons.battery_saver_outlined,
            title: _service.android
                ? '3 · Ajuda com bateria'
                : 'Segundo plano no iPhone',
            text: _service.android
                ? 'Sua corrida foi interrompida com a tela bloqueada? Confira as opções de bateria. As telas e os nomes variam por fabricante. Esse ajuste é opcional.'
                : 'Comece a corrida com o Strider aberto. O GPS está configurado para continuar com a tela bloqueada, respeitando o iOS. Não é necessário procurar “Sem restrições” no iPhone. Encerrar o app à força pode interromper o treino.',
            status: _service.android
                ? (_bateria == true
                      ? 'Isenção da otimização padrão confirmada; outros limites do fabricante podem existir'
                      : _bateria == false
                      ? 'Otimização padrão ativa — não significa que a corrida será interrompida'
                      : 'Estado da otimização não confirmado')
                : '“Sempre” não é uma condição para começar',
            action: _service.android
                ? OutlinedButton.icon(
                    onPressed: _busy ? null : _bateriaAjuda,
                    icon: const Icon(Icons.settings_outlined),
                    label: const TextoStrider('REVISAR BATERIA'),
                  )
                : null,
          ),
          if (_aviso != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                _aviso!,
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          if (_erro != null)
            Text(_erro!, style: const TextStyle(color: StriderUI.emphasis)),
          const TextoStrider(
            'Clima: ao iniciar e concluir um treino conectado, uma posição aproximada é enviada pelo Supabase à OpenWeather para verificar chuva e trovoada. A rota completa não é enviada à OpenWeather.',
            style: TextStyle(fontSize: 12, color: Colors.white54, height: 1.5),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy || !_autorizado || _gps == false
                ? null
                : () => Navigator.pop(context, true),
            child: Text(_busy ? 'AGUARDE…' : 'COMEÇAR MEU TREINO'),
          ),
          TextButton(
            onPressed: _busy ? null : () => _acao(() async {}),
            child: const TextoStrider('VERIFICAR NOVAMENTE'),
          ),
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            child: const TextoStrider('AGORA NÃO'),
          ),
        ],
      ),
    ),
  );
}

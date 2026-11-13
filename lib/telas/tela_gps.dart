import 'tela_salvar_atividade.dart';
import '../acompanhamento_corrida.dart';
import '../anticheat_corrida.dart';
import 'package:flutter_activity_recognition/flutter_activity_recognition.dart'
    as motion;
import 'dart:async';
import 'package:uuid/uuid.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../mapa/mapa_corrida_mapbox.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../servico_armazenamento.dart';
import '../servico_perfil_fisico.dart';
import '../modelos/dados_fisicos.dart';
import '../calorias_corrida.dart';
import '../ui/metricas_corrida.dart';
import '../servico_competicao.dart';
import '../servico_clima_corrida.dart';
import 'tela_aquecimento_permissoes.dart';

class TelaGps extends StatefulWidget {
  const TelaGps({super.key});

  @override
  State<TelaGps> createState() => _TelaGpsState();
}

class _TelaGpsState extends State<TelaGps> {
  AntiCheatCorrida _antiCheat = AntiCheatCorrida();
  StreamSubscription<motion.Activity>? _movimento;
  DateTime? _movimentoEm;
  bool _veiculo = false;
  DateTime? _ultimoFix;
  Future<void> _iniciarMovimento() async {
    try {
      final sensor = motion.FlutterActivityRecognition.instance;
      var permission = await sensor.checkPermission();
      if (permission == motion.ActivityPermission.DENIED) {
        permission = await sensor.requestPermission();
      }
      if (permission != motion.ActivityPermission.GRANTED ||
          !mounted ||
          !_emCorrida) {
        return;
      }
      await _movimento?.cancel();
      _movimento = sensor.activityStream.listen(
        (a) {
          _movimentoEm = DateTime.now();
          _veiculo =
              a.confidence == motion.ActivityConfidence.HIGH &&
              (a.type == motion.ActivityType.IN_VEHICLE ||
                  a.type == motion.ActivityType.ON_BICYCLE);
        },
        onError: (Object _) {
          _veiculo = false;
        },
      );
    } catch (_) {
      _veiculo = false;
    }
  }

  DadosFisicos? _fisico, _fisicoCorrida;
  final _energia = CaloriasCorrida();
  Future<void> _carregarFisico() async {
    if (ServicoArmazenamento.contaAtual == 'visitante') return;
    final conta = ServicoArmazenamento.contaAtual;
    try {
      final local = DadosFisicos.fromMap(
        (await ServicoArmazenamento.carregarDados())['fisico'],
      );
      if (mounted && conta == ServicoArmazenamento.contaAtual && !_emCorrida) {
        setState(() => _fisico = local);
      }
      final remoto = await ServicoPerfilFisico().carregar();
      if (mounted && conta == ServicoArmazenamento.contaAtual && !_emCorrida) {
        setState(() => _fisico = remoto);
      }
    } catch (_) {
      /* Missing data never blocks GPS recording. */
    }
  }

  void _atualizarEnergia() => _energia.atualizar(
    segundosAtivos: _cronometro.elapsed.inSeconds,
    distanciaKm: _distanciaKm,
    perfil: _fisicoCorrida,
  );
  String get _kcalTexto =>
      (_emCorrida ? _fisicoCorrida : _fisico) == null ||
          (_emCorrida ? _fisicoCorrida : _fisico)!.idade < 19
      ? '—'
      : _energia.kcal.toStringAsFixed(0);
  bool _gpsPronto = false;
  String? _erroGps;
  String? _idCorrida;
  DateTime? _iniciadaEm, _concluidaEm;
  LatLng? _ultimoPonto;
  final Stopwatch _cronometro = Stopwatch();
  bool _emCorrida = false;
  bool _pausado = false;
  bool _salvando = false;
  final String _contaDaAtividade = ServicoArmazenamento.contaAtual;
  PlanoStrider _plano = const PlanoStrider();
  bool _usarBoost = false;
  bool _boostCorrida = false;
  int _segundosTotais = 0;
  Timer? _timer;

  double _distanciaKm = 0.0;
  final List<LatLng> _rotaPontos = [];
  var _posicaoAtual = const LatLng(-22.906847, -43.172896);

  StreamSubscription<Position>? _positionStream;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _aquecimento());
    _carregarPlano();
    _carregarFisico();
  }

  Future<void> _carregarPlano() async {
    if (ServicoArmazenamento.contaAtual == 'visitante') return;
    try {
      final plano = await ServicoCompeticao().plano();
      if (mounted) setState(() => _plano = plano);
    } catch (_) {
      /* A gravação offline do GPS não depende da consulta do plano. */
    }
  }

  Future<void> _aquecimento() async {
    final accepted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const TelaAquecimentoPermissoes()),
    );
    if (!mounted) return;
    if (accepted == true) {
      await _verificarPermissoesGPS();
    } else if (!_emCorrida) {
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _movimento?.cancel();
    _positionStream?.cancel();
    _cronometro.stop();
    unawaited(AcompanhamentoCorrida.encerrar());
    super.dispose();
  }

  Future<void> _verificarPermissoesGPS() async {
    try {
      bool servicoHabilitado = await Geolocator.isLocationServiceEnabled();
      if (!servicoHabilitado) {
        throw StateError('Ative a localização do aparelho.');
      }

      LocationPermission permissao = await Geolocator.checkPermission();
      if (permissao == LocationPermission.denied ||
          permissao == LocationPermission.deniedForever) {
        throw StateError(
          'Autorize a localização nas configurações do aparelho.',
        );
      }

      Position posicao = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      setState(() {
        _posicaoAtual = LatLng(posicao.latitude, posicao.longitude);
        _gpsPronto = true;
        _erroGps = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _gpsPronto = false;
          _erroGps =
              'GPS indisponível. Verifique a localização e as permissões.';
        });
      }
    }
  }

  void _iniciarCorrida() {
    if (!_gpsPronto || _emCorrida) return;
    _timer?.cancel();
    _movimento?.cancel();
    _positionStream?.cancel();
    _antiCheat = AntiCheatCorrida();
    _ultimoFix = null;
    _veiculo = false;
    _movimentoEm = null;
    _idCorrida = const Uuid().v4();
    _iniciadaEm = DateTime.now();
    _concluidaEm = null;
    unawaited(_observarClima('start'));
    _boostCorrida = _usarBoost;
    _fisicoCorrida = _fisico;
    _energia.reiniciar();
    _ultimoPonto = null;
    _cronometro
      ..reset()
      ..start();
    setState(() {
      _emCorrida = true;
      _pausado = false;
      _segundosTotais = 0;
      _distanciaKm = 0.0;
      _rotaPontos.clear();
    });

    unawaited(_iniciarMovimento());
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted && !_pausado) {
        setState(() {
          _segundosTotais = _cronometro.elapsed.inSeconds;
          _atualizarEnergia();
        });
        if (_segundosTotais % 5 == 0) {
          unawaited(
            AcompanhamentoCorrida.atualizar(
              _formatarTempo(_segundosTotais),
              _distanciaKm.toStringAsFixed(2),
              _calcularPace(),
            ),
          );
        }
      }
    });

    final LocationSettings locationSettings =
        defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 5,
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Strider · corrida em andamento',
              notificationText:
                  'Registrando sua rota. Abra o Strider para pausar ou encerrar.',
              enableWakeLock: true,
            ),
          )
        : defaultTargetPlatform == TargetPlatform.iOS
        ? AppleSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 5,
            activityType: ActivityType.fitness,
            pauseLocationUpdatesAutomatically: false,
            showBackgroundLocationIndicator: true,
            allowBackgroundLocationUpdates: true,
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 5,
          );

    _positionStream =
        Geolocator.getPositionStream(locationSettings: locationSettings).listen(
          (Position position) {
            if (mounted && !_pausado && _emCorrida && position.accuracy <= 30) {
              var novoPonto = LatLng(position.latitude, position.longitude);

              if (_ultimoPonto != null && _ultimoFix != null) {
                final dt =
                    position.timestamp.difference(_ultimoFix!).inMilliseconds /
                    1000;
                final meters = Geolocator.distanceBetween(
                  _ultimoPonto!.latitude,
                  _ultimoPonto!.longitude,
                  novoPonto.latitude,
                  novoPonto.longitude,
                );
                final fresh =
                    _movimentoEm != null &&
                    DateTime.now().difference(_movimentoEm!).inSeconds <= 30;
                if (!_antiCheat.segmento(
                  meters,
                  dt,
                  veiculo: _veiculo && fresh,
                )) {
                  return;
                }
              }
              _ultimoFix = position.timestamp;
              setState(() {
                if (_ultimoPonto != null) {
                  double distanciaMetros = Geolocator.distanceBetween(
                    _ultimoPonto!.latitude,
                    _ultimoPonto!.longitude,
                    novoPonto.latitude,
                    novoPonto.longitude,
                  );
                  _distanciaKm += distanciaMetros / 1000;
                }
                _posicaoAtual = novoPonto;
                _ultimoPonto = novoPonto;
                _rotaPontos.add(novoPonto);
              });
            }
          },
          onError: (Object erro) {
            if (!mounted) return;
            _pausarCorrida();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Sinal GPS interrompido. Treino pausado; verifique a localização.',
                ),
              ),
            );
          },
        );
  }

  void _pausarCorrida() {
    _atualizarEnergia();
    _cronometro.stop();
    _ultimoPonto = null;
    setState(() {
      _pausado = true;
    });
  }

  void _retomarCorrida() {
    _cronometro.start();
    _ultimoPonto = null;
    _ultimoFix = null;
    setState(() {
      _pausado = false;
    });
  }

  Future<void> _observarClima(String fase) async {
    final id = _idCorrida;
    if (id == null) return;
    await ServicoClimaCorrida.observar(
      runId: id,
      fase: fase,
      latitude: _posicaoAtual.latitude,
      longitude: _posicaoAtual.longitude,
    );
  }

  Future _salvarTreinoESair(Map<String, dynamic> atividade) async {
    if (ServicoArmazenamento.contaAtual != _contaDaAtividade) {
      throw StateError('A conta mudou durante o treino.');
    }
    final motivo = atividade['activity_type'] == 'cycle'
        ? null
        : _antiCheat.motivo ??
              AntiCheatCorrida.validarMedia(_distanciaKm, _segundosTotais);
    if (motivo != null) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Atividade não pontuada'),
          content: Text(motivo),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('ENTENDI'),
            ),
          ],
        ),
      );
      throw StateError(motivo);
    }

    setState(() => _salvando = true);

    final rotaSerializada = _rotaPontos
        .map((ponto) => {'lat': ponto.latitude, 'lng': ponto.longitude})
        .toList();

    final double kmRegistrado = _distanciaKm;
    final String tempoFormatado = _formatarTempo(_segundosTotais);
    final String paceFormatado = _calcularPace();

    try {
      await ServicoArmazenamento.salvarCorrida(
        id: _idCorrida!,
        atividade: atividade,
        distanciaKm: kmRegistrado,
        segundosTotais: _segundosTotais,
        paceMedio: paceFormatado,
        rota: rotaSerializada,
        usarBoost: _boostCorrida,
        concluidaEm: _concluidaEm,
        iniciadaEm: _iniciadaEm,
      );
    } catch (_) {
      if (mounted) setState(() => _salvando = false);
      rethrow;
    }

    // Primeiro garante a gravação local; a rede nunca é requisito para salvar.
    try {
      await _positionStream?.cancel();
    } catch (_) {
      /* Activity is already safely persisted. */
    }
    _positionStream = null;
    await AcompanhamentoCorrida.encerrar();
    _timer?.cancel();
    await _observarClima('end');

    if (!mounted) return;
    setState(() => _emCorrida = false);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    Navigator.pop(context);
    Navigator.pop(context, {
      'idCorrida': _idCorrida,
      'atividadeEditada': true,
      'km': kmRegistrado,
      'duracao': tempoFormatado,
      'pace': paceFormatado,
    });
  }

  Future<void> _finalizarCorrida() async {
    _concluidaEm = DateTime.now();
    _pausarCorrida();
    _segundosTotais = _cronometro.elapsed.inSeconds;
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TelaSalvarAtividade(
          rota: _rotaPontos
              .map((p) => {'lat': p.latitude, 'lng': p.longitude})
              .toList(),
          km: _distanciaKm,
          segundos: _segundosTotais,
          salvar: (details) async {
            await _salvarTreinoESair(details);
          },
        ),
      ),
    );
    if (mounted && _emCorrida && result != true) {
      _concluidaEm = null;
      _retomarCorrida();
    }
  }

  String _formatarTempo(int segundos) {
    int min = segundos ~/ 60;
    int seg = segundos % 60;
    int hora = min ~/ 60;
    min = min % 60;
    if (hora > 0) {
      return '${hora.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')}:${seg.toString().padLeft(2, '0')}';
    }
    return '${min.toString().padLeft(2, '0')}:${seg.toString().padLeft(2, '0')}';
  }

  String _calcularPace() {
    if (_distanciaKm <= 0.001 || _segundosTotais == 0) return '--:--/km';
    final paceSegundos = (_segundosTotais / _distanciaKm).round();
    int min = paceSegundos ~/ 60;
    int seg = paceSegundos % 60;
    return "$min'${seg.toString().padLeft(2, '0')}\"/km";
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_emCorrida,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _salvando) return;
        await _confirmarSaida();
      },
      child: Scaffold(
        body: Stack(
          children: [
            MapaCorridaMapbox(
              posicao: _posicaoAtual,
              rota: List.unmodifiable(_rotaPontos),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                          ),
                          onPressed: _confirmarSaida,
                        ),
                        const Text(
                          'STRIDER LIVE GPS',
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(width: 48),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_erroGps != null)
                      TextButton(
                        onPressed: _aquecimento,
                        child: Text('$_erroGps Tentar novamente.'),
                      ),
                    if (!_emCorrida && _plano.pro) ...[
                      FilterChip(
                        selected: _usarBoost,
                        onSelected: _plano.boostRestante > 0
                            ? (v) => setState(() => _usarBoost = v)
                            : null,
                        avatar: const Icon(Icons.bolt, size: 18),
                        label: Text(
                          'Boost ${_plano.multiplicador}x · ${_plano.boostRestante}/${_plano.limiteBoost} nesta semana',
                        ),
                      ),
                      const Text(
                        'O bônus é confirmado ao sincronizar o treino.',
                        style: TextStyle(color: Colors.white54, fontSize: 10),
                      ),
                    ],
                    if (!_emCorrida && _plano.id == 'pro2')
                      const Text(
                        'ELITE · ATIVE UMA FICHA PARA RECEBER 2x',
                        style: TextStyle(
                          color: Color(0xFFFFC86B),
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    MetricasCorrida(
                      distancia: _distanciaKm.toStringAsFixed(2),
                      tempo: _formatarTempo(_segundosTotais),
                      ritmo: _calcularPace(),
                      kcal: _kcalTexto,
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 30,
              left: 20,
              right: 20,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (!_emCorrida) ...[
                    Expanded(
                      child: SizedBox(
                        height: 60,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF19A94D),
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: _gpsPronto ? _iniciarCorrida : null,
                          child: const Text(
                            'INICIAR CORRIDA',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    if (_pausado) ...[
                      FloatingActionButton.large(
                        heroTag: 'retomar',
                        backgroundColor: const Color(0xFF19A94D),
                        onPressed: _retomarCorrida,
                        child: const Icon(
                          Icons.play_arrow,
                          color: Colors.black,
                          size: 36,
                        ),
                      ),
                    ] else ...[
                      FloatingActionButton.large(
                        heroTag: 'pausar',
                        backgroundColor: Colors.orangeAccent,
                        onPressed: _pausarCorrida,
                        child: const Icon(
                          Icons.pause,
                          color: Colors.black,
                          size: 36,
                        ),
                      ),
                    ],
                    const SizedBox(width: 24),
                    FloatingActionButton.large(
                      heroTag: 'parar',
                      backgroundColor: Colors.redAccent,
                      onPressed: _finalizarCorrida,
                      child: const Icon(
                        Icons.stop,
                        color: Colors.white,
                        size: 36,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmarSaida() async {
    if (_salvando) return;
    if (!_emCorrida) {
      Navigator.pop(context);
      return;
    }
    final descartar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Descartar treino?'),
        content: const Text('O treino em andamento ainda não foi salvo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('CONTINUAR'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('DESCARTAR'),
          ),
        ],
      ),
    );
    if (descartar != true || !mounted) return;
    setState(() => _emCorrida = false);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.pop(context);
  }
}

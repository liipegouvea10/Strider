import '../modelos/modalidade_atividade.dart';
import '../modelos/recordes_pessoais.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strider/l10n/texto_strider.dart';
import '../voz/coach_voz.dart';
import '../planilhas/modelo_planilha.dart';
import '../voz/controle_voz.dart';
import '../modelos/filtro_qualidade_gps.dart';
import '../modelos/parciais_corrida.dart';
import '../ui/feedback_strider.dart';
import '../ui/cores_strider.dart';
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
import '../mapa/trechos_percurso.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../servico_armazenamento.dart';
import '../social/servico_push.dart';
import 'package:intl/intl.dart';
import '../servico_perfil_fisico.dart';
import '../modelos/dados_fisicos.dart';
import '../calorias_corrida.dart';
import '../ui/metricas_corrida.dart';
import '../servico_competicao.dart';
import '../servico_clima_corrida.dart';
import '../ui/avisos_corrida.dart';
import '../ui/celebracao_quilometros.dart';

class TelaGps extends StatefulWidget {
  const TelaGps({
    super.key,
    this.treino,
    this.iniciarGuiado = false,
    this.modalidade = ModalidadeAtividade.corrida,
  });
  final TreinoPlanilha? treino;
  final bool iniciarGuiado;
  final ModalidadeAtividade modalidade;

  @override
  State<TelaGps> createState() => _TelaGpsState();
}

class _TelaGpsState extends State<TelaGps> with WidgetsBindingObserver {
  late ModalidadeAtividade _modalidade = widget.modalidade;
  int _tempoPedalMs = 0;
  int get _tempoParciaisMs =>
      _modalidade.usaVelocidade ? _tempoPedalMs : _tempoAtivoMs;

  SessaoCoach? _coach;
  AcompanhamentoPlanilha? _guiado;
  AntiCheatCorrida _antiCheat = AntiCheatCorrida();
  StreamSubscription<motion.Activity>? _movimento;
  DateTime? _movimentoEm;
  bool _veiculo = false;
  bool _paradoConfirmado = false;
  Position? _ultimoGpsConfiavel;
  final _filtroGps = const FiltroQualidadeGps();
  DateTime? _ultimoFix;
  Future<void> _iniciarMovimento() async {
    try {
      final sensor = motion.FlutterActivityRecognition.instance;
      final permission = await sensor.checkPermission();
      if (permission != motion.ActivityPermission.GRANTED ||
          !mounted ||
          !_emCorrida) {
        return;
      }
      await _movimento?.cancel();
      _movimento = sensor.activityStream.listen(
        (a) {
          _movimentoEm = DateTime.now();
          _paradoConfirmado =
              a.confidence == motion.ActivityConfidence.HIGH &&
              a.type == motion.ActivityType.STILL;
          _veiculo =
              a.confidence == motion.ActivityConfidence.HIGH &&
              (a.type == motion.ActivityType.IN_VEHICLE ||
                  a.type == motion.ActivityType.ON_BICYCLE);
        },
        onError: (Object _) {
          _veiculo = false;
          _paradoConfirmado = false;
        },
      );
    } catch (_) {
      _veiculo = false;
      _paradoConfirmado = false;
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
    segundosAtivos: _tempoAtivoMs ~/ 1000,
    distanciaKm: _distanciaKm,
    perfil: _fisicoCorrida,
  );
  String get _kcalTexto =>
      _modalidade.usaVelocidade ||
          (_emCorrida ? _fisicoCorrida : _fisico) == null ||
          (_emCorrida ? _fisicoCorrida : _fisico)!.idade < 19
      ? '—'
      : _energia.kcal.toStringAsFixed(0);
  final _avisos = GlobalKey<AvisosCorridaState>();
  bool _gpsPronto = false;
  bool _buscandoGps = false;
  int _consultaGps = 0;
  String? _erroGps;
  String? _idCorrida;
  int _kmVisualRecuperado = 0;
  DateTime? _iniciadaEm, _concluidaEm;
  LatLng? _ultimoPonto;
  final _horariosGps = Map<LatLng, int>.identity();
  final Stopwatch _cronometro = Stopwatch();
  int _tempoRecuperadoMs = 0;
  int get _tempoAtivoMs => _tempoRecuperadoMs + _cronometro.elapsedMilliseconds;
  bool _carregandoTreino = true;
  bool _treinoRecuperado = false;
  String? _erroCheckpoint;
  Future<void> _ultimaGravacao = Future.value();

  void _checkpoint() {
    final id = _idCorrida;
    if (!_emCorrida || _salvando || id == null) return;
    final dados = {
      'id': id,
      'iniciada': _iniciadaEm!.toUtc().toIso8601String(),
      'concluida': _concluidaEm?.toUtc().toIso8601String(),
      'ms': _tempoAtivoMs,
      'km': _distanciaKm,
      'pace': _calcularPace(),
      'modalidade': _modalidade.id,
      'pedal_ms': _tempoPedalMs,
      'kcal': _energia.kcal,
      'fisico': _fisicoCorrida?.toMap(),
      'boost': _boostCorrida,
      'parciais': _parciais.checkpoint(),
      if (_guiado != null) 'planilha': _guiado!.checkpoint(),
      'rota': _rotaSerializada(),
      'ultimo_km': _coach?.marcos.ultimo ?? 0,
      'anticheat': [
        _antiCheat.altaMetros,
        _antiCheat.altaSegundos,
        _antiCheat.veiculoMetros,
        _antiCheat.veiculoSegundos,
        _antiCheat.motivo,
      ],
    };
    _ultimaGravacao =
        ServicoArmazenamento.gravarTreinoEmAndamento(_contaDaAtividade, dados)
            .then((_) {
              if (mounted && _erroCheckpoint != null) {
                setState(() => _erroCheckpoint = null);
              }
            })
            .catchError((Object _) {
              if (mounted && _erroCheckpoint == null) {
                setState(
                  () => _erroCheckpoint =
                      'Não foi possível gravar o progresso agora. O Strider vai tentar novamente.',
                );
              }
            });
  }

  List<Map<String, double>> _rotaSerializada() => [
    for (final ponto in _rotaPontos)
      {
        'lat': ponto.latitude,
        'lng': ponto.longitude,
        if (ponto is InicioTrecho) chaveInicioTrecho: 1,
        if (_horariosGps[ponto] case final ms?) 't_ms': ms.toDouble(),
      },
  ];

  Future<void> _recuperarTreino() async {
    try {
      final dados = await ServicoArmazenamento.carregarTreinoEmAndamento(
        _contaDaAtividade,
      );
      if (!mounted || dados == null) return;
      final rota = coordenadasRotaMapbox(dados['rota']);
      final iniciada = DateTime.parse(dados['iniciada'] as String);
      final concluida = DateTime.tryParse(
        dados['concluida'] as String? ?? '',
      )?.toLocal();
      final parciais = ParciaisCorrida.restaurar(
        Map<String, dynamic>.from(dados['parciais'] as Map),
      );
      final seguranca = dados['anticheat'] as List;
      setState(() {
        _idCorrida = dados['id'] as String;
        _modalidade = ModalidadeAtividade.de(dados['modalidade']);
        _tempoPedalMs = (dados['pedal_ms'] as num?)?.toInt() ?? 0;
        _iniciadaEm = iniciada;
        _concluidaEm = concluida;
        _tempoRecuperadoMs = dados['ms'] as int;
        _segundosTotais = _tempoAtivoMs ~/ 1000;
        _distanciaKm = (dados['km'] as num).toDouble();
        // Previously completed milestones must not replay after recovery.
        _kmVisualRecuperado = _distanciaKm.isFinite ? _distanciaKm.floor() : 0;
        _rotaPontos.addAll(rota);
        final rotaSalva = dados['rota'] as List;
        if (rotaSalva.length == rota.length) {
          for (final (i, ponto) in rota.indexed) {
            if ((rotaSalva[i] as Map)['t_ms'] case final num ms
                when ms.isFinite) {
              _horariosGps[ponto] = ms.toInt();
            }
          }
        }
        if (rota.isNotEmpty) _posicaoAtual = rota.last;
        _parciais = parciais;
        if (dados['planilha'] case final Map planilha) {
          _guiado = AcompanhamentoPlanilha.restaurar(planilha);
        }
        _fisicoCorrida = DadosFisicos.fromMap(dados['fisico']);
        _energia.restaurar((dados['kcal'] as num).toDouble(), _segundosTotais);
        _boostCorrida = dados['boost'] == true;
        _antiCheat
          ..altaMetros = (seguranca[0] as num).toDouble()
          ..altaSegundos = (seguranca[1] as num).toDouble()
          ..veiculoMetros = (seguranca[2] as num).toDouble()
          ..veiculoSegundos = (seguranca[3] as num).toDouble()
          ..motivo = seguranca[4] as String?;
        _emCorrida = true;
        _pausado = true;
        _treinoRecuperado = true;
      });
      if (_modalidade.pontuaCorrida) {
        _coach = CoachVoz.instance.novaSessao(
          ultimoKmRecuperado: dados['ultimo_km'] as int,
        );
      }
      if (_modalidade.pontuaCorrida) AcompanhamentoCorrida.iniciar(_idCorrida!);
      _publicarAcompanhamento(inicio: true);
    } catch (_) {
      if (mounted) {
        setState(
          () => _erroCheckpoint =
              'Não foi possível ler o treino local. Reabra esta tela para tentar novamente.',
        );
      }
      return;
    } finally {
      if (mounted && _erroCheckpoint == null) {
        setState(() => _carregandoTreino = false);
        if (!_emCorrida) unawaited(_preparacaoInicial());
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _checkpoint();
  }

  bool _emCorrida = false;
  bool _metricasAmpliadas = false;
  bool _pausado = false;
  bool _reconectandoGps = false;
  String? _avisoRastreamento;
  int _geracaoRastreamento = 0;
  Future<void>? _encerrandoRastreamento;
  bool _salvando = false;
  final String _contaDaAtividade = ServicoArmazenamento.contaAtual;
  PlanoStrider _plano = const PlanoStrider();
  bool _usarBoost = false;
  bool _boostCorrida = false;
  int _segundosTotais = 0;
  Timer? _timer;

  var _parciais = ParciaisCorrida();
  double _distanciaKm = 0.0;
  final List<LatLng> _rotaPontos = [];
  var _posicaoAtual = const LatLng(-22.906847, -43.172896);

  StreamSubscription<Position>? _positionStream;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_recuperarTreino());
    unawaited(CoachVoz.instance.preparar());
    AcompanhamentoCorrida.preparar();
    AcompanhamentoCorrida.retorno.addListener(_retornarAoTreino);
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

  void _retornarAoTreino() {
    if (!mounted || !_emCorrida || _salvando) return;
    final route = ModalRoute.of(context);
    if (route != null) Navigator.of(context).popUntil((r) => r == route);
  }

  void _publicarAcompanhamento({bool inicio = false}) {
    if (!_emCorrida || !_modalidade.pontuaCorrida) return;
    unawaited(
      AcompanhamentoCorrida.atualizar(
        segundos: _tempoAtivoMs ~/ 1000,
        km: _distanciaKm,
        pausada: _pausado,
        inicio: inicio,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AcompanhamentoCorrida.retorno.removeListener(_retornarAoTreino);
    _timer?.cancel();
    _movimento?.cancel();
    unawaited(_cancelarRastreamento());
    _cronometro.stop();
    _coach?.cancelar();
    unawaited(AcompanhamentoCorrida.encerrar());
    super.dispose();
  }

  static const _chavePreparacao = 'strider.preparacao_corrida.v1';
  Future<void>? _posicaoEmConsulta;
  bool _primeiraPreparacao = false;

  Future<void> _preparacaoInicial() async {
    if (!mounted || _emCorrida) return;
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      // A corrida pode continuar mesmo sem preferências locais.
    }
    if (!mounted || _emCorrida || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (prefs?.getBool(_chavePreparacao) != true) {
      _primeiraPreparacao = true;
      final confirmou = await _avisos.currentState?.preparar() ?? false;
      _primeiraPreparacao = false;
      if (!mounted || !confirmou) return;
      unawaited(
        prefs
            ?.setBool(_chavePreparacao, true)
            .then<void>((_) {}, onError: (Object _) {}),
      );
    }
    if (mounted &&
        widget.iniciarGuiado &&
        ModalRoute.of(context)?.isCurrent == true) {
      await _prepararCorrida();
    }
  }

  Future<void> _verificarPermissoesGPS() {
    return _posicaoEmConsulta ??= _buscarPosicaoInicial().whenComplete(() {
      _posicaoEmConsulta = null;
    });
  }

  Future<void> _buscarPosicaoInicial() async {
    if (_buscandoGps || _emCorrida) return;
    final consulta = ++_consultaGps;
    setState(() {
      _buscandoGps = true;
      _erroGps = null;
    });

    Position? posicao;
    String? erro;
    try {
      final servicoAtivo = await Geolocator.isLocationServiceEnabled();
      final permissao = await Geolocator.checkPermission();
      if (!servicoAtivo) {
        erro = 'Ative a localização do aparelho.';
      } else if (permissao != LocationPermission.whileInUse &&
          permissao != LocationPermission.always) {
        erro = 'Permita a localização do Strider durante o uso.';
      } else {
        posicao = await Geolocator.getCurrentPosition(
          timeLimit: const Duration(seconds: 30),
        );
      }
    } on TimeoutException {
      erro = 'O GPS ainda não localizou você. Tente ao ar livre.';
    } catch (_) {
      erro = 'Não foi possível obter sua posição pelo GPS.';
    }

    if (!mounted || consulta != _consultaGps) return;
    setState(() {
      _buscandoGps = false;
      _gpsPronto = posicao != null;
      _erroGps = erro;
      if (posicao != null) {
        _posicaoAtual = LatLng(posicao.latitude, posicao.longitude);
      }
    });
  }

  bool _preparandoCorrida = false;
  Future<void> _prepararCorrida() async {
    if (_preparandoCorrida ||
        _carregandoTreino ||
        _primeiraPreparacao ||
        _emCorrida) {
      return;
    }
    setState(() => _preparandoCorrida = true);
    try {
      final avisos = _avisos.currentState;
      if (avisos?.lastAvailable != true && await avisos?.preparar() != true) {
        return;
      }
      if (!mounted) return;
      if (!_gpsPronto) await _verificarPermissoesGPS();
      if (!mounted || !_gpsPronto || avisos?.lastAvailable != true) return;
      final iniciar = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        useSafeArea: false,
        builder: (_) => const ContagemCorrida(),
      );
      if (mounted &&
          iniciar == true &&
          ServicoArmazenamento.contaAtual == _contaDaAtividade) {
        _iniciarCorrida();
      }
    } finally {
      if (mounted) setState(() => _preparandoCorrida = false);
    }
  }

  void _iniciarCorrida() {
    if (!_gpsPronto || _emCorrida) return;
    _timer?.cancel();
    _timer = null;
    _movimento?.cancel();
    unawaited(_cancelarRastreamento());
    _antiCheat = AntiCheatCorrida();
    _ultimoFix = null;
    _ultimoGpsConfiavel = null;
    _veiculo = false;
    _paradoConfirmado = false;
    _movimentoEm = null;
    _idCorrida = const Uuid().v4();
    _kmVisualRecuperado = 0;
    _iniciadaEm = DateTime.now();
    _concluidaEm = null;
    unawaited(_observarClima('start'));
    _boostCorrida = _modalidade.pontuaCorrida && _usarBoost;
    _fisicoCorrida = _fisico;
    _energia.reiniciar();
    _ultimoPonto = null;
    _tempoRecuperadoMs = 0;
    _tempoPedalMs = 0;
    _cronometro
      ..reset()
      ..start();
    setState(() {
      _emCorrida = true;
      _pausado = false;
      _avisoRastreamento = null;
      _segundosTotais = 0;
      _distanciaKm = 0.0;
      _parciais = ParciaisCorrida();
      _rotaPontos.clear();
      _horariosGps.clear();
    });

    if (_modalidade.pontuaCorrida) _coach = CoachVoz.instance.novaSessao();
    _guiado = widget.treino == null
        ? null
        : AcompanhamentoPlanilha(widget.treino!);
    _anunciarEtapa();
    if (_modalidade.pontuaCorrida) AcompanhamentoCorrida.iniciar(_idCorrida!);
    _publicarAcompanhamento(inicio: true);
    _checkpoint();
    _ativarRastreamento();
  }

  String _restantePlanilha(AcompanhamentoPlanilha guia) {
    final falta = guia.falta(_segundosTotais, _distanciaKm);
    return guia.etapa!.km > 0
        ? '${falta.km.toStringAsFixed(2)} km'
        : _formatarTempo(falta.segundos);
  }

  void _anunciarEtapa() {
    final guia = _guiado;
    if (guia == null) return;
    final etapa = guia.etapa;
    _coach?.anunciarEtapa(
      etapa == null
          ? mensagemStrider(context, 'Etapas do treino concluídas.')
          : mensagemStrider(context, 'Etapa: {name}.', {
              'name': mensagemStrider(context, etapa.nome),
            }),
    );
  }

  void _ativarRastreamento() {
    unawaited(_iniciarMovimento());
    _timer ??= Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted && !_pausado) {
        setState(() {
          _segundosTotais = _tempoAtivoMs ~/ 1000;
          _atualizarEnergia();
          if (_guiado?.atualizar(_segundosTotais, _distanciaKm) == true) {
            _anunciarEtapa();
          }
        });
      }
      if (mounted && timer.tick % 5 == 0) {
        _publicarAcompanhamento();
        if (!_pausado) _checkpoint();
      }
    });

    final LocationSettings locationSettings =
        defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 5,
            foregroundNotificationConfig: ForegroundNotificationConfig(
              notificationTitle: 'Strider · ${_modalidade.nome} em andamento',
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

    final geracao = ++_geracaoRastreamento;
    try {
      _positionStream =
          Geolocator.getPositionStream(
            locationSettings: locationSettings,
          ).listen(
            (Position position) {
              if (mounted &&
                  geracao == _geracaoRastreamento &&
                  !_pausado &&
                  _emCorrida &&
                  _filtroGps.utilizavel(position)) {
                final novoPonto = LatLng(position.latitude, position.longitude);
                final anterior = _ultimoFix;
                final intervaloMs = anterior == null
                    ? 0
                    : position.timestamp.difference(anterior).inMilliseconds;
                if (!_modalidade.pontuaCorrida && anterior != null) {
                  if (intervaloMs <= 0) return;
                  if (intervaloMs > 20000) {
                    _ultimoPonto = null;
                    _ultimoGpsConfiavel = null;
                  }
                }

                if (_ultimoPonto != null && _ultimoFix != null) {
                  final dt =
                      position.timestamp
                          .difference(_ultimoFix!)
                          .inMilliseconds /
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
                  final valido = _modalidade.pontuaCorrida
                      ? _antiCheat.segmento(
                          meters,
                          dt,
                          veiculo: _veiculo && fresh,
                        )
                      : dt > 0 &&
                            meters / dt <= (_modalidade.usaVelocidade ? 45 : 5);
                  if (!valido) {
                    _publicarAcompanhamento();
                    return;
                  }
                }
                if (_ultimoGpsConfiavel != null &&
                    !_filtroGps.deslocamento(
                      _ultimoGpsConfiavel!,
                      position,
                      paradoConfirmado:
                          _paradoConfirmado &&
                          _movimentoEm != null &&
                          DateTime.now().difference(_movimentoEm!).inSeconds <=
                              30,
                    )) {
                  _publicarAcompanhamento();
                  return;
                }
                _ultimoGpsConfiavel = position;
                _ultimoFix = position.timestamp;
                setState(() {
                  if (_ultimoPonto != null) {
                    double distanciaMetros = Geolocator.distanceBetween(
                      _ultimoPonto!.latitude,
                      _ultimoPonto!.longitude,
                      novoPonto.latitude,
                      novoPonto.longitude,
                    );
                    if (_modalidade.usaVelocidade) {
                      _tempoPedalMs += intervaloMs;
                    }
                    _parciais.registrar(
                      distanciaMetros,
                      _tempoParciaisMs,
                      position.altitudeAccuracy > 0 ? position.altitude : null,
                    );
                    _distanciaKm += distanciaMetros / 1000;
                  }
                  final inicioTrecho = _ultimoPonto == null;
                  if (inicioTrecho) {
                    _parciais.referencia(
                      position.altitudeAccuracy > 0 ? position.altitude : null,
                    );
                  }
                  final fix = inicioTrecho && _rotaPontos.isNotEmpty
                      ? InicioTrecho(novoPonto.latitude, novoPonto.longitude)
                      : novoPonto;
                  _rotaPontos.add(fix);
                  if (!_modalidade.usaVelocidade) {
                    _horariosGps[fix] =
                        position.timestamp.millisecondsSinceEpoch;
                  }
                  _posicaoAtual = novoPonto;
                  _ultimoPonto = novoPonto;
                });
                _coach?.atualizar(_distanciaKm, _tempoAtivoMs ~/ 1000);
                _checkpoint();
              }
              // Core Location callbacks can arrive while UI timers are suspended.
              _publicarAcompanhamento();
            },
            onError: (Object erro) => _interromperRastreamento(geracao),
            onDone: () => _interromperRastreamento(geracao),
            cancelOnError: true,
          );
    } catch (_) {
      _interromperRastreamento(geracao);
    }
  }

  Future<void> _cancelarRastreamento() async {
    _geracaoRastreamento++;
    final stream = _positionStream;
    _positionStream = null;
    try {
      await stream?.cancel();
    } catch (_) {
      // A atividade pode ser salva ou descartada mesmo sem o GPS.
    }
  }

  void _interromperRastreamento(int geracao) {
    if (!mounted || !_emCorrida || geracao != _geracaoRastreamento) return;
    _encerrandoRastreamento = _cancelarRastreamento();
    setState(() {
      _avisoRastreamento =
          'Sinal GPS interrompido. Verifique a localização e toque em Retomar.';
    });
    if (!_pausado) _pausarCorrida();
  }

  void _pausarCorrida() {
    _coach?.pausar();
    _cronometro.stop();
    _atualizarEnergia();
    _ultimoPonto = null;
    _ultimoGpsConfiavel = null;
    setState(() {
      _segundosTotais = _tempoAtivoMs ~/ 1000;
      _pausado = true;
    });
    _publicarAcompanhamento();
    _checkpoint();
  }

  Future<void> _retomarCorrida() async {
    if (!_pausado || _salvando || _reconectandoGps) return;
    if (_positionStream == null) {
      setState(() => _reconectandoGps = true);
      final geracao = _geracaoRastreamento;
      var disponivel = false;
      try {
        await _encerrandoRastreamento;
        _encerrandoRastreamento = null;
        final ligado = await Geolocator.isLocationServiceEnabled().timeout(
          const Duration(seconds: 5),
        );
        final permissao = await Geolocator.checkPermission().timeout(
          const Duration(seconds: 5),
        );
        disponivel =
            ligado &&
            (permissao == LocationPermission.always ||
                permissao == LocationPermission.whileInUse);
      } catch (_) {
        // Uma falha no serviço de localização mantém a corrida pausada.
      }
      if (!mounted) return;
      setState(() => _reconectandoGps = false);
      if (!_emCorrida ||
          !_pausado ||
          _salvando ||
          geracao != _geracaoRastreamento ||
          ServicoArmazenamento.contaAtual != _contaDaAtividade) {
        return;
      }
      if (!disponivel) {
        setState(
          () => _avisoRastreamento =
              'Ative a localização do aparelho e permita o acesso para retomar.',
        );
        return;
      }
      _ativarRastreamento();
      if (_positionStream == null) return;
    }
    _concluidaEm = null;
    _coach?.retomar();
    if (_guiado?.etapa != null) _anunciarEtapa();
    _cronometro.start();
    _ultimoPonto = null;
    _ultimoFix = null;
    _ultimoGpsConfiavel = null;
    setState(() {
      _pausado = false;
      _avisoRastreamento = null;
    });
    _publicarAcompanhamento();
    _checkpoint();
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
    final motivo = !_modalidade.pontuaCorrida
        ? null
        : _antiCheat.motivo ??
              AntiCheatCorrida.validarMedia(_distanciaKm, _segundosTotais);
    if (motivo != null) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const TextoStrider('Atividade não pontuada'),
          content: Text(motivo),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const TextoStrider('ENTENDI'),
            ),
          ],
        ),
      );
      throw StateError(motivo);
    }

    setState(() => _salvando = true);

    final rotaSerializada = _rotaSerializada();
    final esforcos = _modalidade.usaVelocidade
        ? <EsforcoRp>[]
        : melhoresEsforcos(rotaSerializada);

    atividade = {
      ...atividade,
      if (esforcos.isNotEmpty)
        'best_efforts': [for (final marca in esforcos) marca.toMap()],
      ..._parciais.resumo(_tempoParciaisMs),
      if (_modalidade.usaVelocidade && _tempoPedalMs >= 1000)
        'moving_seconds': (_tempoPedalMs ~/ 1000).clamp(1, _segundosTotais),
      if (double.tryParse(_kcalTexto) case final double kcal) 'kcal': kcal,
    };
    final double kmRegistrado = _distanciaKm;
    _guiado?.atualizar(_segundosTotais, kmRegistrado);
    final String tempoFormatado = _formatarTempo(_segundosTotais);
    final String paceFormatado = _calcularPace();

    try {
      await _ultimaGravacao;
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
        treinoGuiado: _guiado?.treino.id,
        etapasGuiadasConcluidas: _guiado?.concluidas,
      );
    } catch (_) {
      if (mounted) setState(() => _salvando = false);
      rethrow;
    }

    if (mounted && ServicoArmazenamento.contaAtual == _contaDaAtividade) {
      final distancia = NumberFormat.decimalPatternDigits(
        locale: IdiomaInterface.de(context).languageCode,
        decimalDigits: 2,
      ).format(kmRegistrado);
      unawaited(
        ServicoPush.notificarAtividadeSalva(
          id: _idCorrida!,
          titulo: mensagemStrider(context, 'Mandou bem!'),
          corpo: mensagemStrider(
            context,
            'Atividade salva · {distance} km · {time}',
            {'distance': distancia, 'time': tempoFormatado},
          ),
        ),
      );
    }

    _coach?.finalizar(kmRegistrado, _segundosTotais);
    // Primeiro garante a gravação local; a rede nunca é requisito para salvar.
    await _cancelarRastreamento();
    await AcompanhamentoCorrida.encerrar();
    _timer?.cancel();
    unawaited(_observarClima('end'));

    if (!mounted) return;
    setState(() => _emCorrida = false);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    Navigator.pop(context);
    Navigator.pop(context, {
      'idCorrida': _idCorrida,
      'atividadeEditada': true,
      if (_guiado != null) ...{
        'training_id': _guiado!.treino.id,
        'training_steps': _guiado!.concluidas,
        'training_seconds': _segundosTotais,
      },
      'resumo': {
        'distanciaKm': kmRegistrado,
        'segundosTotais': _segundosTotais,
        'atividade': atividade,
        'rota': rotaSerializada,
      },
      'km': kmRegistrado,
      'duracao': tempoFormatado,
      'kcal': _kcalTexto,
      'pace': paceFormatado,
    });
  }

  Future<void> _limparTreinoLocal() async {
    setState(() => _salvando = true);
    try {
      await _ultimaGravacao;
      await ServicoArmazenamento.descartarTreinoEmAndamento(
        _contaDaAtividade,
        _idCorrida!,
      );
    } catch (_) {
      if (mounted) setState(() => _salvando = false);
      rethrow;
    }
  }

  Future<void> _descartarAtividade() async {
    if (_salvando) return;
    await _limparTreinoLocal();
    if (!mounted) return;
    _coach?.cancelar();
    _cronometro.stop();
    _timer?.cancel();
    await _cancelarRastreamento();
    await AcompanhamentoCorrida.encerrar();
    if (!mounted) return;
    setState(() => _emCorrida = false);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    Navigator.pop(context, true);
    Navigator.pop(context);
  }

  Future<void> _finalizarCorrida() async {
    if (!_pausado || _salvando || ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    _concluidaEm ??= DateTime.now();
    _checkpoint();
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CelebracaoConclusaoAtividade(
          resumo: TelaSalvarAtividade(
            descartar: _descartarAtividade,
            modalidade: _modalidade,
            segundosMovimento: _tempoPedalMs ~/ 1000,
            rota: _rotaSerializada(),
            km: _distanciaKm,
            segundos: _segundosTotais,
            salvar: (details) async {
              await _salvarTreinoESair(details);
            },
          ),
        ),
      ),
    );
    if (mounted && _emCorrida && result != true) {
      _concluidaEm = null;
      _checkpoint();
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
    if (_modalidade.usaVelocidade) {
      return _modalidade.ritmoOuVelocidade(_distanciaKm, _tempoPedalMs / 1000);
    }
    if (_distanciaKm <= 0.001 || _segundosTotais == 0) return '--:--/km';
    final paceSegundos = (_segundosTotais / _distanciaKm).round();
    int min = paceSegundos ~/ 60;
    int seg = paceSegundos % 60;
    return "$min'${seg.toString().padLeft(2, '0')}\"/km";
  }

  @override
  Widget build(BuildContext context) {
    final metricas = MetricasCorrida(
      distancia: _distanciaKm.toStringAsFixed(2),
      tempo: _formatarTempo(_segundosTotais),
      ritmo: _calcularPace(),
      kcal: _kcalTexto,
      tempoMovimento: _modalidade.usaVelocidade
          ? _formatarTempo(_tempoPedalMs ~/ 1000)
          : null,
      ampliadas: _metricasAmpliadas,
      compactas: !_metricasAmpliadas,
      pausada: _pausado,
      titulo: _pausado
          ? '${_modalidade.nome} pausad${_modalidade.usaVelocidade ? 'o' : 'a'}'
          : _modalidade.nome,
      icone: _modalidade.icone,
      rotuloRitmo: _modalidade.usaVelocidade ? 'Velocidade média' : 'Ritmo',
      onAlternar: () =>
          setState(() => _metricasAmpliadas = !_metricasAmpliadas),
    );
    return PopScope(
      canPop: !_emCorrida,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _salvando) return;
        await _confirmarSaida();
      },
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    child: Column(children: _cabecalhoGps()),
                  ),
                ),
                Expanded(
                  child: _metricasAmpliadas
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: metricas,
                        )
                      : MapaCorridaMapbox(
                          ornamentsAtBottom: true,
                          posicaoConfirmada: _gpsPronto,
                          gpsInterrompido: _avisoRastreamento != null,
                          posicao: _posicaoAtual,
                          rota: List.unmodifiable(_rotaPontos),
                        ),
                ),
                Material(
                  color: const Color(0xFF101010),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!_metricasAmpliadas) ...[
                            metricas,
                            const SizedBox(height: 12),
                          ],
                          _acoesCorrida(),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Positioned.fill(
              child: CelebracaoQuilometros(
                corridaId: _emCorrida ? _idCorrida : null,
                distanciaKm: _distanciaKm,
                segundos: _segundosTotais,
                recuperado: _kmVisualRecuperado,
                ativa: _emCorrida && !_pausado && !_salvando,
                telaVisivel: ModalRoute.isCurrentOf(context) ?? true,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _cabecalhoGps() => [
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: _confirmarSaida,
        ),
        const Flexible(
          child: Text(
            'STRIDER LIVE GPS',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
        ),
        if (_modalidade.pontuaCorrida) const BotaoCoachVoz(),
        IconButton(
          tooltip: mensagemStrider(context, 'Acompanhamento'),
          onPressed: () => _emCorrida
              ? _avisos.currentState?.configurar()
              : _avisos.currentState?.preparar(),
          icon: const Icon(Icons.tune, color: Colors.white70),
        ),
      ],
    ),
    const SizedBox(height: 12),
    AvisosCorrida(
      key: _avisos,
      usarPainel: true,
      onLocalizacao: (ready) {
        if (!mounted) return;
        if (!ready) {
          _consultaGps++;
          setState(() {
            _gpsPronto = false;
            _buscandoGps = false;
            _erroGps = null;
          });
        } else if (!_emCorrida) {
          _verificarPermissoesGPS();
        }
      },
    ),
    if (_erroCheckpoint != null)
      Text(_erroCheckpoint!, style: const TextStyle(color: Colors.white)),
    if (_avisoRastreamento case final aviso?)
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextoStrider(
          aviso,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.amberAccent),
        ),
      )
    else if (_treinoRecuperado && _pausado)
      const TextoStrider(
        'Treino recuperado deste aparelho. Retome ou finalize.',
      ),
    if (_buscandoGps)
      const TextoStrider(
        'Buscando posição pelo GPS…',
        style: TextStyle(color: Colors.white70),
      ),
    if (_erroGps != null)
      TextButton(
        onPressed: _verificarPermissoesGPS,
        child: Text('$_erroGps Tentar novamente.'),
      ),
    if (!_emCorrida &&
        _modalidade.pontuaCorrida &&
        _plano.pro &&
        _plano.limiteBoost > 0) ...[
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
      const TextoStrider(
        'O bônus é confirmado ao sincronizar o treino.',
        style: TextStyle(color: Colors.white54, fontSize: 10),
      ),
    ],
    if (!_emCorrida &&
        _modalidade.pontuaCorrida &&
        _plano.id == 'pro2' &&
        _plano.limiteBoost > 0)
      const Text(
        'Pro 2 · ATIVE UMA FICHA PARA RECEBER 2x',
        style: TextStyle(
          color: Color(0xFFE4E4E4),
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    if ((_guiado?.treino ?? widget.treino) case final TreinoPlanilha plano)
      Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF181818),
          border: Border.all(color: const Color(0xFF464646)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(Icons.timer_outlined, color: Color(0xFFEFEFEF)),
            const SizedBox(width: 8),
            Expanded(
              child: TextoStrider(
                _guiado == null
                    ? plano.tipo
                    : _guiado!.etapa?.nome ?? 'Etapas concluídas',
              ),
            ),
            if (_guiado case final guia?)
              Text(
                guia.etapa == null
                    ? '✓'
                    : '${guia.concluidas + 1}/${plano.etapas.length} · ${_restantePlanilha(guia)}',
              ),
          ],
        ),
      ),
  ];

  Widget _acoesCorrida() {
    if (!_emCorrida) {
      return _acaoCorrida(
        _modalidade.iniciar,
        onPressed: !_buscandoGps && !_preparandoCorrida && !_carregandoTreino
            ? _prepararCorrida
            : null,
      );
    }
    if (!_pausado) {
      return _acaoCorrida(
        'Pausar',
        icone: Icons.pause_rounded,
        onPressed: _pausarCorrida,
      );
    }
    return Row(
      children: [
        Expanded(
          child: _acaoCorrida(
            'Retomar',
            icone: Icons.play_arrow,
            onPressed: _reconectandoGps ? null : _retomarCorrida,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _acaoCorrida(
            'Encerrar',
            icone: Icons.outlined_flag,
            primaria: false,
            onPressed: _reconectandoGps ? null : _finalizarCorrida,
          ),
        ),
      ],
    );
  }

  Widget _acaoCorrida(
    String rotulo, {
    required VoidCallback? onPressed,
    IconData? icone,
    bool primaria = true,
  }) {
    final conteudo = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icone != null) ...[
            Icon(icone, size: 22),
            const SizedBox(width: 6),
          ],
          TextoStrider(rotulo),
        ],
      ),
    );
    const tamanho = Size(0, 56);
    const padding = EdgeInsets.symmetric(horizontal: 10, vertical: 12);
    const texto = TextStyle(fontWeight: FontWeight.w800, fontSize: 16);
    if (!primaria) {
      return OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: tamanho,
          padding: padding,
          foregroundColor: Colors.white,
          textStyle: texto,
        ),
        child: conteudo,
      );
    }
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: tamanho,
        padding: padding,
        backgroundColor: verdeStrider,
        foregroundColor: Colors.black,
        textStyle: texto,
      ),
      child: conteudo,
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
        title: const TextoStrider('Descartar treino?'),
        content: const TextoStrider(
          'O treino em andamento ainda não foi salvo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const TextoStrider('CONTINUAR'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const TextoStrider('DESCARTAR'),
          ),
        ],
      ),
    );
    if (descartar != true || !mounted) return;
    try {
      await _limparTreinoLocal();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: TextoStrider(
              'Não foi possível descartar o treino. Tente novamente.',
            ),
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() => _emCorrida = false);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.pop(context);
  }
}

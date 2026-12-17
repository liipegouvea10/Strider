import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'servico_armazenamento.dart';

Uint8List prepararFoto(Map<String, dynamic> args) {
  final original = img.decodeImage(args['bytes'] as Uint8List);
  if (original == null) {
    throw const FormatException('Formato de imagem não suportado.');
  }
  var foto = img.bakeOrientation(original);
  if (args['circle'] == true) {
    final lado = foto.width < foto.height ? foto.width : foto.height;
    foto = img.copyCrop(
      foto,
      x: (foto.width - lado) ~/ 2,
      y: (foto.height - lado) ~/ 2,
      width: lado,
      height: lado,
    );
    foto = img
        .copyResize(foto, width: 512, height: 512)
        .convert(numChannels: 4);
    for (var y = 0; y < 512; y++) {
      for (var x = 0; x < 512; x++) {
        if ((x - 255.5) * (x - 255.5) + (y - 255.5) * (y - 255.5) >
            255.5 * 255.5) {
          foto.setPixelRgba(x, y, 0, 0, 0, 0);
        }
      }
    }
  } else {
    foto = img.copyResize(
      foto,
      width: foto.width >= foto.height ? 1024 : null,
      height: foto.height > foto.width ? 1024 : null,
    );
  }
  foto.exif = img.ExifData();
  foto.textData?.clear();
  return Uint8List.fromList(img.encodePng(foto));
}

class ServicoSocial {
  static final instance = ServicoSocial();
  SupabaseClient get client => Supabase.instance.client;
  String? get uid => client.auth.currentUser?.id;
  final _urls = <String, (String, DateTime)>{};
  DateTime agora = DateTime.now();
  Future<Map<String, dynamic>> hub() async => Map<String, dynamic>.from(
    await client.rpc('strider_hub').timeout(const Duration(seconds: 20)) as Map,
  );
  Future<List<Map<String, dynamic>>> lista(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async =>
      (await client.rpc(fn, params: params).timeout(const Duration(seconds: 20))
              as List)
          .map((v) => Map<String, dynamic>.from(v as Map))
          .toList();
  Future<dynamic> comando(String fn, Map<String, dynamic> params) async {
    if (uid == null) throw StateError('Entre na sua conta para continuar.');
    final conta = uid;
    await ServicoArmazenamento.sincronizar();
    if (uid != conta) throw StateError('Sua sessão mudou. Entre novamente.');
    final r = await client
        .rpc(
          'strider_secure_action',
          params: {
            'p_expected_user': conta,
            'p_action': fn,
            'p_params': params,
          },
        )
        .timeout(const Duration(seconds: 30));
    if (uid != conta) throw StateError('Sua sessão mudou. Entre novamente.');
    await ServicoArmazenamento.sincronizar();
    return r;
  }

  Future<Map<String, dynamic>> capacidadeClan(String id) async {
    final conta = uid;
    if (conta == null) throw StateError('Entre na sua conta para continuar.');
    final result = await client
        .rpc('strider_clan_capacity', params: {'p_clan': id})
        .timeout(const Duration(seconds: 20));
    if (uid != conta) throw StateError('Sua sessão mudou. Entre novamente.');
    return Map<String, dynamic>.from(result as Map);
  }

  Future<String?> escolherFoto(
    String kind, {
    bool camera = false,
    Future<Uint8List?> Function(Uint8List bytes)? ajustar,
  }) async {
    final owner = uid;
    if (owner == null) {
      throw StateError('Entre na sua conta para enviar fotos.');
    }
    final file = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
      requestFullMetadata: false,
    );
    if (file == null) return null;
    var bytes = await file.readAsBytes();
    if (ajustar != null) {
      final ajustada = await ajustar(bytes);
      if (ajustada == null) return null;
      bytes = ajustada;
    }
    final data = await compute(prepararFoto, {
      'bytes': bytes,
      'circle': kind == 'avatar' || kind == 'clan',
    });
    if (data.length > 5242880) {
      throw StateError('Escolha uma foto menor que 5 MB.');
    }
    if (uid != owner) {
      throw StateError('Sua sessão mudou. Selecione a foto novamente.');
    }
    await client.rpc('strider_ensure_profile');
    final path = '$owner/${const Uuid().v4()}.png';
    await client.storage
        .from('strider-media')
        .uploadBinary(
          path,
          data,
          fileOptions: const FileOptions(contentType: 'image/png'),
        )
        .timeout(const Duration(seconds: 40));
    if (uid != owner) throw StateError('Sua sessão mudou.');
    await client.rpc(
      'strider_register_media',
      params: {'p_path': path, 'p_kind': kind},
    );
    return path;
  }

  Future<String> url(String path, {DateTime? expiresAt}) async {
    final atual = DateTime.now();
    final cached = _urls[path];
    if (cached != null && cached.$2.isAfter(atual)) return cached.$1;
    var ttl = 60;
    if (expiresAt != null) {
      final restante = expiresAt.difference(atual).inSeconds;
      if (restante <= 0) throw StateError('Story expirado.');
      ttl = restante < 60 ? restante : 60;
    }
    final value = await client.storage
        .from('strider-media')
        .createSignedUrl(path, ttl);
    _urls[path] = (
      value,
      atual.add(Duration(seconds: ttl > 10 ? ttl - 5 : ttl)),
    );
    return value;
  }

  static String erro(Object e) {
    final s = e.toString();
    if (s.contains('Clan member required')) {
      return 'Apenas integrantes ativos podem acessar o chat e a central deste clã.';
    }
    if (s.contains('Message rate limit')) {
      return 'Você enviou muitas mensagens. Aguarde um minuto para continuar.';
    }
    if (s.contains('Invalid message')) {
      return 'Escreva uma mensagem de até 2.000 caracteres.';
    }
    if (s.contains('photo_access_denied') ||
        s.contains('camera_access_denied') ||
        s.contains('camera_access_restricted')) {
      return 'Autorize o acesso à foto ou à câmera nas configurações do aparelho para continuar.';
    }
    if (e is FormatException) {
      return 'Não foi possível ler a imagem. Tente uma foto JPEG ou PNG.';
    }
    if (s.contains('Only friendly duels')) {
      return 'Os duelos agora são amistosos, sem apostas. Atualize a Arena e tente novamente.';
    }
    if (s.contains('Insufficient coins')) {
      return 'Saldo de moedas insuficiente.';
    }
    if (s.contains('Pending duel invitations limit reached')) {
      return 'Você tem muitos convites em aberto. Aguarde uma resposta ou cancele um convite.';
    }
    if (s.contains('Weekly duel quota reached')) {
      return 'A cota semanal de duelos de um dos participantes foi atingida.';
    }
    if (s.contains('Duel plan limit reached')) {
      return 'Você atingiu o limite de duelos simultâneos do seu plano. Encerre um duelo ou conheça os planos PRO.';
    }
    if (s.contains('Subscription required')) {
      return 'Esta moldura exige uma assinatura PRO ativa.';
    }
    if (s.contains('already taken')) {
      return 'Este desafio já foi aceito ou encerrado. Atualize a Arena.';
    }
    if (s.contains('Clan approval required')) {
      return 'Solicite entrada e aguarde a aprovação do líder.';
    }
    if (s.contains('Already clan member')) {
      return 'Este corredor já faz parte do clã.';
    }
    if (s.contains('Connection required')) {
      return 'Siga este corredor para enviar um convite.';
    }
    if (s.contains('Clan full')) {
      return 'Grupo fechado — limite máximo de 20 participantes atingido (sem vagas disponíveis).';
    }
    if (s.contains('Maximum three')) return 'O clã já tem três co-gestores.';
    if (s.contains('share members')) {
      return 'Os clãs têm membros em comum e não podem se enfrentar.';
    }
    if (s.contains('Clan successor required') ||
        s.contains('Invalid clan successor')) {
      return 'Escolha um integrante atual do clã para assumir a liderança.';
    }
    if (s.contains('Clan leadership changed')) {
      return 'A liderança mudou. Confira os membros e tente novamente.';
    }
    if (s.contains('Manager required') || s.contains('Owner required')) {
      return 'Seu cargo não permite esta ação.';
    }
    if (s.contains('own duel')) {
      return 'Você não pode aceitar seu próprio desafio.';
    }
    if (e is StateError) return e.message.toString();
    return 'Não foi possível concluir. Verifique sua conexão e tente novamente.';
  }
}

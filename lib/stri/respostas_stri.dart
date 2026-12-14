import '../modelos/progressao_corrida.dart';
import 'guia_strider.dart';

String normalizarStri(String entrada) {
  final texto = entrada.toLowerCase();
  const grupos = {
    'a': 'áàâãä',
    'e': 'éèêë',
    'i': 'íìîï',
    'o': 'óòôõö',
    'u': 'úùûü',
    'c': 'ç',
    'n': 'ñ',
  };
  return texto
      .split('')
      .map((letra) {
        for (final grupo in grupos.entries) {
          if (grupo.value.contains(letra)) return grupo.key;
        }
        return letra;
      })
      .join()
      .replaceAll(RegExp(r'[\u0300-\u036f\u200b-\u200f\ufeff]'), '')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();
}

final _ofensasStri = [
  RegExp(r'\b(?:f d p|v s f|p n c|i d i o t a|i m b e c i l)\b'),
  RegExp(
    r'\b(?:imbecil|idiota|otario|retardado|arrombado|desgracado|babaca|verme|buceta|porra|caralho|merda|puta|foda[ -]?se|fdp|vsf|pnc)\b',
  ),
  RegExp(
    r'\b(?:vai (?:se foder|tomar no cu|a merda)|filh[oa] d[ae] puta|seu lixo|sua lixo|cala a boca)\b',
  ),
];
final _ataqueDireto = RegExp(
  r'\b(?:(?:voce e|seu|sua) (?:um |uma )?(?:idiota|imbecil|lixo|otario|fdp)|vai (?:se foder|tomar no cu)|cala a boca)\b',
);
final _ameacasStri = RegExp(
  r'\b(?:(?:eu )?(?:vou|quero) (?:te (?:matar|espancar|machucar)|(?:matar|espancar|machucar) (?:voce|ele|ela)|acabar com voce)|voce merece morrer|se mate|mata (?:ele|ela)|morre logo)\b',
);
final _relatoStri = RegExp(
  r'\b(?:me (?:xingaram|xingou|ofenderam|ofendeu|ameacaram|ameacou)|recebi (?:uma )?(?:ameaca|ofensa)|sofri (?:ameaca|assedio)|fui (?:xingad[oa]|ameacad[oa]|ofendid[oa])|(?:denunciar|denuncia|reportar) (?:uma )?(?:ameaca|ofensa|xingamento|assedio))\b',
);

String _moderavel(String texto) => normalizarStri(
  texto
      .replaceAll('0', 'o')
      .replaceAll('3', 'e')
      .replaceAll('4', 'a')
      .replaceAll('1', 'i')
      .replaceAll('5', 's')
      .replaceAll('@', 'a')
      .replaceAll(r'$', 's'),
);

bool mensagemBloqueadaStri(String texto) {
  final limpa = _moderavel(texto);
  if (limpa.isEmpty) return false;
  // Uma pessoa pode citar o ataque recebido ao pedir ajuda para denunciá-lo.
  final relato = _relatoStri.hasMatch(limpa);
  final foraDaCitacao = relato
      ? _moderavel(texto.replaceAll(RegExp(r'["“][^"”]*["”]'), ' '))
      : limpa;
  if (_ameacasStri.hasMatch(foraDaCitacao)) return true;
  if (relato) {
    return _ataqueDireto.hasMatch(foraDaCitacao);
  }
  final disfarces = limpa.replaceAllMapped(
    RegExp(r'\b(?:[a-z] ){2,}[a-z]\b'),
    (m) => m[0]!.replaceAll(' ', ''),
  );
  return _ofensasStri.any(
    (filtro) => filtro.hasMatch(limpa) || filtro.hasMatch(disfarces),
  );
}

class ContextoStri {
  const ContextoStri({this.progressao, this.treino, this.sincronizacao});
  final ProgressaoCorrida? progressao;
  final String? treino, sincronizacao;
}

class RespostaStri {
  const RespostaStri(
    this.texto, {
    this.topicos = const [],
    this.bloqueada = false,
  });
  final String texto;
  final List<TopicoStri> topicos;
  final bool bloqueada;
}

String _numero(double valor) => valor.toStringAsFixed(1).replaceAll('.', ',');

bool _tem(String texto, String padrao) => RegExp(padrao).hasMatch(texto);

RespostaStri responderStri(
  String entrada,
  ContextoStri contexto, {
  DestinoStri? anterior,
}) {
  if (mensagemBloqueadaStri(entrada)) {
    return const RespostaStri(
      'Posso ajudar com o Strider. Reformule a mensagem sem ofensas ou ameaças.',
      bloqueada: true,
    );
  }
  final pergunta = normalizarStri(entrada);
  if (pergunta.isEmpty) {
    return const RespostaStri('Escreva uma pergunta sobre o Strider.');
  }
  TopicoStri para(DestinoStri destino) =>
      guiaStrider.firstWhere((t) => t.destino == destino);
  RespostaStri ajuda(TopicoStri topico, [String? texto]) =>
      RespostaStri(texto ?? topico.passos.join('\n\n'), topicos: [topico]);

  if (_relatoStri.hasMatch(pergunta) ||
      _tem(pergunta, r'\b(?:denunciar|denuncia|reportar)\b')) {
    return ajuda(
      guiaStrider.firstWhere((t) => t.titulo == 'Denunciar ou bloquear'),
    );
  }
  if (_tem(
    pergunta,
    r'\b(?:treino de hoje|proximo treino|meu treino|qual treino)\b',
  )) {
    return ajuda(
      para(DestinoStri.proximoTreino),
      contexto.treino ??
          'Não encontrei um próximo treino carregado agora. Abra Planilhas Strider para conferir sua agenda ou montar um plano.',
    );
  }
  if (_tem(
        pergunta,
        r'\b(?:sincronizou|sincronizacao|sincronizar|salvou|sumiu|nao apareceu)\b',
      ) &&
      _tem(pergunta, r'\b(?:corrida|atividade|dados|gps)\b')) {
    return ajuda(para(DestinoStri.atividades), contexto.sincronizacao);
  }
  if (_tem(pergunta, r'\b(?:patente|prestigio|nivel)\b') &&
      _tem(
        pergunta,
        r'\b(?:proxima|proximo|minha|meu|atual|quanto|falta|subir)\b',
      )) {
    final p = contexto.progressao;
    if (p != null) {
      final falta = p.proximoMarco - p.kmJornada;
      return ajuda(
        para(DestinoStri.patentes),
        falta <= 0
            ? 'Sua patente é ${p.patente}. Você chegou à patente máxima desta jornada.'
            : 'Sua patente é ${p.patente}. Faltam ${_numero(falta)} km da sua jornada para chegar a ${p.proximaPatente}.',
      );
    }
  }
  if (_tem(
    pergunta,
    r'^(oi|ola|e ai|bom dia|boa tarde|boa noite|obrigado|obrigada|valeu)$',
  )) {
    return const RespostaStri(
      'Oi! Posso explicar como usar o Strider e abrir a tela certa. Sobre o que você quer saber?',
    );
  }

  final consultados = _classificar(pergunta);
  if (consultados.isNotEmpty) {
    if (consultados.length > 1) {
      return RespostaStri(
        'Encontrei estes assuntos. Qual você quer abrir?',
        topicos: consultados,
      );
    }
    return ajuda(consultados.single);
  }
  if (anterior != null &&
      _tem(
        pergunta,
        r'^(?:e agora|e depois|como faco|onde fica|como funciona)(?: isso)?$',
      )) {
    final topico = guiaStrider.where((t) => t.destino == anterior).firstOrNull;
    if (topico != null) return ajuda(topico);
  }
  return const RespostaStri(
    'Ainda não encontrei esse assunto. Tente incluir o nome da tela ou procure no Manual do Strider.',
  );
}

final _conectivos = {
  'a',
  'o',
  'as',
  'os',
  'me',
  'meu',
  'minha',
  'como',
  'de',
  'da',
  'do',
  'dos',
  'das',
  'em',
  'um',
  'uma',
  'e',
  'para',
  'pra',
  'qual',
  'quais',
  'eu',
  'ao',
  'que',
  'na',
  'no',
  'ver',
  'vou',
  'quero',
  'abrir',
  'esta',
  'vai',
  'tem',
  'app',
  'strider',
};

List<TopicoStri> _classificar(String pergunta) {
  final termos = pergunta
      .split(' ')
      .where((t) => t.length > 1 && !_conectivos.contains(t))
      .toSet();
  if (termos.isEmpty) return [];
  final notas = [
    for (final topico in guiaStrider)
      (topico: topico, pontos: _pontuar(topico, pergunta, termos)),
  ]..sort((a, b) => b.pontos.compareTo(a.pontos));
  final melhor = notas.first.pontos;
  if (melhor < 2) return [];
  return notas
      .where((e) => e.pontos == melhor)
      .take(3)
      .map((e) => e.topico)
      .toList();
}

final _indiceStri = {
  for (final t in guiaStrider)
    t: (titulo: normalizarStri(t.titulo), busca: normalizarStri(t.busca)),
};

int _pontuar(TopicoStri topico, String pergunta, Set<String> termos) {
  final registro = _indiceStri[topico]!;
  final titulo = registro.titulo.split(' ').toSet();
  final busca = registro.busca.split(' ').toSet();
  return (pergunta.contains(registro.titulo) ? 12 : 0) +
      termos.fold(
        0,
        (p, termo) =>
            p +
            (titulo.contains(termo)
                ? 4
                : busca.contains(termo)
                ? 2
                : 0),
      );
}

List<TopicoStri> pesquisarManualStri(String texto) {
  final busca = normalizarStri(texto);
  if (busca.isEmpty) return guiaStrider;
  final termos = busca
      .split(' ')
      .where((t) => !_conectivos.contains(t))
      .toList();
  if (termos.isEmpty) return guiaStrider;
  return guiaStrider.where((t) {
    final reg = _indiceStri[t]!;
    final tag = '${reg.titulo} ${reg.busca} ${normalizarStri(t.grupo)}';
    return termos.every(tag.contains);
  }).toList();
}

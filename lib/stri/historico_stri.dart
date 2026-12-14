import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'guia_strider.dart';
import 'respostas_stri.dart';

typedef MensagemStri = ({String? pergunta, RespostaStri resposta});

class HistoricoStri {
  HistoricoStri(String conta) : _chave = 'stri_historico_v1_$conta';

  static const limite = 25;
  final String _chave;

  Future<List<MensagemStri>> carregar() async {
    final prefs = await SharedPreferences.getInstance();
    final bruto = prefs.getString(_chave);
    if (bruto == null) return [];
    try {
      final dados = jsonDecode(bruto);
      if (dados is! List) return [];
      return [
        for (final item in dados.reversed.take(limite).toList().reversed)
          if (item case {
            'resposta': final String texto,
            'bloqueada': final bool bloqueada,
            'topicos': final List topicos,
          })
            (
              pergunta: !bloqueada && item['pergunta'] is String
                  ? item['pergunta'] as String
                  : null,
              resposta: RespostaStri(
                texto,
                bloqueada: bloqueada,
                topicos: [
                  for (final titulo in topicos)
                    if (guiaStrider.where((t) => t.titulo == titulo).firstOrNull
                        case final topico?)
                      topico,
                ],
              ),
            ),
      ];
    } on FormatException {
      return [];
    }
  }

  Future<void> salvar(List<MensagemStri> conversa) async {
    final conteudo = jsonEncode([
      for (final mensagem in conversa)
        {
          'pergunta': mensagem.resposta.bloqueada ? null : mensagem.pergunta,
          'resposta': mensagem.resposta.texto,
          'bloqueada': mensagem.resposta.bloqueada,
          'topicos': mensagem.resposta.topicos.map((t) => t.titulo).toList(),
        },
    ]);
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_chave, conteudo)) {
      throw StateError('Não foi possível salvar a conversa.');
    }
  }

  Future<void> apagar() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove(_chave)) {
      throw StateError('Não foi possível apagar a conversa.');
    }
  }
}

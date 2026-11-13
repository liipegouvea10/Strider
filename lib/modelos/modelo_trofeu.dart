import 'package:flutter/material.dart';

enum RaridadeTrofeu { comum, incomum, raro, epico, lendario }

class Trofeu {
  final String id;
  final String titulo;
  final String descricao;
  final String iconeEmoji;
  final String categoria; // Distancia, Corridas, Velocidade, Duelos, Moedas
  final RaridadeTrofeu raridade;
  final bool desbloqueado;

  const Trofeu({
    required this.id,
    required this.titulo,
    required this.descricao,
    required this.iconeEmoji,
    required this.categoria,
    required this.raridade,
    this.desbloqueado = false,
  });

  String get nomeRaridade {
    switch (raridade) {
      case RaridadeTrofeu.comum:
        return 'COMUM';
      case RaridadeTrofeu.incomum:
        return 'INCOMUM';
      case RaridadeTrofeu.raro:
        return 'RARO';
      case RaridadeTrofeu.epico:
        return 'ÉPICO';
      case RaridadeTrofeu.lendario:
        return 'LENDÁRIO';
    }
  }

  Color get corRaridade {
    switch (raridade) {
      case RaridadeTrofeu.comum:
        return Colors.white54;
      case RaridadeTrofeu.incomum:
        return const Color(0xFF19A94D);
      case RaridadeTrofeu.raro:
        return const Color(0xFF3B82F6);
      case RaridadeTrofeu.epico:
        return const Color(0xFFA855F7);
      case RaridadeTrofeu.lendario:
        return const Color(0xFFF59E0B);
    }
  }
}

class BancoDeTrofeus {
  static List<Trofeu> obterTodos({
    required double maiorCorridaKm,
    required double kmTotal,
    required int totalCorridas,
    required double melhorPaceMinKm,
    required int duelosParticipados,
    required int duelosVencidos,
    required int moedasAcumuladas,
  }) {
    return [
      // ================= DISTÂNCIA (11) =================
      Trofeu(
        id: 'd1',
        titulo: 'Primeira Passada',
        descricao: 'Complete sua primeira corrida',
        iconeEmoji: '👟',
        categoria: 'Distância',
        raridade: RaridadeTrofeu.comum,
        desbloqueado: totalCorridas >= 1,
      ),
      Trofeu(
        id: 'd2',
        titulo: 'Corredor 5K',
        descricao: 'Corra 5 km em uma única corrida',
        iconeEmoji: '🏃',
        categoria: 'Distância',
        raridade: RaridadeTrofeu.comum,
        desbloqueado: maiorCorridaKm >= 5,
      ),
      Trofeu(
        id: 'd3',
        titulo: 'Corredor 10K',
        descricao: 'Corra 10 km em uma única corrida',
        iconeEmoji: '🏅',
        categoria: 'Distância',
        raridade: RaridadeTrofeu.incomum,
        desbloqueado: maiorCorridaKm >= 10,
      ),
      Trofeu(
        id: 'd4',
        titulo: 'Meio Maratonista',
        descricao: 'Corra 21 km em uma única corrida',
        iconeEmoji: '🥈',
        categoria: 'Distância',
        raridade: RaridadeTrofeu.raro,
        desbloqueado: maiorCorridaKm >= 21,
      ),
      Trofeu(
        id: 'd5',
        titulo: 'Maratonista',
        descricao: 'Corra 42 km em uma única corrida',
        iconeEmoji: '🥇',
        categoria: 'Distância',
        raridade: RaridadeTrofeu.epico,
        desbloqueado: maiorCorridaKm >= 42,
      ),
      Trofeu(
        id: 'd6',
        titulo: '10 Km Completados',
        descricao: 'Acumule 10 km no total',
        iconeEmoji: '📍',
        categoria: 'Distância',
        raridade: RaridadeTrofeu.comum,
        desbloqueado: kmTotal >= 10,
      ),
      Trofeu(
        id: 'd7',
        titulo: '50 Km Acumulados',
        descricao: 'Acumule 50 km no total',
        iconeEmoji: '🛣️',
        categoria: 'Distância',
        raridade: RaridadeTrofeu.incomum,
        desbloqueado: kmTotal >= 50,
      ),
      Trofeu(
        id: 'd8',
        titulo: 'Centenário',
        descricao: 'Acumule 100 km no total',
        iconeEmoji: '💯',
        categoria: 'Distância',
        raridade: RaridadeTrofeu.raro,
        desbloqueado: kmTotal >= 100,
      ),
      Trofeu(
        id: 'd9',
        titulo: 'Explorador',
        descricao: 'Acumule 250 km no total',
        iconeEmoji: '🧭',
        categoria: 'Distância',
        raridade: RaridadeTrofeu.epico,
        desbloqueado: kmTotal >= 250,
      ),
      Trofeu(
        id: 'd10',
        titulo: 'Lendário das Pistas',
        descricao: 'Acumule 500 km no total',
        iconeEmoji: '🔥',
        categoria: 'Distância',
        raridade: RaridadeTrofeu.lendario,
        desbloqueado: kmTotal >= 500,
      ),
      Trofeu(
        id: 'd11',
        titulo: 'Milha de Ouro',
        descricao: 'Acumule 1.000 km no total',
        iconeEmoji: '🌟',
        categoria: 'Distância',
        raridade: RaridadeTrofeu.lendario,
        desbloqueado: kmTotal >= 1000,
      ),

      // ================= CORRIDAS (5) =================
      Trofeu(
        id: 'c1',
        titulo: 'Consistente',
        descricao: 'Complete 5 corridas',
        iconeEmoji: '📅',
        categoria: 'Corridas',
        raridade: RaridadeTrofeu.comum,
        desbloqueado: totalCorridas >= 5,
      ),
      Trofeu(
        id: 'c2',
        titulo: 'Dedicado',
        descricao: 'Complete 10 corridas',
        iconeEmoji: '💪',
        categoria: 'Corridas',
        raridade: RaridadeTrofeu.incomum,
        desbloqueado: totalCorridas >= 10,
      ),
      Trofeu(
        id: 'c3',
        titulo: 'Persistente',
        descricao: 'Complete 25 corridas',
        iconeEmoji: '🎯',
        categoria: 'Corridas',
        raridade: RaridadeTrofeu.raro,
        desbloqueado: totalCorridas >= 25,
      ),
      Trofeu(
        id: 'c4',
        titulo: 'Veterano',
        descricao: 'Complete 50 corridas',
        iconeEmoji: '🎖️',
        categoria: 'Corridas',
        raridade: RaridadeTrofeu.raro,
        desbloqueado: totalCorridas >= 50,
      ),
      Trofeu(
        id: 'c5',
        titulo: 'Centurião',
        descricao: 'Complete 100 corridas',
        iconeEmoji: '👑',
        categoria: 'Corridas',
        raridade: RaridadeTrofeu.epico,
        desbloqueado: totalCorridas >= 100,
      ),

      // ================= VELOCIDADE (6) =================
      Trofeu(
        id: 'v1',
        titulo: 'Em Movimento',
        descricao: 'Corra com pace abaixo de 7 min/km',
        iconeEmoji: '🌬️',
        categoria: 'Velocidade',
        raridade: RaridadeTrofeu.comum,
        desbloqueado: melhorPaceMinKm > 0 && melhorPaceMinKm < 7.0,
      ),
      Trofeu(
        id: 'v2',
        titulo: 'Veloz',
        descricao: 'Corra com pace abaixo de 6 min/km',
        iconeEmoji: '⚡',
        categoria: 'Velocidade',
        raridade: RaridadeTrofeu.incomum,
        desbloqueado: melhorPaceMinKm > 0 && melhorPaceMinKm < 6.0,
      ),
      Trofeu(
        id: 'v3',
        titulo: 'Rápido',
        descricao: 'Corra com pace abaixo de 5:30 min/km',
        iconeEmoji: '💨',
        categoria: 'Velocidade',
        raridade: RaridadeTrofeu.incomum,
        desbloqueado: melhorPaceMinKm > 0 && melhorPaceMinKm < 5.5,
      ),
      Trofeu(
        id: 'v4',
        titulo: 'Supersônico',
        descricao: 'Corra com pace abaixo de 5 min/km',
        iconeEmoji: '🚀',
        categoria: 'Velocidade',
        raridade: RaridadeTrofeu.raro,
        desbloqueado: melhorPaceMinKm > 0 && melhorPaceMinKm < 5.0,
      ),
      Trofeu(
        id: 'v5',
        titulo: 'Foguete',
        descricao: 'Corra com pace abaixo de 4:30 min/km',
        iconeEmoji: '🛸',
        categoria: 'Velocidade',
        raridade: RaridadeTrofeu.epico,
        desbloqueado: melhorPaceMinKm > 0 && melhorPaceMinKm < 4.5,
      ),
      Trofeu(
        id: 'v6',
        titulo: 'Elite',
        descricao: 'Corra com pace abaixo de 4 min/km',
        iconeEmoji: '🌪️',
        categoria: 'Velocidade',
        raridade: RaridadeTrofeu.lendario,
        desbloqueado: melhorPaceMinKm > 0 && melhorPaceMinKm < 4.0,
      ),

      // ================= DUELOS (7) =================
      Trofeu(
        id: 'du1',
        titulo: 'Primeiro Duelo',
        descricao: 'Participe do seu primeiro duelo',
        iconeEmoji: '⚔️',
        categoria: 'Duelos',
        raridade: RaridadeTrofeu.comum,
        desbloqueado: duelosParticipados >= 1,
      ),
      Trofeu(
        id: 'du2',
        titulo: 'Primeiro Sangue',
        descricao: 'Vença seu primeiro duelo',
        iconeEmoji: '🗡️',
        categoria: 'Duelos',
        raridade: RaridadeTrofeu.comum,
        desbloqueado: duelosVencidos >= 1,
      ),
      Trofeu(
        id: 'du3',
        titulo: 'Duelista',
        descricao: 'Vença 3 duelos',
        iconeEmoji: '🥊',
        categoria: 'Duelos',
        raridade: RaridadeTrofeu.incomum,
        desbloqueado: duelosVencidos >= 3,
      ),
      Trofeu(
        id: 'du4',
        titulo: 'Gladiador',
        descricao: 'Vença 5 duelos',
        iconeEmoji: '🛡️',
        categoria: 'Duelos',
        raridade: RaridadeTrofeu.raro,
        desbloqueado: duelosVencidos >= 5,
      ),
      Trofeu(
        id: 'du5',
        titulo: 'Campeão',
        descricao: 'Vença 10 duelos',
        iconeEmoji: '🏆',
        categoria: 'Duelos',
        raridade: RaridadeTrofeu.epico,
        desbloqueado: duelosVencidos >= 10,
      ),
      Trofeu(
        id: 'du6',
        titulo: 'Invicto',
        descricao: 'Vença 25 duelos',
        iconeEmoji: '😈',
        categoria: 'Duelos',
        raridade: RaridadeTrofeu.epico,
        desbloqueado: duelosVencidos >= 25,
      ),
      Trofeu(
        id: 'du7',
        titulo: 'Lenda dos Duelos',
        descricao: 'Vença 50 duelos',
        iconeEmoji: '🔱',
        categoria: 'Duelos',
        raridade: RaridadeTrofeu.lendario,
        desbloqueado: duelosVencidos >= 50,
      ),

      // ================= MOEDAS (7) =================
      Trofeu(
        id: 'm1',
        titulo: 'Trocados',
        descricao: 'Acumule 50 moedas',
        iconeEmoji: '🪙',
        categoria: 'Moedas',
        raridade: RaridadeTrofeu.comum,
        desbloqueado: moedasAcumuladas >= 50,
      ),
      Trofeu(
        id: 'm2',
        titulo: 'Primeiras Moedas',
        descricao: 'Acumule 100 moedas',
        iconeEmoji: '💵',
        categoria: 'Moedas',
        raridade: RaridadeTrofeu.comum,
        desbloqueado: moedasAcumuladas >= 100,
      ),
      Trofeu(
        id: 'm3',
        titulo: 'Poupador',
        descricao: 'Acumule 500 moedas',
        iconeEmoji: '💳',
        categoria: 'Moedas',
        raridade: RaridadeTrofeu.incomum,
        desbloqueado: moedasAcumuladas >= 500,
      ),
      Trofeu(
        id: 'm4',
        titulo: 'Rico em Km',
        descricao: 'Acumule 1.000 moedas',
        iconeEmoji: '💰',
        categoria: 'Moedas',
        raridade: RaridadeTrofeu.incomum,
        desbloqueado: moedasAcumuladas >= 1000,
      ),
      Trofeu(
        id: 'm5',
        titulo: 'Investidor',
        descricao: 'Acumule 2.500 moedas',
        iconeEmoji: '📈',
        categoria: 'Moedas',
        raridade: RaridadeTrofeu.raro,
        desbloqueado: moedasAcumuladas >= 2500,
      ),
      Trofeu(
        id: 'm6',
        titulo: 'Tesouro do Corredor',
        descricao: 'Acumule 5.000 moedas',
        iconeEmoji: '💎',
        categoria: 'Moedas',
        raridade: RaridadeTrofeu.epico,
        desbloqueado: moedasAcumuladas >= 5000,
      ),
      Trofeu(
        id: 'm7',
        titulo: 'Milionário das Pistas',
        descricao: 'Acumule 10.000 moedas',
        iconeEmoji: '🤑',
        categoria: 'Moedas',
        raridade: RaridadeTrofeu.lendario,
        desbloqueado: moedasAcumuladas >= 10000,
      ),
    ];
  }
}

import 'package:flutter/material.dart';

class TelaLojaPro extends StatefulWidget {
  final int saldoMoedas;
  final List<String> moldurasCompradas;
  final String molduraEquipada;
  final Function(int) aoGastarMoedas;
  final Function(String, int, bool) aoComprarMoldura;
  final Function(String) aoEquiparMoldura;

  const TelaLojaPro({
    super.key,
    required this.saldoMoedas,
    required this.moldurasCompradas,
    required this.molduraEquipada,
    required this.aoGastarMoedas,
    required this.aoComprarMoldura,
    required this.aoEquiparMoldura,
  });

  @override
  State<TelaLojaPro> createState() => _TelaLojaProState();
}

class _TelaLojaProState extends State<TelaLojaPro> {
  bool _usarDescontoMoedas = false;

  void _confirmarCompraMoldura(String idMoldura, String titulo, int custo) {
    if (widget.saldoMoedas < custo) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Moedas insuficientes! Corra mais para ganhar.'),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C21),
        title: Text('Adquirir $titulo'),
        content: const Text(
          'Deseja equipar esta moldura no seu perfil agora mesmo ou apenas guardar no seu inventário?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () {
              widget.aoComprarMoldura(idMoldura, custo, false);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('$titulo guardada no seu Inventário!')),
              );
            },
            child: const Text(
              'SÓ GUARDAR',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF19A94D),
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              widget.aoComprarMoldura(idMoldura, custo, true);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('$titulo comprada e equipada!'),
                  backgroundColor: const Color(0xFF19A94D),
                ),
              );
            },
            child: const Text(
              'COMPRAR E EQUIPAR',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.local_mall, color: Color(0xFF19A94D), size: 26),
              SizedBox(width: 8),
              Text(
                'Loja Strider & Planos PRO',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Troque suas moedas por descontos reais, molduras e boosters.',
            style: TextStyle(color: Colors.white60, fontSize: 13),
          ),
          const SizedBox(height: 16),

          // Banner de Desconto com Moedas
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF19A94D).withValues(alpha: 0.25),
                  const Color(0xFF1C1C21),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFF19A94D).withValues(alpha: 0.5),
              ),
            ),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: const Color(0xFF19A94D),
              title: const Text(
                'Usar 200 Moedas = R\$ 10 OFF',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text(
                'Abata o valor da sua assinatura PRO usando moedas.',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              value: _usarDescontoMoedas,
              onChanged: (val) {
                if (val && widget.saldoMoedas < 200) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Você precisa de pelo menos 200 moedas!'),
                    ),
                  );
                  return;
                }
                setState(() => _usarDescontoMoedas = val);
              },
            ),
          ),
          const SizedBox(height: 24),

          const Text(
            'ASSINATURAS STRIDER PRO',
            style: TextStyle(
              color: Colors.white54,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),

          // PLANO BÁSICO
          _cardPlanoPro(
            titulo: 'PLANO BÁSICO (ATUAL)',
            precoOriginal: 'Grátis',
            precoComDesconto: 'Grátis',
            corDestaque: Colors.white70,
            beneficios: const [
              'Acesso ao rastreamento GPS e Feed',
              'Participação em Duelos individuais',
              'Ganho de moedas padrão por treino',
            ],
            ehAtual: true,
          ),
          const SizedBox(height: 16),

          // PLANO PRO 1
          _cardPlanoPro(
            titulo: 'STRIDER PRO 1',
            precoOriginal: 'R\$ 39,90',
            precoComDesconto: 'R\$ 29,90',
            corDestaque: const Color(0xFF19A94D),
            beneficios: const [
              'Até 5 duelos simultâneos ativos',
              'Ganho de Moedas Multiplicado (1.5x fixo)',
              'Destaque PRO no Ranking Oficial',
              'Estatísticas avançadas de Pace e Zonas',
            ],
          ),
          const SizedBox(height: 16),

          // PLANO PRO 2
          _cardPlanoPro(
            titulo: 'STRIDER PRO 2 (ELITE)',
            precoOriginal: 'R\$ 79,90',
            precoComDesconto: 'R\$ 69,90',
            corDestaque: Colors.amber,
            beneficios: const [
              'Duelos simultâneos ILIMITADOS (1x1 e Clãs)',
              'Ganho de Moedas Multiplicado (2x fixo)',
              'Coroa Dourada no Ranking Global e PRO',
              '2 Boosters 3x grátis todo mês',
            ],
          ),
          const SizedBox(height: 28),

          const Text(
            'MOLDURAS DE PERFIL',
            style: TextStyle(
              color: Colors.white54,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.82,
            children: [
              _cardMolduraLoja(
                idMoldura: 'Neon',
                emoji: '🟢',
                titulo: 'Aura Neon',
                subtitulo: 'Brilho verde esmeralda',
                custoMoedas: 120,
                corBorda: const Color(0xFF00FF87),
              ),
              _cardMolduraLoja(
                idMoldura: 'Ouro',
                emoji: '👑',
                titulo: 'Ouro Imperial',
                subtitulo: 'Moldura dourada campeã',
                custoMoedas: 250,
                corBorda: Colors.amber,
              ),
              _cardMolduraLoja(
                idMoldura: 'Fogo',
                emoji: '🔥',
                titulo: 'Chama Rubra',
                subtitulo: 'Aura ardente de velocidade',
                custoMoedas: 180,
                corBorda: Colors.deepOrangeAccent,
              ),
              _cardMolduraLoja(
                idMoldura: 'Cyber',
                emoji: '⚡',
                titulo: 'Cyber Azul',
                subtitulo: 'Borda elétrica futurista',
                custoMoedas: 200,
                corBorda: Colors.cyanAccent,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cardPlanoPro({
    required String titulo,
    required String precoOriginal,
    required String precoComDesconto,
    required Color corDestaque,
    required List<String> beneficios,
    bool ehAtual = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C21),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: corDestaque.withValues(alpha: 0.5),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                titulo,
                style: TextStyle(
                  color: corDestaque,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (_usarDescontoMoedas && !ehAtual)
                    Text(
                      precoOriginal,
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 12,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  Text(
                    _usarDescontoMoedas && !ehAtual
                        ? '$precoComDesconto/mês'
                        : (ehAtual ? precoOriginal : '$precoOriginal/mês'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...beneficios.map(
            (b) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(Icons.check_circle, color: corDestaque, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      b,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: ehAtual ? Colors.white12 : corDestaque,
                foregroundColor: ehAtual ? Colors.white70 : Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: ehAtual
                  ? null
                  : () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Assinaturas ainda não disponíveis. Nenhuma moeda foi debitada.',
                          ),
                        ),
                      );
                    },
              child: Text(
                ehAtual ? 'PLANO ATUAL' : 'ASSINAR AGORA',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardMolduraLoja({
    required String idMoldura,
    required String emoji,
    required String titulo,
    required String subtitulo,
    required int custoMoedas,
    required Color corBorda,
  }) {
    final bool jaComprada = widget.moldurasCompradas.contains(idMoldura);
    final bool equipada = widget.molduraEquipada == idMoldura;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C21),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: equipada ? corBorda : Colors.white10,
          width: equipada ? 2 : 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: corBorda, width: 3),
            ),
            child: Text(emoji, style: const TextStyle(fontSize: 24)),
          ),
          Text(
            titulo,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          Text(
            subtitulo,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
          SizedBox(
            width: double.infinity,
            child: jaComprada
                ? ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: equipada
                          ? Colors.white12
                          : const Color(0xFF19A94D),
                      foregroundColor: equipada ? Colors.white70 : Colors.black,
                    ),
                    onPressed: equipada
                        ? null
                        : () {
                            widget.aoEquiparMoldura(idMoldura);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('$titulo equipada!')),
                            );
                          },
                    child: Text(
                      equipada ? 'EQUIPADA' : 'USAR',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  )
                : OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.amber),
                      foregroundColor: Colors.amber,
                    ),
                    icon: const Icon(Icons.monetization_on, size: 16),
                    label: Text(
                      '$custoMoedas',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: () =>
                        _confirmarCompraMoldura(idMoldura, titulo, custoMoedas),
                  ),
          ),
        ],
      ),
    );
  }
}

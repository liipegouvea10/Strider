/// IDs estáveis compartilhados com a validação do webhook. Preços de venda
/// exibidos no app sempre vêm da loja nativa, nunca deste catálogo.
class PacoteMoedas {
  const PacoteMoedas(this.id, this.nome, this.moedas);
  final String id, nome;
  final int moedas;
  static const catalogo = [
    PacoteMoedas('strider_coins_150', 'Punhado de Cristais', 150),
    PacoteMoedas('strider_coins_500', 'Bolsa de Cristais', 500),
    PacoteMoedas('strider_coins_2000', 'Mochila de Cristais', 2000),
    PacoteMoedas('strider_coins_5000', 'Cofre de Cristais', 5000),
  ];
}

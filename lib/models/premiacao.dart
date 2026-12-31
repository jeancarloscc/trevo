/// Representa uma faixa de premiação de um concurso (ex.: "6 acertos",
/// "Quina", "Quadra"), com a quantidade de ganhadores e o valor pago por
/// ganhador.
class Premiacao {
  /// Descrição da faixa (ex.: "6 acertos").
  final String descricao;

  /// Quantidade de apostas vencedoras nesta faixa.
  final int ganhadores;

  /// Valor pago, em reais, para cada ganhador desta faixa.
  final double valorPremio;

  const Premiacao({
    required this.descricao,
    required this.ganhadores,
    required this.valorPremio,
  });

  /// Constrói uma [Premiacao] a partir de um mapa JSON.
  factory Premiacao.fromJson(Map<String, dynamic> json) {
    return Premiacao(
      descricao: (json['descricao'] ?? '').toString(),
      ganhadores: (json['ganhadores'] as num?)?.toInt() ?? 0,
      valorPremio: (json['valorPremio'] as num?)?.toDouble() ?? 0,
    );
  }
}

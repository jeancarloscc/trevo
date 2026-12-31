import 'premiacao.dart';

/// Modelo que representa o resultado de um concurso de loteria retornado
/// pela API pública de loterias (projeto baseado no de Guto Alves).
///
/// Mapeia o JSON no formato:
/// ```json
/// {
///   "concurso": 2500,
///   "data": "15/07/2026",
///   "dezenas": ["01", "02", "03", "04", "05", "06"],
///   "premiacoes": [...],
///   "acumulou": true,
///   "proximoConcurso": 2501,
///   "dataProximoConcurso": "18/07/2026",
///   "valorEstimadoProximoConcurso": 3000000
/// }
/// ```
class JogoLoteria {
  /// Número do concurso.
  final int concurso;

  /// Data de realização do sorteio (string no formato dd/MM/yyyy).
  final String data;

  /// Dezenas sorteadas, já como texto formatado (ex.: "01", "02").
  final List<String> dezenas;

  /// Lista de faixas de premiação do concurso.
  final List<Premiacao> premiacoes;

  /// Indica se o prêmio principal acumulou.
  final bool acumulou;

  /// Número do próximo concurso.
  final int proximoConcurso;

  /// Data prevista do próximo concurso (string no formato dd/MM/yyyy).
  final String dataProximoConcurso;

  /// Valor estimado, em reais, para o próximo concurso.
  final double valorEstimadoProximoConcurso;

  const JogoLoteria({
    required this.concurso,
    required this.data,
    required this.dezenas,
    required this.premiacoes,
    required this.acumulou,
    required this.proximoConcurso,
    required this.dataProximoConcurso,
    required this.valorEstimadoProximoConcurso,
  });

  /// Constrói um [JogoLoteria] a partir do mapa JSON retornado pela API.
  factory JogoLoteria.fromJson(Map<String, dynamic> json) {
    // Converte a lista bruta de premiações em objetos [Premiacao].
    final premiacoesJson = (json['premiacoes'] as List<dynamic>?) ?? [];
    final premiacoes = premiacoesJson
        .whereType<Map<String, dynamic>>()
        .map(Premiacao.fromJson)
        .toList();

    // As dezenas vêm como List<dynamic>; garantimos que sejam strings.
    final dezenasJson = (json['dezenas'] as List<dynamic>?) ?? [];
    final dezenas = dezenasJson.map((d) => d.toString()).toList();

    return JogoLoteria(
      concurso: (json['concurso'] as num?)?.toInt() ?? 0,
      data: (json['data'] ?? '').toString(),
      dezenas: dezenas,
      premiacoes: premiacoes,
      acumulou: json['acumulou'] == true,
      proximoConcurso: (json['proximoConcurso'] as num?)?.toInt() ?? 0,
      dataProximoConcurso: (json['dataProximoConcurso'] ?? '').toString(),
      valorEstimadoProximoConcurso:
          (json['valorEstimadoProximoConcurso'] as num?)?.toDouble() ?? 0,
    );
  }

  /// Constrói um [JogoLoteria] a partir do JSON da API oficial da Caixa, que
  /// traz os mesmos dados com outros nomes.
  factory JogoLoteria.fromCaixaJson(Map<String, dynamic> json) {
    final faixas = (json['listaRateioPremio'] as List<dynamic>?) ?? [];

    return JogoLoteria.fromJson({
      'concurso': json['numero'],
      'data': json['dataApuracao'],
      'dezenas': json['listaDezenas'],
      'premiacoes': [
        for (final faixa in faixas)
          <String, dynamic>{
            'descricao': faixa['descricaoFaixa'],
            'ganhadores': faixa['numeroDeGanhadores'],
            'valorPremio': faixa['valorPremio'],
          },
      ],
      'acumulou': json['acumulado'],
      'proximoConcurso': json['numeroConcursoProximo'],
      'dataProximoConcurso': json['dataProximoConcurso'],
      'valorEstimadoProximoConcurso': json['valorEstimadoProximoConcurso'],
    });
  }
}

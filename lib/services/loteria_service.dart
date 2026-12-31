import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/jogo_loteria.dart';

/// Exceção lançada quando ocorre algum problema ao consultar a API de
/// loterias. Carrega uma mensagem amigável pronta para ser exibida ao
/// usuário.
class LoteriaException implements Exception {
  final String mensagem;
  const LoteriaException(this.mensagem);

  @override
  String toString() => mensagem;
}

/// Entrada do cache em memória: o resultado e o instante em que foi obtido.
class _EntradaCache {
  final JogoLoteria jogo;
  final DateTime gravadoEm;

  const _EntradaCache(this.jogo, this.gravadoEm);
}

/// Serviço responsável por consultar os resultados das loterias.
///
/// A fonte principal é a API da Caixa ([caixaUrl]), onde o resultado sai
/// primeiro. Ela não tem documentação pública e pode mudar ou bloquear
/// acessos; se falhar, usamos a API comunitária ([baseUrl], projeto baseado
/// no de Guto Alves: loteriascaixa-api), que pode atrasar horas.
///
/// Os resultados ficam em um cache em memória porque a API não envia
/// nenhum header `Cache-Control` — sem isso, cada troca de aba na UI
/// refaria a requisição inteira e o usuário veria um spinner a cada
/// interação, mesmo com os dados já em mãos.
class LoteriaService {
  /// URL base da API oficial da Caixa.
  static const String caixaUrl =
      'https://servicebus2.caixa.gov.br/portaldeloterias/api';

  /// URL base da API comunitária, usada como reserva. Caso o projeto seja hospedado em outro lugar
  /// (Glitch, Render, etc.), basta trocar este valor.
  static const String baseUrl = 'https://loteriascaixa-api.herokuapp.com/api';

  /// Por quanto tempo o *último* resultado de uma modalidade é considerado
  /// fresco. Sorteios saem no máximo uma vez por dia, então alguns minutos
  /// são conservadores o bastante para não exibir um concurso vencido.
  final Duration validadeCache;

  /// Cliente HTTP injetável — facilita testes e reaproveitamento de conexão.
  final http.Client _client;

  /// Cache em memória, indexado por modalidade + concurso.
  final Map<String, _EntradaCache> _cache = {};

  LoteriaService({
    http.Client? client,
    this.validadeCache = const Duration(minutes: 5),
  }) : _client = client ?? http.Client();

  /// Monta a chave do cache. O último resultado e um concurso específico
  /// são entradas distintas, mesmo quando apontam para o mesmo sorteio.
  String _chaveCache(String loteria, int? concurso) {
    return '$loteria/${concurso ?? 'latest'}';
  }

  /// Devolve o resultado já em cache, ou `null` se não houver nenhum válido.
  ///
  /// Concursos específicos são imutáveis — um sorteio passado não muda —,
  /// então nunca expiram. Já o "último resultado" expira após
  /// [validadeCache], pois um novo concurso pode ter sido sorteado.
  ///
  /// Com [aceitarVencido] em `true`, uma entrada expirada ainda é devolvida.
  /// A UI usa isso para manter o resultado anterior na tela enquanto
  /// revalida, em vez de piscar uma tela vazia.
  JogoLoteria? resultadoEmCache(
    String loteria, {
    int? concurso,
    bool aceitarVencido = false,
  }) {
    final entrada = _cache[_chaveCache(loteria, concurso)];
    if (entrada == null) return null;

    if (concurso != null || aceitarVencido) return entrada.jogo;

    final idade = DateTime.now().difference(entrada.gravadoEm);
    return idade < validadeCache ? entrada.jogo : null;
  }

  /// Busca o resultado de uma modalidade.
  ///
  /// [loteria] é o slug dinâmico da modalidade (ex.: "megasena",
  /// "lotofacil", "lotomania", "quina"). Quando [concurso] é informado,
  /// busca aquele concurso específico; caso contrário, busca o último
  /// resultado.
  ///
  /// Quando há um resultado válido em cache, ele é devolvido sem tocar na
  /// rede. Use [forcarAtualizacao] (botão "Atualizar", pull-to-refresh) para
  /// ignorar o cache e buscar dados novos.
  ///
  /// Retorna um [JogoLoteria] já desserializado. Lança [LoteriaException]
  /// com mensagem amigável em caso de erro de conexão, timeout, concurso
  /// inexistente (404), status HTTP inválido ou JSON inesperado.
  Future<JogoLoteria> buscarResultado(
    String loteria, {
    int? concurso,
    bool forcarAtualizacao = false,
  }) async {
    if (!forcarAtualizacao) {
      final emCache = resultadoEmCache(loteria, concurso: concurso);
      if (emCache != null) return emCache;
    }

    JogoLoteria jogo;
    try {
      jogo = await _fetchFromCaixa(loteria, concurso);
    } catch (_) {
      // Any failure here, including an unexpected format, has a fallback.
      jogo = await _fetchFromFallback(loteria, concurso);

      // The fallback may lag behind: never replace a newer draw with an older.
      final anterior = resultadoEmCache(
        loteria,
        concurso: concurso,
        aceitarVencido: true,
      );
      if (anterior != null && anterior.concurso > jogo.concurso) {
        return anterior;
      }
    }

    // Só o caminho de sucesso alimenta o cache: um erro de rede não deve
    // impedir a próxima tentativa de chegar até a API.
    _cache[_chaveCache(loteria, concurso)] = _EntradaCache(
      jogo,
      DateTime.now(),
    );
    return jogo;
  }

  Future<JogoLoteria> _fetchFromCaixa(String loteria, int? concurso) async {
    final response = await _client
        .get(
          Uri.parse(
            '$caixaUrl/$loteria${concurso != null ? '/$concurso' : ''}',
          ),
          headers: {'Accept': 'application/json'},
        )
        // Short, so that a stuck server does not hold the fallback for long.
        .timeout(const Duration(seconds: 5));

    final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200 ||
        decoded is! Map<String, dynamic> ||
        decoded['numero'] is! int ||
        decoded['listaDezenas'] is! List) {
      throw const FormatException('Unexpected response from Caixa');
    }
    return JogoLoteria.fromCaixaJson(decoded);
  }

  Future<JogoLoteria> _fetchFromFallback(String loteria, int? concurso) async {
    // Monta o caminho dinamicamente: número do concurso ou "latest".
    final caminho = concurso != null ? '$concurso' : 'latest';
    final uri = Uri.parse('$baseUrl/$loteria/$caminho');

    try {
      // Requisição GET com timeout para não travar a UI indefinidamente.
      final response = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        // Decodifica respeitando UTF-8 para preservar acentuação.
        final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));

        if (decoded is Map<String, dynamic>) {
          return JogoLoteria.fromJson(decoded);
        }
        throw const LoteriaException(
          'A resposta da API veio em um formato inesperado.',
        );
      } else if (response.statusCode == 404) {
        // Concurso específico não existe (ainda não foi sorteado).
        throw LoteriaException(
          concurso != null
              ? 'Concurso $concurso não encontrado para esta loteria.'
              : 'Resultado não encontrado.',
        );
      } else {
        throw LoteriaException(
          'Não foi possível obter os resultados (erro ${response.statusCode}). '
          'Tente novamente mais tarde.',
        );
      }
    } on TimeoutException {
      throw const LoteriaException(
        'A conexão demorou demais. Verifique sua internet e tente novamente.',
      );
    } on FormatException {
      throw const LoteriaException(
        'Não foi possível interpretar os dados recebidos da API.',
      );
    } on LoteriaException {
      // Repassa exceções já tratadas sem reembrulhar.
      rethrow;
    } catch (e) {
      // Captura erros de socket/rede e qualquer outra falha inesperada.
      throw const LoteriaException(
        'Falha de conexão. Verifique sua internet e tente novamente.',
      );
    }
  }

  /// Libera os recursos do cliente HTTP. Chame ao descartar o serviço.
  void dispose() => _client.close();
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_theme.dart';
import '../config/loteria_config.dart';
import '../models/jogo_loteria.dart';
import '../services/loteria_service.dart';
import '../widgets/mensagem_erro.dart';
import '../widgets/resultado_card.dart';
import '../widgets/resultado_skeleton.dart';

/// Shown in the "Sobre" dialog; a test keeps it equal to pubspec.yaml.
const appVersion = '2.1.0';

/// Tela principal do app. Permite alternar entre as modalidades populares
/// através de uma [NavigationBar] e consultar tanto o último resultado
/// quanto um concurso específico (pelo número), usando um [FutureBuilder].
class HomeScreen extends StatefulWidget {
  /// Serviço de consulta. Injetável para testes; em produção a tela cria
  /// o seu próprio, mantendo um único cache durante toda a sessão.
  final LoteriaService? service;

  const HomeScreen({super.key, this.service});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final LoteriaService _service = widget.service ?? LoteriaService();

  /// Índice da modalidade selecionada na barra inferior.
  int _indiceAtual = 0;

  /// Número do concurso selecionado. Quando `null`, exibe o último
  /// resultado disponível.
  int? _concursoSelecionado;

  /// Future em andamento com o resultado da modalidade selecionada.
  /// É guardado em uma variável para que o [FutureBuilder] não dispare
  /// uma nova requisição a cada rebuild.
  late Future<JogoLoteria> _futureResultado;

  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _carregarResultado();
    // The app can stay in memory for days; the cache decides whether coming
    // back to it needs a new request.
    _lifecycleListener = AppLifecycleListener(onShow: _carregarResultado);
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    // Um serviço injetado pertence a quem o criou; só fechamos o nosso.
    if (widget.service == null) _service.dispose();
    super.dispose();
  }

  /// (Re)dispara a busca do resultado para a modalidade e concurso
  /// atualmente selecionados e atualiza o estado.
  ///
  /// Devolve um [Future] que completa quando a busca termina — é isso que
  /// permite ao [RefreshIndicator] manter a animação até os dados chegarem.
  Future<void> _carregarResultado({bool forcarAtualizacao = false}) {
    final loteria = loteriasDisponiveis[_indiceAtual];
    final future = _service.buscarResultado(
      loteria.slug,
      concurso: _concursoSelecionado,
      forcarAtualizacao: forcarAtualizacao,
    );

    // Bloco (e não arrow): uma arrow devolveria o próprio Future atribuído,
    // e o setState rejeita callbacks que retornam Future.
    setState(() {
      _futureResultado = future;
    });

    // O erro é absorvido para que o refresh termine. Sem cache, o
    // FutureBuilder o renderiza; com cache, o resultado anterior continua na
    // tela e o erro vira um aviso, salvo se o usuário já mudou de consulta.
    return future.then((_) {}).catchError((Object erro) {
      if (!mounted || future != _futureResultado) return;
      if (_resultadoAnterior() == null) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(erro.toString())));
    });
  }

  /// Resultado em cache (mesmo vencido) da consulta atual, se houver.
  JogoLoteria? _resultadoAnterior() => _service.resultadoEmCache(
    loteriasDisponiveis[_indiceAtual].slug,
    concurso: _concursoSelecionado,
    aceitarVencido: true,
  );

  /// Callback de troca de aba na barra inferior. Ao mudar de loteria,
  /// volta a exibir o último concurso (limpa o concurso selecionado).
  void _onItemSelecionado(int indice) {
    if (indice == _indiceAtual) return;
    HapticFeedback.selectionClick();
    _indiceAtual = indice;
    _concursoSelecionado = null;
    _carregarResultado();
  }

  /// Volta a exibir o último resultado da modalidade atual.
  void _voltarParaUltimo() {
    if (_concursoSelecionado == null) return;
    _concursoSelecionado = null;
    _carregarResultado();
  }

  /// Abre um diálogo para o usuário digitar o número do concurso desejado
  /// e, ao confirmar, dispara a busca daquele concurso.
  Future<void> _abrirBuscaConcurso() async {
    final loteriaAtual = loteriasDisponiveis[_indiceAtual];
    final controller = TextEditingController(
      text: _concursoSelecionado?.toString() ?? '',
    );
    final formKey = GlobalKey<FormState>();

    final numero = await showDialog<int>(
      context: context,
      builder: (context) {
        void submit() {
          if (formKey.currentState!.validate()) {
            Navigator.pop(context, int.parse(controller.text.trim()));
          }
        }

        return AlertDialog(
          title: Text('Consultar concurso · ${loteriaAtual.nome}'),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Número do concurso',
                hintText: 'Ex.: 2500',
                prefixIcon: Icon(Icons.tag_rounded),
              ),
              // Valida para garantir um número de concurso positivo.
              validator: (value) {
                final n = int.tryParse(value?.trim() ?? '');
                if (n == null || n <= 0) {
                  return 'Informe um número de concurso válido.';
                }
                return null;
              },
              onFieldSubmitted: (_) => submit(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(onPressed: submit, child: const Text('Buscar')),
          ],
        );
      },
    );

    if (numero != null) {
      _concursoSelecionado = numero;
      _carregarResultado();
    }
  }

  void _abrirSobre() {
    showDialog<void>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);

        return AlertDialog(
          scrollable: true,
          title: const Text('Trevo'),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Versão $appVersion',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFeatures: tabularFigures,
                ),
              ),
              const SizedBox(height: Spacing.lg),
              Text(
                'Desenvolvido por Jean Carlos',
                style: theme.textTheme.bodyLarge,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: _abrirRepositorio,
              child: const Text('Ver no GitHub'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fechar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _abrirRepositorio() async {
    final opened = await launchUrl(
      Uri.parse('https://github.com/jeancarloscc/trevo'),
      mode: LaunchMode.externalApplication,
    );
    if (opened || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Não foi possível abrir o navegador.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loteriaAtual = loteriasDisponiveis[_indiceAtual];
    final scheme = Theme.of(context).colorScheme;
    final accent = accentFor(loteriaAtual.cor, scheme);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.circle, size: 12, color: accent),
            const SizedBox(width: Spacing.sm),
            Flexible(
              child: Text(
                loteriaAtual.nome,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Consultar concurso',
            icon: const Icon(Icons.search_rounded),
            onPressed: _abrirBuscaConcurso,
          ),
          IconButton(
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh_rounded),
            // Atualizar é um pedido explícito de dados novos: ignora o cache.
            onPressed: () => _carregarResultado(forcarAtualizacao: true),
          ),
          IconButton(
            tooltip: 'Sobre',
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: _abrirSobre,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            // Faixa indicando que um concurso específico está sendo exibido,
            // com atalho para voltar ao último resultado.
            if (_concursoSelecionado != null) _buildBannerConcurso(scheme),
            Expanded(
              child: RefreshIndicator(
                color: accent,
                // Repassa o Future da requisição para que o indicador continue
                // girando até a resposta chegar, e força a ida à rede — um
                // pull-to-refresh que devolvesse o cache não atualizaria nada.
                onRefresh: () => _carregarResultado(forcarAtualizacao: true),
                child: FutureBuilder<JogoLoteria>(
                  future: _futureResultado,
                  builder: (context, snapshot) => AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    layoutBuilder: (current, previous) => Stack(
                      fit: StackFit.expand,
                      children: [...previous, ?current],
                    ),
                    child: _buildConteudo(snapshot, loteriaAtual),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        child: NavigationBar(
          selectedIndex: _indiceAtual,
          onDestinationSelected: _onItemSelecionado,
          destinations: loteriasDisponiveis
              .map(
                (l) => NavigationDestination(
                  icon: Icon(l.icone),
                  selectedIcon: Icon(l.icone, color: accentFor(l.cor, scheme)),
                  label: l.nome,
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  /// Conteúdo para o estado atual da busca. As chaves incluem a consulta para
  /// que só a troca de loteria, concurso ou estado seja animada — atualizar o
  /// mesmo concurso mantém a posição da rolagem.
  Widget _buildConteudo(
    AsyncSnapshot<JogoLoteria> snapshot,
    LoteriaConfig loteria,
  ) {
    final consulta = '${loteria.slug}/$_concursoSelecionado';
    final carregando = snapshot.connectionState == ConnectionState.waiting;

    // Durante a atualização, ou se ela falhar, o resultado anterior desta
    // consulta (mesmo vencido) continua na tela.
    final jogo = carregando || snapshot.hasError
        ? _resultadoAnterior()
        : snapshot.data;
    if (jogo != null) {
      return ResultadoCard(
        key: ValueKey('$consulta/resultado'),
        jogo: jogo,
        cor: loteria.cor,
      );
    }

    // Estado de erro: mensagem amigável com botão de retry.
    if (!carregando && snapshot.hasError) {
      return MensagemErro(
        key: ValueKey('$consulta/erro'),
        mensagem: snapshot.error.toString(),
        onTentarNovamente: () => _carregarResultado(forcarAtualizacao: true),
      );
    }

    return ResultadoSkeleton(key: ValueKey('$consulta/carregando'));
  }

  /// Banner exibido quando o usuário está visualizando um concurso
  /// específico (e não o último).
  Widget _buildBannerConcurso(ColorScheme scheme) {
    return Container(
      color: scheme.surfaceContainerHighest,
      padding: const EdgeInsets.only(left: Spacing.lg, right: Spacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Exibindo o concurso $_concursoSelecionado',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontFeatures: tabularFigures),
            ),
          ),
          TextButton(
            onPressed: _voltarParaUltimo,
            child: const Text('Ver último'),
          ),
        ],
      ),
    );
  }
}

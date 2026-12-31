import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:trevoapp/config/app_theme.dart';
import 'package:trevoapp/config/loteria_config.dart';
import 'package:trevoapp/screens/home_screen.dart';
import 'package:trevoapp/services/loteria_service.dart';
import 'package:trevoapp/widgets/mensagem_erro.dart';

const _latest =
    '{"concurso":3099,"data":"15/12/2026","dezenas":["28","30"],'
    '"premiacoes":[{"descricao":"6 acertos","ganhadores":1,"valorPremio":1.5E7}],'
    '"acumulou":false,"proximoConcurso":3100,'
    '"dataProximoConcurso":"01/01/2027","valorEstimadoProximoConcurso":1.0E9}';

const _oldDraw =
    '{"concurso":1,"data":"11/03/1996","dezenas":["04","05"],'
    '"acumulou":true,"proximoConcurso":2,"dataProximoConcurso":"",'
    '"valorEstimadoProximoConcurso":0.0}';

const _caixaLatest =
    '{"numero":3100,"dataApuracao":"01/01/2027","listaDezenas":["07","09"],'
    '"listaRateioPremio":[{"descricaoFaixa":"6 acertos",'
    '"numeroDeGanhadores":2,"valorPremio":777989.96}],"acumulado":true,'
    '"numeroConcursoProximo":3101,"dataProximoConcurso":"04/01/2027",'
    '"valorEstimadoProximoConcurso":2000000.0}';

Future<void> _pumpHome(WidgetTester tester, MockClientHandler handler) async {
  final service = LoteriaService(client: MockClient(handler));
  await tester.pumpWidget(MaterialApp(home: HomeScreen(service: service)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('failed refresh keeps the previous result and warns', (
    tester,
  ) async {
    var online = true;
    await _pumpHome(tester, (_) async {
      if (!online) throw http.ClientException('offline');
      return http.Response(_latest, 200);
    });
    expect(find.textContaining('Concurso 3099'), findsOneWidget);
    expect(find.textContaining('1.000.000.000,00'), findsOneWidget);
    expect(find.textContaining('15.000.000,00'), findsOneWidget);

    online = false;
    await tester.tap(find.byTooltip('Atualizar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Concurso 3099'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.byType(MensagemErro), findsNothing);
  });

  testWidgets('failure without a previous result shows the error screen', (
    tester,
  ) async {
    await _pumpHome(tester, (_) async => throw http.ClientException('offline'));

    expect(find.byType(MensagemErro), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('searching an old draw hides the next draw card', (tester) async {
    await _pumpHome(
      tester,
      (request) async => http.Response(
        request.url.path.endsWith('/1') ? _oldDraw : _latest,
        200,
      ),
    );
    expect(find.text('Próximo concurso'), findsOneWidget);

    await tester.tap(find.byTooltip('Consultar concurso'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '1');
    await tester.tap(find.text('Buscar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('11/03/1996'), findsOneWidget);
    expect(find.text('Próximo concurso'), findsNothing);
  });

  testWidgets('small screen with large text has no overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    // An overflow is reported as an exception and fails the test.
    await _pumpHome(tester, (_) async => http.Response(_latest, 200));
  });

  testWidgets('prize values reach the right margin', (tester) async {
    await _pumpHome(tester, (_) async => http.Response(_latest, 200));

    final value = find.textContaining('15.000.000,00');
    final title = find.text('Premiações');
    expect(tester.getTopRight(value).dx, tester.getTopRight(title).dx);
  });

  testWidgets('returning from background loads an expired result again', (
    tester,
  ) async {
    var body = _latest;
    var requests = 0;
    final service = LoteriaService(
      client: MockClient((_) async {
        requests++;
        return http.Response(body, 200);
      }),
      validadeCache: Duration.zero,
    );
    await tester.pumpWidget(MaterialApp(home: HomeScreen(service: service)));
    await tester.pumpAndSettle();
    expect(find.text('Concurso 3099'), findsOneWidget);

    body = _caixaLatest;
    final requestsBefore = requests;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();

    expect(find.text('Concurso 3100'), findsOneWidget);
    expect(requests, requestsBefore + 1);
  });

  testWidgets('no winner is announced before the prizes are published', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      (_) async => http.Response(
        '{"numero":3100,"dataApuracao":"01/01/2027",'
        '"listaDezenas":["07","09"],"listaRateioPremio":[],'
        '"acumulado":false}',
        200,
      ),
    );

    expect(find.text('Concurso 3100'), findsOneWidget);
    expect(find.text('Teve ganhador'), findsNothing);
    expect(find.text('Acumulou'), findsNothing);
  });

  testWidgets('repeated failed refreshes do not queue warnings', (
    tester,
  ) async {
    var online = true;
    await _pumpHome(tester, (_) async {
      if (!online) throw http.ClientException('offline');
      return http.Response(_latest, 200);
    });

    online = false;
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('Atualizar'));
      await tester.pumpAndSettle();
    }
    // One warning lasts 4 seconds; queued ones would still be showing.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('about dialog shows the author and the pubspec version', (
    tester,
  ) async {
    await _pumpHome(tester, (_) async => http.Response(_latest, 200));
    await tester.tap(find.byTooltip('Sobre'));
    await tester.pumpAndSettle();

    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version: ([^+\s]+)',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1);
    expect(find.text('Versão $version'), findsOneWidget);
    expect(find.textContaining('Jean Carlos'), findsOneWidget);
    expect(find.text('Ver no GitHub'), findsOneWidget);
  });

  test('Caixa is preferred and its fields are mapped', () async {
    final service = LoteriaService(
      client: MockClient(
        (request) async => http.Response(
          request.url.host.contains('caixa.gov.br') ? _caixaLatest : _latest,
          200,
        ),
      ),
    );

    final jogo = await service.buscarResultado('megasena');

    expect(jogo.concurso, 3100);
    expect(jogo.data, '01/01/2027');
    expect(jogo.dezenas, ['07', '09']);
    expect(jogo.acumulou, isTrue);
    expect(jogo.proximoConcurso, 3101);
    expect(jogo.dataProximoConcurso, '04/01/2027');
    expect(jogo.valorEstimadoProximoConcurso, 2000000);
    expect(jogo.premiacoes.single.descricao, '6 acertos');
    expect(jogo.premiacoes.single.ganhadores, 2);
    expect(jogo.premiacoes.single.valorPremio, 777989.96);
  });

  test(
    'fallback answers when Caixa fails, but never with an older draw',
    () async {
      var caixaOnline = false;
      final service = LoteriaService(
        client: MockClient((request) async {
          if (!request.url.host.contains('caixa.gov.br')) {
            return http.Response(_latest, 200);
          }
          return caixaOnline
              ? http.Response(_caixaLatest, 200)
              : http.Response('blocked', 403);
        }),
      );
      Future<int> refresh() async => (await service.buscarResultado(
        'megasena',
        forcarAtualizacao: true,
      )).concurso;

      expect(await refresh(), 3099);
      caixaOnline = true;
      expect(await refresh(), 3100);
      caixaOnline = false;
      expect(await refresh(), 3100);
    },
  );

  test('lottery accents keep 3:1 contrast in both themes', () {
    for (final theme in [lightTheme, darkTheme]) {
      for (final loteria in loteriasDisponiveis) {
        final accent = accentFor(loteria.cor, theme.colorScheme);
        expect(
          contrastRatio(accent, theme.colorScheme.surface),
          greaterThanOrEqualTo(3),
          reason: loteria.nome,
        );
      }
    }
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:minha_revenda/features/receber/receber_confirmacao.dart';

void main() {
  test('resposta positiva nao exige consulta adicional', () async {
    var rpc = 0, consultas = 0;
    final id = await executarComConfirmacaoReceber(
      executar: () async {
        rpc++;
        return 12;
      },
      consultar: () async {
        consultas++;
        return null;
      },
    );
    expect(id, 12);
    expect(rpc, 1);
    expect(consultas, 0);
  });

  test(
    'resposta perdida apos commit recupera pela chave, sem repetir RPC',
    () async {
      var rpc = 0, consultas = 0;
      final id = await executarComConfirmacaoReceber(
        executar: () async {
          rpc++;
          throw StateError('resposta perdida');
        },
        consultar: () async {
          consultas++;
          return 62;
        },
      );
      expect(id, 62);
      expect(rpc, 1);
      expect(consultas, 1);
    },
  );

  test('ausencia de registro preserva erro e nao repete RPC', () async {
    final erro = StateError('resultado incerto');
    var rpc = 0;
    await expectLater(
      executarComConfirmacaoReceber(
        executar: () async {
          rpc++;
          throw erro;
        },
        consultar: () async => null,
      ),
      throwsA(same(erro)),
    );
    expect(rpc, 1);
  });

  test('falha na consulta preserva erro original', () async {
    final erro = FormatException('resposta invalida');
    await expectLater(
      executarComConfirmacaoReceber(
        executar: () async => throw erro,
        consultar: () async => throw StateError('rede indisponivel'),
      ),
      throwsA(same(erro)),
    );
  });

  test('retorno zero e confirmado somente por identificador valido', () async {
    expect(
      await executarComConfirmacaoReceber(
        executar: () async => 0,
        consultar: () async => 17,
      ),
      17,
    );
    await expectLater(
      executarComConfirmacaoReceber(
        executar: () async => 0,
        consultar: () async => 0,
      ),
      throwsStateError,
    );
  });

  test('estorno confirmado exige chave e recebimento exatos', () {
    const acao = AcaoReceberPendente(recebimento: 62, chave: 'estorno-teste');
    final detalhe = <String, dynamic>{
      'cd_recebimento': 62,
      'tp_status': 'ESTORNADO',
      'estorno': {
        'cd_recebimento': 62,
        'cd_recebimento_estorno': 17,
        'cd_operacao': 'estorno-teste',
      },
    };
    expect(acao.confirmadaNoDetalhe(detalhe), isTrue);
    expect(
      acao.confirmadaNoDetalhe({...detalhe, 'cd_recebimento': 63}),
      isFalse,
    );
    expect(
      acao.confirmadaNoDetalhe({
        ...detalhe,
        'estorno': {
          'cd_recebimento': 62,
          'cd_recebimento_estorno': 17,
          'cd_operacao': 'outra',
        },
      }),
      isFalse,
    );
    expect(acao.confirmadaNoDetalhe({...detalhe, 'estorno': null}), isFalse);
  });

  test('liquidacao confirmada exige chave e forma exatas', () {
    const acao = AcaoReceberPendente(
      recebimento: 62,
      chave: 'liquidacao-teste',
      forma: 5,
    );
    final linha = <String, dynamic>{
      'cd_recebimento': 62,
      'cd_recebimento_forma': 5,
      'cd_recebimento_liquidacao': 56,
      'cd_operacao_liquidacao': 'liquidacao-teste',
    };
    final detalhe = <String, dynamic>{
      'cd_recebimento': 62,
      'formas': [linha],
    };
    expect(acao.confirmadaNoDetalhe(detalhe), isTrue);
    expect(
      acao.confirmadaNoDetalhe({
        ...detalhe,
        'formas': [
          {...linha, 'cd_recebimento_forma': 6},
        ],
      }),
      isFalse,
    );
    expect(
      acao.confirmadaNoDetalhe({
        ...detalhe,
        'formas': [
          {...linha, 'cd_operacao_liquidacao': 'outra'},
        ],
      }),
      isFalse,
    );
    expect(
      acao.confirmadaNoDetalhe({
        ...detalhe,
        'formas': [
          {...linha, 'cd_recebimento_liquidacao': null},
        ],
      }),
      isFalse,
    );
  });
}

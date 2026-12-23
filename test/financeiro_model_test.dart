import 'package:flutter_test/flutter_test.dart';
import 'package:minha_revenda/features/financeiro/financeiro_model.dart';

void main() {
  test(
    'valor exato em centavos',
    () => expect(valorFinanceiro('12,34', 'RECEITA_AVULSA'), 1234),
  );
  test(
    'saldo inicial negativo',
    () => expect(valorFinanceiro('-12,34', 'SALDO_INICIAL'), -1234),
  );
  test(
    'rejeita valor negativo de transferência',
    () => expect(
      () => valorFinanceiro('-1', 'TRANSFERENCIA'),
      throwsFormatException,
    ),
  );
  test(
    'rejeita zero',
    () => expect(
      () => valorFinanceiro('0', 'DESPESA_AVULSA'),
      throwsFormatException,
    ),
  );
  test(
    'rejeita precisão excessiva',
    () => expect(
      () => valorFinanceiro('1,001', 'RECEITA_AVULSA'),
      throwsFormatException,
    ),
  );

  test('centavos de saldo negativo', () {
    expect(centavosFinanceiro('-5.01'), -501);
    expect(centavosFinanceiro('0'), 0);
  });
  test('extrato conserva entradas e saidas de transferencia', () {
    final t = TotaisFinanceiros.deMovimentos([
      {'vl_movimento': 10.15},
      {'vl_movimento': -5},
      {'vl_movimento': 5},
      {'vl_movimento': -1.25},
    ], 'vl_movimento');
    expect(t.entradas, 1515);
    expect(t.saidas, 625);
    expect(t.liquido, 890);
  });
  test('realizado soma valores brutos, não apenas a variação', () {
    final t = TotaisFinanceiros.deFluxo([
      {'vl_entradas_brutas': 100.00, 'vl_saidas_brutas': 80.00},
      {'vl_entradas_brutas': 0, 'vl_saidas_brutas': 5.40},
    ]);
    expect(t.entradas, 10000);
    expect(t.saidas, 8540);
    expect(t.liquido, 1460);
  });
  test('previsto separa valores sem data', () {
    expect(mesFinanceiro('2026-12-23'), '12/2026');
    expect(mesFinanceiro(null), 'Sem data');
  });
  test('estorno habilitado apenas para lançamento manual não estornado', () {
    expect(
      podeEstornarFinanceiro({
        'tp_movimento': 'TRANSFERENCIA',
        'sn_estornado': false,
      }),
      isTrue,
    );
    expect(
      podeEstornarFinanceiro({
        'tp_movimento': 'TRANSFERENCIA',
        'sn_estornado': true,
      }),
      isFalse,
    );
    expect(
      podeEstornarFinanceiro({
        'tp_movimento': 'ESTORNO',
        'sn_estornado': false,
      }),
      isFalse,
    );
    expect(
      podeEstornarFinanceiro({
        'tp_movimento': 'RECEBIMENTO_CLIENTE',
        'sn_estornado': false,
      }),
      isFalse,
    );
    expect(podeEstornarFinanceiro({'tp_movimento': 'RECEITA_AVULSA'}), isFalse);
  });
}

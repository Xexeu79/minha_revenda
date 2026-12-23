import 'package:flutter_test/flutter_test.dart';
import 'package:minha_revenda/features/compras/compra_model.dart';
import 'package:minha_revenda/features/posvenda/pos_venda_model.dart';
import 'package:minha_revenda/features/vendas/venda_model.dart';

VendaRow entrega({int anterior = 0, int quantidade = 3, num receita = 1}) => {
  'cd_venda_entrega_item': 10,
  'qt_entregue': quantidade,
  'qt_devolvida': anterior,
  'vl_receita_liquida': receita,
};
VendaRow titulo(
  int id, {
  int? cliente = 1,
  int? venda = 8,
  num saldo = 100,
  String status = 'ABERTA',
  String emissao = '2020-01-01',
}) => {
  'cd_conta_receber': id,
  'cd_cliente': cliente,
  'cd_venda': venda,
  'vl_saldo': saldo,
  'tp_status': status,
  'dt_emissao': emissao,
};
PlanoRenegociacao plano(
  List<VendaRow> titulos, {
  int desconto = 0,
  int acrescimo = 0,
  int quantidade = 3,
  int juros = 0,
  int multa = 0,
}) => PlanoRenegociacao(
  cliente: 1,
  titulos: titulos,
  data: DateTime.utc(2020, 1, 1),
  desconto: desconto,
  acrescimo: acrescimo,
  quantidade: quantidade,
  periodicidade: 'MENSAL',
  primeiro: DateTime.utc(2020, 1, 31),
  juros: juros,
  multa: multa,
);

void main() {
  test('devolução parcial preserva centavos no rateio cumulativo', () {
    final valores = [
      for (var i = 0; i < 3; i++)
        ItemDevolucao(entrega(anterior: i), 1, 'REVENDA').produtos,
    ];
    expect(valores, [33, 34, 33]);
    expect(valores.reduce((a, b) => a + b), 100);
  });
  test('devolução integral recupera exatamente a receita', () {
    expect(
      ItemDevolucao(
        entrega(quantidade: 7, receita: 315.03),
        7,
        'AVARIA',
      ).produtos,
      31503,
    );
  });
  test('devolução não ultrapassa quantidade remanescente', () {
    expect(
      () => ItemDevolucao(entrega(anterior: 2), 2, 'REVENDA').toJson(),
      throwsFormatException,
    );
    expect(
      () => ItemDevolucao(entrega(), 0, 'REVENDA').toJson(),
      throwsFormatException,
    );
  });
  test('condições válidas e payload não contém custo manipulável', () {
    expect(ItemDevolucao(entrega(), 1, 'AVARIA').toJson(), {
      'cd_venda_entrega_item': 10,
      'qt_devolvida': 1,
      'tp_condicao': 'AVARIA',
    });
    expect(
      () => ItemDevolucao(entrega(), 1, 'OUTRA').toJson(),
      throwsFormatException,
    );
  });
  test('motivo obrigatório', () {
    expect(() => motivoPosVenda('  '), throwsFormatException);
    expect(motivoPosVenda('  Ajuste  '), 'Ajuste');
  });
  test('data válida, mesma data da origem permitida', () {
    final hoje = hojeCompra();
    expect(dataPosVenda(textoDataCompra(hoje), minima: hoje), hoje);
    expect(
      () => dataPosVenda(textoDataCompra(hoje.add(const Duration(days: 1)))),
      throwsFormatException,
    );
    expect(
      () => dataPosVenda('01/01/2020', minima: DateTime.utc(2020, 1, 2)),
      throwsFormatException,
    );
  });
  test('crédito exige cliente identificado e outro título com saldo', () {
    final d = {'cd_cliente': 1, 'cd_venda': 8};
    expect(tituloCreditoElegivel(titulo(1, venda: 9), d), isTrue);
    expect(tituloCreditoElegivel(titulo(1, venda: null), d), isTrue);
    expect(tituloCreditoElegivel(titulo(1), d), isFalse);
    expect(tituloCreditoElegivel(titulo(1, cliente: 2, venda: 9), d), isFalse);
    expect(tituloCreditoElegivel(titulo(1, venda: 9, saldo: 0), d), isFalse);
    expect(
      tituloCreditoElegivel(titulo(1, cliente: null), {
        'cd_cliente': null,
        'cd_venda': 9,
      }),
      isFalse,
    );
  });
  test('crédito respeita saldo da devolução e do título', () {
    expect(() => validarCredito(100, 100, saldoTitulo: 100), returnsNormally);
    expect(() => validarCredito(101, 100), throwsFormatException);
    expect(
      () => validarCredito(100, 120, saldoTitulo: 99),
      throwsFormatException,
    );
    expect(() => validarCredito(0, 100), throwsFormatException);
  });
  test('renegociação consolida saldos, descontos e acréscimos', () {
    final p = plano(
      [titulo(1, saldo: 100), titulo(2, saldo: 50)],
      desconto: 500,
      acrescimo: 1,
    );
    expect(p.original, 15000);
    expect(p.total, 14501);
    expect(p.parcelas.map((p) => p.centavos), [4833, 4833, 4835]);
    expect(p.parcelas.map((p) => p.data), [
      DateTime.utc(2020, 1, 31),
      DateTime.utc(2020, 2, 29),
      DateTime.utc(2020, 3, 31),
    ]);
  });
  test(
    'renegociação envia saldos exatos e chave, não parcelas sobrescritas',
    () {
      final p = plano(
        [titulo(1, saldo: 12.35), titulo(2, saldo: 31.23)],
        juros: 12345,
        multa: 20000,
      );
      final json = p.parametros('chave', 'teste');
      expect(json['p_saldos'], [
        {'cd_conta_receber': 1, 'vl_saldo': 12.35},
        {'cd_conta_receber': 2, 'vl_saldo': 31.23},
      ]);
      expect(json['p_operacao'], 'chave');
      expect(json['p_pc_juros'], 1.2345);
      expect(json['p_pc_multa'], 2);
    },
  );
  test('títulos de outros clientes, anônimos e repetidos são rejeitados', () {
    expect(
      () => plano([titulo(1), titulo(2, cliente: 2)]),
      throwsFormatException,
    );
    expect(() => plano([titulo(1, cliente: null)]), throwsFormatException);
    expect(() => plano([titulo(1), titulo(1)]), throwsFormatException);
  });
  test('títulos sem saldo, cancelados e futuros são rejeitados', () {
    expect(() => plano([titulo(1, saldo: 0)]), throwsFormatException);
    expect(
      () => plano([titulo(1, status: 'CANCELADA')]),
      throwsFormatException,
    );
    expect(
      () => plano([titulo(1, emissao: '2020-01-02')]),
      throwsFormatException,
    );
    expect(() => plano([titulo(1, emissao: '2020-01-01')]), returnsNormally);
  });
  test(
    'renegociação impede desconto maior, total nulo, taxa e parcelas inválidas',
    () {
      expect(() => plano([titulo(1)], desconto: 10001), throwsFormatException);
      expect(() => plano([titulo(1)], desconto: 10000), throwsFormatException);
      expect(
        () => plano([titulo(1, saldo: 0.01)], quantidade: 2),
        throwsFormatException,
      );
      expect(() => plano([titulo(1)], juros: 1000001), throwsFormatException);
    },
  );
  test('renegociação congela os valores aceitos na proposta', () {
    final t = titulo(1);
    final p = plano([t]);
    t['vl_saldo'] = 1;
    expect(p.original, 10000);
    expect(p.titulos.first['vl_saldo'], 100);
  });
  test('total monetário acima do limite não é aceito', () {
    expect(
      () => plano([titulo(1, saldo: 999999999999.99), titulo(2, saldo: 1)]),
      throwsFormatException,
    );
  });
}

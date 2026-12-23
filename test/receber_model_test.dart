import 'package:flutter_test/flutter_test.dart';
import 'package:minha_revenda/features/compras/compra_model.dart';
import 'package:minha_revenda/features/receber/receber_model.dart';
import 'package:minha_revenda/features/vendas/venda_model.dart';

VendaRow titulo(
  int id, {
  int? cliente = 1,
  int? venda = 100,
  String status = 'ABERTA',
  num saldo = 100,
}) => {
  'cd_conta_receber': id,
  'cd_cliente': cliente,
  'cd_venda': venda,
  'tp_status': status,
  'vl_saldo': saldo,
  'dt_emissao': '2020-01-01',
};

void main() {
  const baixa = BaixaReceber(
    titulo: 1,
    saldo: 10000,
    principal: 6000,
    acrescimo: 300,
    desconto: 100,
  );
  test('principal, acrescimo, desconto e valor pago sao distintos', () {
    final t = TotaisReceber.calcular([baixa]);
    expect(t.principal, 6000);
    expect(t.acrescimo, 300);
    expect(t.desconto, 100);
    expect(t.recebido, 6200);
    expect(baixa.toJson(), {
      'cd_conta_receber': 1,
      'vl_baixa': 60,
      'vl_acrescimo': 3,
      'vl_desconto': 1,
    });
  });
  test('baixa nao ultrapassa saldo', () {
    const b = BaixaReceber(titulo: 1, saldo: 100, principal: 101);
    expect(() => b.recebido, throwsFormatException);
  });
  test('valor pago por titulo precisa ser positivo', () {
    const b = BaixaReceber(
      titulo: 1,
      saldo: 100,
      principal: 100,
      desconto: 100,
    );
    expect(() => b.recebido, throwsFormatException);
  });
  test('nao permite desconto ou acrescimo negativo', () {
    const b = BaixaReceber(titulo: 1, saldo: 100, principal: 100, desconto: -1);
    expect(() => b.recebido, throwsFormatException);
  });
  test('totais em centavos e mais de uma forma', () {
    const segunda = BaixaReceber(titulo: 2, saldo: 3335, principal: 3335);
    final t = TotaisReceber.calcular([baixa, segunda]);
    expect(t.recebido, 9535);
    t.validarFormas([
      const FormaReceber(1, 1, 5000),
      const FormaReceber(2, 1, 4535),
    ]);
    expect(
      () => t.validarFormas([const FormaReceber(1, 1, 9534)]),
      throwsFormatException,
    );
  });
  test('forma sem conta ou valor invalido e rejeitada', () {
    expect(() => const FormaReceber(1, 0, 100).toJson(), throwsFormatException);
    expect(() => const FormaReceber(1, 1, 0).toJson(), throwsFormatException);
  });
  test('titulo repetido nao pode ser baixado', () {
    expect(() => TotaisReceber.calcular([baixa, baixa]), throwsFormatException);
  });
  test('agregacao respeita limite monetario', () {
    final linhas = [
      for (var i = 1; i <= 2; i++)
        BaixaReceber(
          titulo: i,
          saldo: limiteCentavosCompra,
          principal: limiteCentavosCompra,
        ),
    ];
    expect(() => TotaisReceber.calcular(linhas), throwsFormatException);
  });
  test('titulo encerrado ou sem saldo nao pode ser selecionado', () {
    expect(tituloRecebivel(titulo(1, status: 'QUITADA')), isFalse);
    expect(tituloRecebivel(titulo(1, status: 'CANCELADA')), isFalse);
    expect(tituloRecebivel(titulo(1, status: 'RENEGOCIADA')), isFalse);
    expect(tituloRecebivel(titulo(1, saldo: 0)), isFalse);
    expect(tituloRecebivel(titulo(1, status: 'VENCIDA')), isTrue);
  });
  test('varias vendas do mesmo cliente, mas nao de outro cliente', () {
    expect(mesmoGrupoReceber(titulo(1), titulo(2, venda: 200)), isTrue);
    expect(mesmoGrupoReceber(titulo(1), titulo(2, cliente: 2)), isFalse);
  });
  test('recebimento anonimo exige mesma venda', () {
    final a = titulo(1, cliente: null);
    expect(mesmoGrupoReceber(a, titulo(2, cliente: null)), isTrue);
    expect(mesmoGrupoReceber(a, titulo(2, cliente: null, venda: 200)), isFalse);
    expect(mesmoGrupoReceber(a, titulo(2, cliente: 1)), isFalse);
  });
  test('data respeita emissao e nao pode ser futura', () {
    validarTitulosReceber([titulo(1)], DateTime.utc(2020, 1, 1));
    expect(
      () => validarTitulosReceber([titulo(1)], DateTime.utc(2019, 12, 31)),
      throwsFormatException,
    );
    expect(
      () => validarTitulosReceber([
        titulo(1),
      ], hojeCompra().add(const Duration(days: 1))),
      throwsFormatException,
    );
  });
  test('taxa liquida deve ser menor que bruto', () {
    expect(taxaLiquidacaoReceber('0,50', 1000), 50);
    expect(() => taxaLiquidacaoReceber('10,00', 1000), throwsFormatException);
    expect(() => taxaLiquidacaoReceber('-0,01', 1000), throwsFormatException);
  });
  test('diferenca negativa em centavos e exibida sem erro', () {
    expect(brlCentavosReceber(-1), 'R\$ -0,01');
    expect(brlCentavosReceber(1), 'R\$ 0,01');
  });
}

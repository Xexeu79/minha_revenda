import 'package:flutter_test/flutter_test.dart';
import 'package:minha_revenda/features/vendas/venda_model.dart';
import 'package:minha_revenda/features/empresa/empresa_acesso.dart';
import 'package:minha_revenda/features/estoque/estoque_model.dart';

void main() {
  const item = ItemVenda(
    produto: 1,
    quantidade: 2,
    preco: 8950,
    atendimento: 'ESTOQUE',
    tipoDesconto: 'PERCENTUAL',
    desconto: 1000,
  );
  final dia = DateTime.utc(2026, 1, 31);

  test('preço confirmado, quantidade e desconto do item', () {
    expect(item.bruto, 17900);
    expect(item.descontoCalculado, 1790);
    expect(item.toJson()['vl_preco_unitario'], 89.5);
    expect(item.toJson()['vl_desconto'], 10);
  });
  test(
    'desconto global aplicado após desconto dos itens e antes do acréscimo',
    () {
      final t = TotaisVenda.calcular([item], 'REAIS', 110, 100);
      expect(t.bruto, 17900);
      expect(t.descontoItens, 1790);
      expect(t.desconto, 110);
      expect(t.total, 16100);
    },
  );
  test('arredondamento percentual segue half up do PostgreSQL', () {
    expect(descontoVenda(105, 'PERCENTUAL', 1000), 11);
  });
  test('rejeita desconto excessivo e líquido zero', () {
    expect(
      () => descontoVenda(100, 'PERCENTUAL', 10001),
      throwsFormatException,
    );
    expect(
      () => TotaisVenda.calcular([item], 'REAIS', 16110, 0),
      throwsFormatException,
    );
  });
  test('rejeita item com quantidade inválida', () {
    const i = ItemVenda(
      produto: 1,
      quantidade: 0,
      preco: 100,
      atendimento: 'ESTOQUE',
    );
    expect(() => i.bruto, throwsFormatException);
  });
  test('à vista gera um título no dia', () {
    final p = parcelasVenda(
      total: 10001,
      data: dia,
      condicao: 'AVISTA',
      entrada: 0,
      quantidade: 1,
      periodicidade: 'AVISTA',
    );
    expect(p.single.data, dia);
    expect(p.single.centavos, 10001);
  });
  test('parcelamento mensal preserva centavos e último dia do mês', () {
    final p = parcelasVenda(
      total: 10001,
      data: dia,
      condicao: 'PARCELADO',
      entrada: 0,
      quantidade: 3,
      periodicidade: 'MENSAL',
      primeiro: dia,
    );
    expect(p.map((p) => p.centavos).toList(), [3333, 3333, 3335]);
    expect(p.map((p) => p.data).toList(), [
      dia,
      DateTime.utc(2026, 2, 28),
      DateTime.utc(2026, 3, 31),
    ]);
  });
  test('entrada mais saldo fiado sem vencimento', () {
    final p = parcelasVenda(
      total: 10000,
      data: dia,
      condicao: 'FIADO',
      entrada: 1000,
      quantidade: 1,
      periodicidade: 'SEM_VENCIMENTO',
    );
    expect(p.first.numero, 0);
    expect(p.last.data, isNull);
    expect(p.last.centavos, 9000);
  });
  test('personalizado exige vencimentos crescentes', () {
    expect(
      () => parcelasVenda(
        total: 100,
        data: dia,
        condicao: 'PARCELADO',
        entrada: 0,
        quantidade: 2,
        periodicidade: 'PERSONALIZADA',
        datas: [dia, dia],
      ),
      throwsFormatException,
    );
  });
  test('parcelas não podem ser menores que um centavo', () {
    expect(
      () => parcelasVenda(
        total: 2,
        data: dia,
        condicao: 'PARCELADO',
        entrada: 0,
        quantidade: 3,
        periodicidade: 'SEMANAL',
        primeiro: dia,
      ),
      throwsFormatException,
    );
  });
  test('perfis respeitam funções administrativas e custo restrito', () {
    expect(vendaGrava(Perfil.consulta), isFalse);
    expect(vendaGrava(Perfil.operador), isTrue);
    expect(vendaAdmin(Perfil.operador), isFalse);
    expect(vendaVeCusto(Perfil.operador), isFalse);
    expect(vendaVeCusto(Perfil.consulta), isTrue);
  });
  test('reserva vencida não oferece liberação manual', () {
    final r = {
      'cd_usuario_cadastro': 'u1',
      'dt_validade': '2026-01-01T12:00:00Z',
    };
    expect(
      podeLiberarReservaEstoque(
        Perfil.admin,
        'u1',
        r,
        agora: DateTime.utc(2026, 1, 2),
      ),
      isFalse,
    );
    expect(
      podeLiberarReservaEstoque(
        Perfil.admin,
        'u1',
        r,
        agora: DateTime.utc(2026, 1, 1),
      ),
      isTrue,
    );
  });
}

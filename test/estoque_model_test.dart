import 'package:flutter_test/flutter_test.dart';
import 'package:minha_revenda/features/empresa/empresa_acesso.dart';
import 'package:minha_revenda/features/estoque/estoque_model.dart';

void main() {
  test('consulta de custo e permissões seguem o banco', () {
    expect(estoqueVeCusto(Perfil.admin), isTrue);
    expect(estoqueVeCusto(Perfil.consulta), isTrue);
    expect(estoqueVeCusto(Perfil.operador), isFalse);
    expect(estoqueAdmin(Perfil.admin), isTrue);
    expect(estoqueAdmin(Perfil.operador), isFalse);
    expect(estoquePodeReservar(Perfil.operador), isTrue);
    expect(estoquePodeReservar(Perfil.consulta), isFalse);
  });

  test('custo médio preserva precisão útil de até oito casas', () {
    expect(custoMedioEstoque(null), '—');
    expect(custoMedioEstoque(89.5), 'R\$ 89,50');
    expect(custoMedioEstoque(59.66666667), 'R\$ 59,66666667');
  });

  test('tipo manual não oferece recebimento ou saída de venda', () {
    expect(
      TipoMovimentoEstoque.values.map((e) => e.codigo),
      isNot(contains('ENTRADA_COMPRA')),
    );
    expect(
      TipoMovimentoEstoque.values.map((e) => e.codigo),
      isNot(contains('SAIDA_VENDA')),
    );
    expect(rotuloMovimentoEstoque('ENTRADA_DEVOLUCAO'), 'Devolução de venda');
  });

  test('custo documentado exigido em saldo inicial e ganho sem saldo', () {
    expect(TipoMovimentoEstoque.saldoInicial.exigeCusto(0), isTrue);
    expect(TipoMovimentoEstoque.ajusteEntrada.exigeCusto(0), isTrue);
    expect(TipoMovimentoEstoque.ajusteEntrada.exigeCusto(2), isFalse);
    expect(TipoMovimentoEstoque.bonificacao.exigeCusto(0), isFalse);
    expect(TipoMovimentoEstoque.brinde.exigeCusto(2), isFalse);
    expect(custoEntradaEstoque('', exige: false), isNull);
    expect(custoEntradaEstoque('0', exige: true), 0);
    expect(custoEntradaEstoque('179,00', exige: true), 179);
    expect(() => custoEntradaEstoque('', exige: true), throwsFormatException);
  });

  test('saída respeita estoque disponível e reservas', () {
    validarMovimentoEstoque(
      tipo: TipoMovimentoEstoque.brinde,
      quantidade: 1,
      fisico: 2,
      disponivel: 1,
      teveMovimento: true,
    );
    expect(
      () => validarMovimentoEstoque(
        tipo: TipoMovimentoEstoque.brinde,
        quantidade: 2,
        fisico: 2,
        disponivel: 1,
        teveMovimento: true,
      ),
      throwsFormatException,
    );
    expect(
      () => validarMovimentoEstoque(
        tipo: TipoMovimentoEstoque.avaria,
        quantidade: 0,
        fisico: 2,
        disponivel: 1,
        teveMovimento: true,
      ),
      throwsFormatException,
    );
  });

  test('saldo inicial não pode repetir e quantidade tem limite', () {
    expect(
      () => validarMovimentoEstoque(
        tipo: TipoMovimentoEstoque.saldoInicial,
        quantidade: 1,
        fisico: 0,
        disponivel: 0,
        teveMovimento: true,
      ),
      throwsFormatException,
    );
    expect(
      () => validarMovimentoEstoque(
        tipo: TipoMovimentoEstoque.bonificacao,
        quantidade: 1,
        fisico: 2147483647,
        disponivel: 2147483647,
        teveMovimento: true,
      ),
      throwsFormatException,
    );
  });

  test('situação de reserva depende de liberação e validade', () {
    final agora = DateTime.utc(2026, 12, 23, 12);
    expect(situacaoReservaEstoque({}, agora), 'Ativa');
    expect(
      situacaoReservaEstoque({'dt_validade': '2026-12-23T12:00:00Z'}, agora),
      'Vencida',
    );
    expect(
      situacaoReservaEstoque({'dt_liberacao': '2026-12-23T11:00:00Z'}, agora),
      'Liberada',
    );
    expect(validadeReservaEstoque('', agora), isNull);
    expect(
      validadeReservaEstoque('23/12/2026 10:00', agora),
      DateTime.utc(2026, 12, 23, 13),
    );
    expect(
      () => validadeReservaEstoque('23/12/2026 09:00', agora),
      throwsFormatException,
    );
  });

  test('liberação manual respeita dono, perfil e vínculo de venda', () {
    final r = <String, dynamic>{
      'cd_usuario_cadastro': 'u1',
      'dt_liberacao': null,
    };
    expect(podeLiberarReservaEstoque(Perfil.admin, 'u2', r), isTrue);
    expect(podeLiberarReservaEstoque(Perfil.operador, 'u1', r), isTrue);
    expect(podeLiberarReservaEstoque(Perfil.operador, 'u2', r), isFalse);
    expect(podeLiberarReservaEstoque(Perfil.consulta, 'u1', r), isFalse);
    expect(
      podeLiberarReservaEstoque(Perfil.admin, 'u1', {...r, 'cd_venda_item': 1}),
      isFalse,
    );
    expect(
      podeLiberarReservaEstoque(Perfil.admin, 'u1', {
        ...r,
        'dt_liberacao': '2026-12-23',
      }),
      isFalse,
    );
  });

  test(
    'inventário aceita zero contado e não altera saldo dos demais produtos',
    () {
      const c = ContagemEstoque(101, 2, 0, 0, null);
      expect(c.diferenca, -2);
      expect(itensInventarioEstoque([c]), [
        {'cd_produto': 101, 'qt_contada': 0},
      ]);
      expect(() => itensInventarioEstoque([c, c]), throwsFormatException);
      expect(() => itensInventarioEstoque([]), throwsFormatException);
    },
  );

  test(
    'inventário impede divergência abaixo de reservas e valida custo de ganho',
    () {
      expect(
        () => const ContagemEstoque(1, 2, 2, 1, null).toJson(),
        throwsFormatException,
      );
      expect(
        () => const ContagemEstoque(1, 0, 0, 1, null).toJson(),
        throwsFormatException,
      );
      expect(
        () => const ContagemEstoque(1, 2, 0, 3, 50).toJson(),
        throwsFormatException,
      );
      expect(const ContagemEstoque(1, 0, 0, 1, 0).toJson(), {
        'cd_produto': 1,
        'qt_contada': 1,
        'vl_custo_entrada_informado': 0,
      });
    },
  );
}

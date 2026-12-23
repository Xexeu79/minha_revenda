import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_revenda/features/empresa/empresa_acesso.dart';
import 'package:minha_revenda/features/relatorios/gerencial_model.dart';
import 'package:minha_revenda/features/relatorios/gerencial_screen.dart';

final hoje = DateTime.utc(2026, 12, 23);
final periodo = PeriodoGerencial.mesAtual(hoje);

// Dados sintéticos para testar o contrato da migration 011, não dados do DEV.
Map<String, dynamic> resposta() => {
  'cd_empresa': 91,
  'dt_inicio': '2026-12-01',
  'dt_fim': '2026-12-23',
  'vendas': {
    'qt_vendas_registradas': 9,
    'vl_vendas_registradas': 900,
    'qt_vendas_canceladas': 1,
    'vl_vendas_canceladas': 100,
  },
  'desempenho': {
    'qt_entregue': 5,
    'qt_devolvida': 1,
    'qt_liquida': 4,
    'vl_mercadorias_entregues': 650,
    'vl_mercadorias_devolvidas': 150,
    'vl_receita_produtos': 500,
  },
  'posicao_atual': {
    'dt_posicao': '2026-12-23',
    'qt_vendas_pendentes': 3,
    'qt_unidades_pendentes': 7,
    'qt_produtos_reposicao': 1,
    'qt_clientes_ativos': 10,
    'qt_produtos_ativos': 20,
  },
  'resultado': <String, Object?>{
    'vl_receita_produtos': '500.00',
    'vl_custo_produtos': 300,
    'vl_lucro_bruto': 200,
    'vl_resultado_financeiro': -3,
    'vl_taxas': 2,
    'vl_despesas': 10,
    'vl_ajustes_estoque': -5,
    'vl_receitas_avulsas_nao_classificadas': 20,
    'vl_resultado_gerencial': 180,
    'pc_margem_bruta': '40.00',
  },
  'caixa': {
    'vl_entradas_brutas': 300,
    'vl_saidas_brutas': 250,
    'vl_saldo_inicial_lancado': 0,
    'vl_recebimentos_liquidos': 200,
    'vl_pagamentos_fornecedor': 100,
    'vl_reembolsos': 60,
    'vl_receitas_avulsas': 20,
    'vl_despesas_avulsas': 10,
    'vl_transferencias_liquidas': 0,
    'vl_variacao_caixa': 50,
    'vl_saldo_abertura': 50,
    'vl_saldo_fechamento': 100,
  },
  'financeiro_atual': {
    'dt_posicao': '2026-12-23',
    'vl_a_receber': 500,
    'vl_receber_vencido': 125,
    'vl_receber_sem_vencimento': 100,
    'vl_a_pagar': 300,
    'vl_pagar_vencido': 20,
    'vl_liquidacoes_pendentes_liquido_previsto': 98,
    'vl_creditos_clientes': 15,
    'vl_saldo_caixa_atual': 735.8,
    'vl_custo_estoque_atual': 200,
  },
  'top_produtos': [
    {
      'cd_produto': 1,
      'nm_produto': 'Produto de teste',
      'qt_liquida': 4,
      'vl_receita_liquida': 500,
    },
    {
      'cd_produto': 2,
      'nm_produto': 'Devolução anterior',
      'qt_liquida': -1,
      'vl_receita_liquida': '-20.00',
    },
  ],
  'top_clientes': [
    {
      'cd_cliente': 1,
      'nm_cliente': 'Cliente de teste',
      'vl_receita_liquida': 500,
    },
  ],
  'despesas_por_categoria': [
    {
      'cd_categoria_despesa': 1,
      'nm_categoria_despesa': 'Embalagens',
      'vl_despesas': 20,
      'vl_estornos': 5,
      'vl_despesa_liquida': 15,
    },
    {
      'cd_categoria_despesa': null,
      'nm_categoria_despesa': 'Sem categoria',
      'vl_despesas': 0,
      'vl_estornos': 5,
      'vl_despesa_liquida': -5,
    },
  ],
};

DashboardGerencial ler(Map<String, dynamic> json) =>
    DashboardGerencial.fromJson(json, empresa: 91, periodo: periodo);

void main() {
  test('Somente ADMIN e CONSULTA podem abrir relatórios', () {
    expect(podeConsultarGerencial(Perfil.admin), isTrue);
    expect(podeConsultarGerencial(Perfil.consulta), isTrue);
    expect(podeConsultarGerencial(Perfil.operador), isFalse);
  });

  test('Mês anterior respeita virada de ano e fevereiro bissexto', () {
    expect(
      PeriodoGerencial.mesAnterior(DateTime.utc(2027, 1, 2)).rotulo,
      '01/12/2026 a 31/12/2026',
    );
    expect(
      PeriodoGerencial.mesAnterior(DateTime.utc(2024, 3, 1)).rotulo,
      '01/02/2024 a 29/02/2024',
    );
  });

  test('Atalhos, ano atual e parâmetros da RPC', () {
    expect(periodo.parametros(91), {
      'p_empresa': 91,
      'p_inicio': '2026-12-01',
      'p_fim': '2026-12-23',
    });
    expect(
      PeriodoGerencial.anoAtual(DateTime.utc(2024, 12, 31)).rotulo,
      '01/01/2024 a 31/12/2024',
    );
  });

  test('Data inválida, futura e intervalo invertido são rejeitados', () {
    for (final par in [
      ('31/02/2026', '23/12/2026'),
      ('01/12/2026', '24/12/2026'),
      ('23/12/2026', '01/12/2026'),
    ]) {
      expect(
        () => PeriodoGerencial.validar(par.$1, par.$2, hoje: hoje),
        throwsFormatException,
      );
    }
  });

  test('Limite inclusivo de 366 dias e período de um único dia', () {
    expect(
      PeriodoGerencial.validar(
        '01/01/2024',
        '31/12/2024',
        hoje: hoje,
      ).fim.difference(DateTime.utc(2024)).inDays,
      365,
    );
    expect(
      () => PeriodoGerencial.validar('01/01/2024', '01/01/2025', hoje: hoje),
      throwsFormatException,
    );
    expect(
      PeriodoGerencial.validar('23/12/2026', '23/12/2026', hoje: hoje).inicio,
      hoje,
    );
  });

  test('Resultado e caixa respeitam valores distintos do banco', () {
    final d = ler(resposta());
    expect(d.resultado['vl_receita_produtos'], 500);
    expect(d.resultado['vl_custo_produtos'], 300);
    expect(d.margem, 40);
    expect(d.resultado['vl_resultado_gerencial'], 180);
    expect(d.caixa['vl_saldo_fechamento'], 100);
    expect(d.financeiro['vl_saldo_caixa_atual'], 735.8);
    expect(d.percentualVencido, 25);
    expect(d.dataPosicao, hoje);
  });

  test(
    'Composição usa deduções e preserva receita avulsa fora do resultado',
    () {
      final d = ler(resposta());
      expect(d.composicaoResultado.map((e) => e.$2), [
        500,
        -300,
        200,
        -3,
        -2,
        -10,
        -5,
        180,
      ]);
      expect(d.resultado['vl_receitas_avulsas_nao_classificadas'], 20);
      expect(d.composicaoResultado.last.$2, 180);
    },
  );

  test('Rankings e categorias preservam ordem, sinais e estornos', () {
    final d = ler(resposta());
    expect(d.produtos.first.nome, 'Produto de teste');
    expect(d.produtos.last.quantidade, -1);
    expect(d.produtos.last.receita, -20);
    expect(d.clientes.single.nome, 'Cliente de teste');
    expect(d.categorias.first.estornos, 5);
    expect(d.categorias.last.liquida, -5);
  });

  test('Margem e percentual vencido indisponíveis não são zero', () {
    final json = resposta();
    json['resultado']['pc_margem_bruta'] = null;
    json['financeiro_atual']['vl_a_receber'] = 0;
    expect(ler(json).margem, isNull);
    expect(ler(json).percentualVencido, isNull);
  });

  test('Recusa empresa ou período diferente do solicitado', () {
    expect(() => ler(resposta()..['cd_empresa'] = 92), throwsFormatException);
    expect(
      () => ler(resposta()..['dt_fim'] = '2026-12-22'),
      throwsFormatException,
    );
  });

  test('Campo ausente, valor inválido ou infinito não viram zero', () {
    final json = resposta();
    json['resultado'].remove('vl_lucro_bruto');
    expect(() => ler(json), throwsFormatException);
    json['resultado']['vl_lucro_bruto'] = 'NaN';
    expect(() => ler(json), throwsFormatException);
    json['resultado']['vl_lucro_bruto'] = 'Infinity';
    expect(() => ler(json), throwsFormatException);
  });

  test('Posições divergentes são rejeitadas', () {
    final json = resposta();
    json['posicao_atual']['dt_posicao'] = '2026-12-22';
    expect(() => ler(json), throwsFormatException);
  });

  test(
    'Listas vazias são válidas e dados da posição atual são preservados',
    () {
      final json = resposta()
        ..['top_produtos'] = []
        ..['top_clientes'] = []
        ..['despesas_por_categoria'] = [];
      final d = ler(json);
      expect(d.produtos, isEmpty);
      expect(d.clientes, isEmpty);
      expect(d.categorias, isEmpty);
      expect(d.financeiro['vl_creditos_clientes'], 15);
    },
  );

  for (final largura in [320.0, 1200.0]) {
    testWidgets('Painel responsivo em ${largura.toInt()} px', (tester) async {
      await tester.binding.setSurfaceSize(Size(largura, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: PainelGerencial(dados: ler(resposta())),
            ),
          ),
        ),
      );
      expect(find.text('Resultado do período'), findsOneWidget);
      expect(find.text('01/12/2026 a 23/12/2026'), findsOneWidget);
      expect(find.text('Posição atual'), findsOneWidget);
      expect(find.text('R\$ 735,80'), findsOneWidget);
      final cartao = find.byKey(
        const ValueKey('indicador-Resultado gerencial'),
      );
      expect(
        tester.widget<Card>(cartao).color,
        Theme.of(tester.element(cartao)).colorScheme.primaryContainer,
      );
      expect(find.text('R\$ -0,00'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Painel sem registros e margem nula não gera erro', (
    tester,
  ) async {
    final json = resposta()
      ..['top_produtos'] = []
      ..['top_clientes'] = []
      ..['despesas_por_categoria'] = [];
    json['resultado']['pc_margem_bruta'] = null;
    for (final campo in (json['resultado'] as Map).keys.toList()) {
      if (campo != 'pc_margem_bruta') {
        json['resultado'][campo] = 0;
      }
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: PainelGerencial(dados: ler(json))),
        ),
      ),
    );
    expect(find.text('Sem registros no período.'), findsNWidgets(2));
    expect(find.text('Nenhuma despesa avulsa no período.'), findsOneWidget);
    expect(find.text('Margem bruta: —'), findsOneWidget);
    final cartao = find.byKey(const ValueKey('indicador-Resultado gerencial'));
    expect(tester.widget<Card>(cartao).color, isNull);
    expect(find.text('R\$ -0,00'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Prejuízo tem destaque de erro e zero não tem sinal', (
    tester,
  ) async {
    final json = resposta();
    json['resultado']['vl_custo_produtos'] = 699;
    json['resultado']['vl_lucro_bruto'] = -199;
    json['resultado']['vl_taxas'] = -0.0;
    json['resultado']['vl_resultado_gerencial'] = -217;
    json['resultado']['pc_margem_bruta'] = -39.8;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: PainelGerencial(dados: ler(json))),
        ),
      ),
    );
    final cartao = find.byKey(const ValueKey('indicador-Resultado gerencial'));
    expect(
      tester.widget<Card>(cartao).color,
      Theme.of(tester.element(cartao)).colorScheme.errorContainer,
    );
    expect(find.text('R\$ -217,00'), findsNWidgets(2));
    expect(find.text('R\$ -0,00'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

import '../compras/compra_model.dart';
import '../empresa/empresa_acesso.dart';

bool podeConsultarGerencial(Perfil perfil) =>
    perfil == Perfil.admin || perfil == Perfil.consulta;

class PeriodoGerencial {
  const PeriodoGerencial._(this.inicio, this.fim);
  final DateTime inicio, fim;

  factory PeriodoGerencial.validar(
    String inicio,
    String fim, {
    DateTime? hoje,
  }) {
    final a = dataCompra(inicio);
    final b = dataCompra(fim);
    if (a.isAfter(b)) {
      throw const FormatException(
        'A data inicial deve ser anterior ou igual à final.',
      );
    }
    if (b.isAfter(hoje ?? hojeCompra())) {
      throw const FormatException('O período não pode incluir datas futuras.');
    }
    if (b.difference(a).inDays > 365) {
      throw const FormatException('Selecione no máximo 366 dias.');
    }
    return PeriodoGerencial._(a, b);
  }

  factory PeriodoGerencial.mesAtual(DateTime hoje) => PeriodoGerencial.validar(
    textoDataCompra(DateTime.utc(hoje.year, hoje.month)),
    textoDataCompra(hoje),
    hoje: hoje,
  );

  factory PeriodoGerencial.mesAnterior(DateTime hoje) =>
      PeriodoGerencial.validar(
        textoDataCompra(DateTime.utc(hoje.year, hoje.month - 1)),
        textoDataCompra(DateTime.utc(hoje.year, hoje.month, 0)),
        hoje: hoje,
      );

  factory PeriodoGerencial.anoAtual(DateTime hoje) => PeriodoGerencial.validar(
    textoDataCompra(DateTime.utc(hoje.year)),
    textoDataCompra(hoje),
    hoje: hoje,
  );

  String get rotulo => '${textoDataCompra(inicio)} a ${textoDataCompra(fim)}';

  Map<String, dynamic> parametros(int empresa) => {
    'p_empresa': empresa,
    'p_inicio': isoCompra(inicio),
    'p_fim': isoCompra(fim),
  };
}

Map<String, dynamic> _objeto(Object? valor) {
  if (valor is! Map) {
    throw const FormatException('Resposta gerencial inválida.');
  }
  return Map<String, dynamic>.from(valor);
}

num _numero(Object? valor) {
  final n = num.tryParse(valor.toString());
  if (n == null || !n.isFinite) {
    throw const FormatException('Indicador gerencial inválido.');
  }
  return n;
}

String _nome(Object? valor) {
  if (valor is! String || valor.trim().isEmpty) {
    throw const FormatException('Identificação gerencial inválida.');
  }
  return valor;
}

DateTime _data(Object? valor) {
  final d = DateTime.tryParse(valor.toString());
  if (d == null || isoCompra(d) != valor) {
    throw const FormatException('Data gerencial inválida.');
  }
  return DateTime.utc(d.year, d.month, d.day);
}

// Os indicadores vêm diretamente do banco. Campos ausentes não viram zero.
Map<String, num> _indicadores(Map<String, dynamic> json, List<String> campos) =>
    Map<String, num>.unmodifiable({
      for (final campo in campos) campo: _numero(json[campo]),
    });

List<T> _lista<T>(Object? valor, T Function(Map<String, dynamic>) converter) {
  if (valor is! List) {
    throw const FormatException('Lista gerencial inválida.');
  }
  return List<T>.unmodifiable(valor.map((item) => converter(_objeto(item))));
}

class RankingGerencial {
  const RankingGerencial(this.nome, this.receita, {this.quantidade});
  final String nome;
  final num receita;
  final num? quantidade;

  factory RankingGerencial.produto(Map<String, dynamic> json) =>
      RankingGerencial(
        _nome(json['nm_produto']),
        _numero(json['vl_receita_liquida']),
        quantidade: _numero(json['qt_liquida']),
      );

  factory RankingGerencial.cliente(Map<String, dynamic> json) =>
      RankingGerencial(
        _nome(json['nm_cliente']),
        _numero(json['vl_receita_liquida']),
      );
}

class DespesaGerencial {
  const DespesaGerencial(this.nome, this.despesas, this.estornos, this.liquida);
  final String nome;
  final num despesas, estornos, liquida;

  factory DespesaGerencial.fromJson(Map<String, dynamic> json) =>
      DespesaGerencial(
        _nome(json['nm_categoria_despesa']),
        _numero(json['vl_despesas']),
        _numero(json['vl_estornos']),
        _numero(json['vl_despesa_liquida']),
      );
}

class DashboardGerencial {
  const DashboardGerencial._({
    required this.periodo,
    required this.dataPosicao,
    required this.vendas,
    required this.desempenho,
    required this.posicao,
    required this.resultado,
    required this.margem,
    required this.caixa,
    required this.financeiro,
    required this.produtos,
    required this.clientes,
    required this.categorias,
  });

  final PeriodoGerencial periodo;
  final DateTime dataPosicao;
  final Map<String, num> vendas,
      desempenho,
      posicao,
      resultado,
      caixa,
      financeiro;
  final num? margem;
  final List<RankingGerencial> produtos, clientes;
  final List<DespesaGerencial> categorias;

  factory DashboardGerencial.fromJson(
    Map<String, dynamic> json, {
    required int empresa,
    required PeriodoGerencial periodo,
  }) {
    if (_numero(json['cd_empresa']) != empresa ||
        _data(json['dt_inicio']) != periodo.inicio ||
        _data(json['dt_fim']) != periodo.fim) {
      throw const FormatException('Empresa ou período da resposta divergente.');
    }
    final r = _objeto(json['resultado']);
    final f = _objeto(json['financeiro_atual']);
    final p = _objeto(json['posicao_atual']);
    final dataPosicao = _data(f['dt_posicao']);
    if (_data(p['dt_posicao']) != dataPosicao ||
        !r.containsKey('pc_margem_bruta')) {
      throw const FormatException('Posição ou margem gerencial inválida.');
    }
    return DashboardGerencial._(
      periodo: periodo,
      dataPosicao: dataPosicao,
      vendas: _indicadores(_objeto(json['vendas']), [
        'qt_vendas_registradas',
        'vl_vendas_registradas',
        'qt_vendas_canceladas',
        'vl_vendas_canceladas',
      ]),
      desempenho: _indicadores(_objeto(json['desempenho']), [
        'qt_entregue',
        'qt_devolvida',
        'qt_liquida',
        'vl_mercadorias_entregues',
        'vl_mercadorias_devolvidas',
        'vl_receita_produtos',
      ]),
      posicao: _indicadores(p, [
        'qt_vendas_pendentes',
        'qt_unidades_pendentes',
        'qt_produtos_reposicao',
        'qt_clientes_ativos',
        'qt_produtos_ativos',
      ]),
      resultado: _indicadores(r, [
        'vl_receita_produtos',
        'vl_custo_produtos',
        'vl_lucro_bruto',
        'vl_resultado_financeiro',
        'vl_taxas',
        'vl_despesas',
        'vl_ajustes_estoque',
        'vl_receitas_avulsas_nao_classificadas',
        'vl_resultado_gerencial',
      ]),
      margem: r['pc_margem_bruta'] == null
          ? null
          : _numero(r['pc_margem_bruta']),
      caixa: _indicadores(_objeto(json['caixa']), [
        'vl_entradas_brutas',
        'vl_saidas_brutas',
        'vl_saldo_inicial_lancado',
        'vl_recebimentos_liquidos',
        'vl_pagamentos_fornecedor',
        'vl_reembolsos',
        'vl_receitas_avulsas',
        'vl_despesas_avulsas',
        'vl_transferencias_liquidas',
        'vl_variacao_caixa',
        'vl_saldo_abertura',
        'vl_saldo_fechamento',
      ]),
      financeiro: _indicadores(f, [
        'vl_a_receber',
        'vl_receber_vencido',
        'vl_receber_sem_vencimento',
        'vl_a_pagar',
        'vl_pagar_vencido',
        'vl_liquidacoes_pendentes_liquido_previsto',
        'vl_creditos_clientes',
        'vl_saldo_caixa_atual',
        'vl_custo_estoque_atual',
      ]),
      produtos: _lista(json['top_produtos'], RankingGerencial.produto),
      clientes: _lista(json['top_clientes'], RankingGerencial.cliente),
      categorias: _lista(
        json['despesas_por_categoria'],
        DespesaGerencial.fromJson,
      ),
    );
  }

  // A inadimplência exibida é apenas a fração vencida do saldo em aberto.
  num? get percentualVencido {
    final receber = financeiro['vl_a_receber']!;
    return receber > 0
        ? financeiro['vl_receber_vencido']! / receber * 100
        : null;
  }

  // Sinais expressam a contribuição ao resultado, e não o movimento de caixa.
  List<(String, num)> get composicaoResultado => [
    ('Receita líquida de produtos', resultado['vl_receita_produtos']!),
    ('Custo dos produtos (dedução)', -resultado['vl_custo_produtos']!),
    ('Lucro bruto', resultado['vl_lucro_bruto']!),
    ('Resultado financeiro', resultado['vl_resultado_financeiro']!),
    ('Taxas efetivas (dedução)', -resultado['vl_taxas']!),
    ('Despesas avulsas (dedução)', -resultado['vl_despesas']!),
    ('Ajustes de estoque', resultado['vl_ajustes_estoque']!),
    ('Resultado gerencial', resultado['vl_resultado_gerencial']!),
  ];
}

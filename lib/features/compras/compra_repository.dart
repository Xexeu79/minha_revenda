import 'package:supabase_flutter/supabase_flutter.dart';

import '../empresa/empresa_acesso.dart';
import 'compra_model.dart';

class CompraPagina {
  const CompraPagina(this.rows, this.proxima);
  final List<CompraRow> rows;
  final bool proxima;
}

class CompraDetalhe {
  const CompraDetalhe(
    this.compra,
    this.resumo,
    this.itens,
    this.parcelas,
    this.entregas,
    this.entregaItens,
    this.pagamentos,
    this.pagamentoItens,
  );
  final CompraRow compra, resumo;
  final List<CompraRow> itens,
      parcelas,
      entregas,
      entregaItens,
      pagamentos,
      pagamentoItens;
}

class CompraRepository {
  const CompraRepository(this.client, this.empresa, this.usuario);
  final SupabaseClient client;
  final EmpresaAcesso empresa;
  final String usuario;
  static const pagina = 25;
  void _sessao({bool gravar = false, bool admin = false}) {
    if (client.auth.currentUser?.id != usuario ||
        (gravar && !compraPodeGravar(empresa.perfil)) ||
        (admin && !compraPodeEstornar(empresa.perfil))) {
      throw StateError('Sessão ou acesso indisponível.');
    }
  }

  Future<CompraPagina> listar({
    required int indice,
    required bool somenteAbertas,
    int? fornecedor,
    String? situacao,
  }) async {
    _sessao();
    var q = client
        .from('vw_compra_resumo')
        .select(
          'cd_compra,cd_fornecedor,dt_compra,vl_total,vl_saldo_a_pagar,vl_baixado,qt_recebida,qt_pendente,tp_recebimento,dt_cancelamento',
        )
        .eq('cd_empresa', empresa.codigo);
    if (somenteAbertas) q = q.gt('vl_saldo_a_pagar', 0);
    if (fornecedor != null) q = q.eq('cd_fornecedor', fornecedor);
    if (situacao != null) q = q.eq('tp_recebimento', situacao);
    final start = indice * pagina;
    final rows = await q
        .order('dt_compra', ascending: false)
        .order('cd_compra', ascending: false)
        .range(start, start + pagina);
    _sessao();
    return CompraPagina(
      rows.take(pagina).map((r) => CompraRow.from(r)).toList(),
      rows.length > pagina,
    );
  }

  Future<List<CompraRow>> _todos(
    String tabela,
    String colunas,
    String ordem, {
    Map<String, Object> filtros = const {},
  }) async {
    _sessao();
    const limite = 100;
    final resultado = <CompraRow>[];
    for (var offset = 0; ; offset += limite) {
      _sessao();
      var q = client
          .from(tabela)
          .select(colunas)
          .eq('cd_empresa', empresa.codigo);
      for (final f in filtros.entries) {
        q = q.eq(f.key, f.value);
      }
      final rows = await q.order(ordem).range(offset, offset + limite - 1);
      resultado.addAll(rows.map((r) => CompraRow.from(r)));
      if (rows.length < limite) break;
    }
    _sessao();
    return resultado;
  }

  Future<List<CompraRow>> opcoes(String tipo) {
    if (![
      'fornecedor',
      'produto',
      'conta_financeira',
      'forma_pagamento',
    ].contains(tipo)) {
      throw ArgumentError('Cadastro inválido.');
    }
    return _todos(tipo, 'cd_$tipo,nm_$tipo,sn_ativo', 'cd_$tipo');
  }

  Future<CompraDetalhe> detalhe(int id) async {
    _sessao();
    final compra = await client
        .from('compra')
        .select(
          'cd_compra,cd_fornecedor,dt_compra,nr_pedido,nr_nota_fiscal,ds_observacao,vl_bruto,vl_desconto,vl_frete,vl_acrescimo_financeiro,vl_total,dt_cancelamento,ds_motivo_cancelamento,cd_operacao',
        )
        .eq('cd_empresa', empresa.codigo)
        .eq('cd_compra', id)
        .single();
    final resumo = await client
        .from('vw_compra_resumo')
        .select()
        .eq('cd_empresa', empresa.codigo)
        .eq('cd_compra', id)
        .single();
    final filtros = <String, Object>{'cd_compra': id};
    final itens = await _todos(
      'vw_compra_item_recebimento',
      'cd_compra_item,cd_produto,qt_produto,vl_custo_total,qt_recebida,qt_pendente,vl_custo_recebido',
      'cd_compra_item',
      filtros: filtros,
    );
    final valores = await _todos(
      'compra_item',
      'cd_compra_item,nr_item,vl_unitario,vl_bruto,vl_desconto_rateado,vl_frete_rateado',
      'cd_compra_item',
      filtros: filtros,
    );
    final porItem = {for (final i in valores) i['cd_compra_item']: i};
    for (final i in itens) {
      i.addAll(porItem[i['cd_compra_item']] ?? {});
    }
    final parcelas = await _todos(
      'vw_compra_parcela_saldo',
      'cd_compra_parcela,nr_parcela,dt_vencimento,vl_parcela,vl_baixado,vl_saldo,tp_situacao',
      'nr_parcela',
      filtros: filtros,
    );
    final entregas = await _todos(
      'compra_recebimento',
      'cd_compra_recebimento,dt_recebimento,ds_observacao,cd_operacao',
      'cd_compra_recebimento',
      filtros: filtros,
    );
    final entregaItens = await _todos(
      'compra_recebimento_item',
      'cd_compra_recebimento_item,cd_compra_recebimento,cd_compra_item,qt_recebida,vl_custo_recebido',
      'cd_compra_recebimento_item',
      filtros: filtros,
    );
    // Só pagamentos que atingem parcelas desta compra. Busca por parcela
    // em lotes para evitar URL excessiva e não depender de joins implícitos.
    final ids = parcelas.map((p) => p['cd_compra_parcela'] as Object).toList();
    final pagamentoItens = await _porIds(
      'pagamento_item',
      'cd_pagamento_item,cd_pagamento,cd_compra_parcela,vl_baixa,vl_acrescimo,vl_desconto,vl_pago',
      'cd_compra_parcela',
      ids,
      'cd_pagamento_item',
    );
    final pagamentoIds = pagamentoItens
        .map((p) => p['cd_pagamento'] as Object)
        .toSet()
        .toList();
    final pagamentos = await _porIds(
      'pagamento',
      'cd_pagamento,cd_fornecedor,cd_conta_financeira,cd_forma_pagamento,dt_pagamento,vl_baixa,vl_acrescimo,vl_desconto,vl_pagamento,cd_caixa_movimento_estorno,ds_observacao,cd_operacao',
      'cd_pagamento',
      pagamentoIds,
      'cd_pagamento',
    );
    _sessao();
    return CompraDetalhe(
      CompraRow.from(compra),
      CompraRow.from(resumo),
      itens,
      parcelas,
      entregas,
      entregaItens,
      pagamentos.reversed.toList(),
      pagamentoItens,
    );
  }

  Future<List<CompraRow>> _porIds(
    String tabela,
    String colunas,
    String campo,
    List<Object> ids,
    String ordem,
  ) async {
    final resultado = <CompraRow>[];
    for (var i = 0; i < ids.length; i += 30) {
      final lote = ids.skip(i).take(30).toList();
      for (var offset = 0; ; offset += 100) {
        _sessao();
        final rows = await client
            .from(tabela)
            .select(colunas)
            .eq('cd_empresa', empresa.codigo)
            .inFilter(campo, lote)
            .order(ordem)
            .range(offset, offset + 99);
        resultado.addAll(rows.map((r) => CompraRow.from(r)));
        if (rows.length < 100) break;
      }
    }
    return resultado;
  }

  Future<int> _rpc(
    String funcao,
    CompraRow argumentos, {
    bool admin = false,
  }) async {
    _sessao(gravar: true, admin: admin);
    final resposta = await client.rpc(
      funcao,
      params: {...argumentos, 'p_empresa': empresa.codigo},
    );
    _sessao();
    return int.parse(resposta.toString());
  }

  Future<int> registrarCompra(CompraRow dados) =>
      _rpc('fn_registrar_compra', dados);
  Future<int> receber(
    int id,
    DateTime data,
    List<CompraRow> itens,
    String op,
    String? obs,
  ) => _rpc('fn_registrar_recebimento_compra', {
    'p_compra': id,
    'p_data': isoCompra(data),
    'p_itens': itens,
    'p_operacao': op,
    'p_obs': obs,
  });
  Future<int> pagar(
    int fornecedor,
    int conta,
    int? forma,
    DateTime data,
    List<CompraRow> itens,
    String op,
    String? obs,
  ) => _rpc('fn_registrar_pagamento_fornecedor', {
    'p_fornecedor': fornecedor,
    'p_conta': conta,
    'p_forma': forma,
    'p_data': isoCompra(data),
    'p_itens': itens,
    'p_operacao': op,
    'p_obs': obs,
  });
  Future<int> cancelar(int id, String motivo) => _rpc('fn_cancelar_compra', {
    'p_compra': id,
    'p_motivo': motivo,
  }, admin: true);
  Future<int> estornar(
    int pagamento,
    DateTime data,
    String motivo,
    String op,
  ) => _rpc('fn_estornar_pagamento_fornecedor', {
    'p_pagamento': pagamento,
    'p_data': isoCompra(data),
    'p_motivo': motivo,
    'p_operacao': op,
  }, admin: true);
  Future<void> criarConta(String nome, String tipo) async {
    _sessao(gravar: true, admin: true);
    await client
        .from('conta_financeira')
        .insert({
          'cd_empresa': empresa.codigo,
          'nm_conta_financeira': nome.trim(),
          'tp_conta': tipo,
          'sn_ativo': true,
        })
        .select('cd_conta_financeira')
        .single();
    _sessao();
  }
}

String mensagemCompra(Object e) {
  if (e is FormatException) return e.message;
  if (e is PostgrestException) {
    switch (e.code) {
      case '42501':
        return 'Acesso negado para esta operação.';
      case '23505':
        return 'Operação ou cadastro duplicado. Atualize e confira o histórico antes de repetir.';
      case '23514':
      case '23503':
      case '22003':
      case '22P02':
        return 'O banco rejeitou a operação. Confira datas, saldos, itens, parcelas e cadastros ativos.';
      case 'PGRST106':
      case 'PGRST202':
      case 'PGRST205':
        return 'Objeto indisponível na API. Confira exposição do schema revenda e funções necessárias.';
    }
  }
  return 'Não foi possível confirmar a operação. Atualize e confira o histórico antes de repetir.';
}

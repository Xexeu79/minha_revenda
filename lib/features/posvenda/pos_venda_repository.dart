import 'package:supabase_flutter/supabase_flutter.dart';

import '../empresa/empresa_acesso.dart';
import '../receber/receber_confirmacao.dart';
import '../receber/receber_model.dart';
import '../receber/receber_repository.dart';
import '../vendas/venda_model.dart';
import '../vendas/venda_repository.dart';

enum ModuloPosVenda { vendas, devolucoes, renegociacoes }

class PosVendaRepository {
  PosVendaRepository(
    SupabaseClient client,
    EmpresaAcesso empresa,
    String usuario,
  ) : receber = ReceberRepository(client, empresa, usuario);
  final ReceberRepository receber;
  VendaRepository get api => receber.api;
  bool get admin => vendaAdmin(api.empresa.perfil);

  // Pendências são conservadas durante a sessão do módulo.
  final Map<String, OperacaoPosVenda> pendencias = {};

  Future<List<VendaRow>> listar(
    ModuloPosVenda modulo,
    int pagina,
    int? cliente,
    int? codigo,
    bool comCredito,
  ) async {
    api.sessao();
    final (tabela, campo) = switch (modulo) {
      ModuloPosVenda.vendas => ('vw_venda_devolucao_resumo', 'cd_venda'),
      ModuloPosVenda.devolucoes => (
        'vw_devolucao_credito_saldo',
        'cd_devolucao',
      ),
      ModuloPosVenda.renegociacoes => (
        'renegociacao_cliente',
        'cd_renegociacao',
      ),
    };
    var q = api.client
        .from(tabela)
        .select()
        .eq('cd_empresa', api.empresa.codigo);
    if (cliente == 0) {
      q = q.isFilter('cd_cliente', null);
    } else if (cliente != null) {
      q = q.eq('cd_cliente', cliente);
    }
    if (codigo != null) {
      q = q.eq(campo, codigo);
    }
    if (modulo == ModuloPosVenda.vendas) {
      q = q.gt('qt_entregue_liquida', 0);
    }
    if (modulo == ModuloPosVenda.devolucoes && comCredito) {
      q = q.gt('vl_saldo_credito', 0);
    }
    final rows = await q
        .order(campo, ascending: false)
        .range(pagina * 25, pagina * 25 + 25);
    api.sessao();
    return rows.map((r) => VendaRow.from(r)).toList();
  }

  Future<VendaRow> _unico(String tabela, String campo, int id) async {
    final rows = await api.todos(tabela, '*', campo, filtros: {campo: id});
    if (rows.length != 1) {
      throw StateError('Registro indisponível.');
    }
    return rows.single;
  }

  Future<List<VendaRow>> _lote(
    String tabela,
    String colunas,
    String campo,
    Iterable<int> ids,
    String ordem,
  ) async {
    final lista = ids.toSet().toList();
    final resultado = <VendaRow>[];
    for (var i = 0; i < lista.length; i += 50) {
      final bloco = lista.skip(i).take(50).toList();
      for (var offset = 0; ; offset += 100) {
        api.sessao();
        final rows = await api.client
            .from(tabela)
            .select(colunas)
            .eq('cd_empresa', api.empresa.codigo)
            .inFilter(campo, bloco)
            .order(ordem)
            .range(offset, offset + 99);
        resultado.addAll(rows.map((r) => VendaRow.from(r)));
        if (rows.length < 100) {
          break;
        }
      }
    }
    api.sessao();
    return resultado;
  }

  Future<VendaRow> venda(int id) async {
    final f = <String, Object>{'cd_venda': id};
    final v = await _unico('venda', 'cd_venda', id);
    final entregas = await api.todos(
      'venda_entrega',
      'cd_venda_entrega,dt_entrega',
      'cd_venda_entrega',
      filtros: f,
    );
    final itens = await api.todos(
      'venda_item',
      'cd_venda_item,cd_produto',
      'cd_venda_item',
      filtros: f,
    );
    final linhas = await api.todos(
      'venda_entrega_item',
      'cd_venda_entrega_item,cd_venda_entrega,cd_venda_item,qt_entregue,vl_receita_liquida',
      'cd_venda_entrega_item',
      filtros: f,
    );
    final produtos = await _lote(
      'produto',
      'cd_produto,nm_produto',
      'cd_produto',
      itens.map((r) => idVenda(r['cd_produto'])),
      'cd_produto',
    );
    final porProduto = {
      for (final p in produtos) idVenda(p['cd_produto']): p['nm_produto'],
    };
    final porItem = {
      for (final i in itens)
        idVenda(i['cd_venda_item']): porProduto[idVenda(i['cd_produto'])],
    };
    final porEntrega = {
      for (final e in entregas) idVenda(e['cd_venda_entrega']): e['dt_entrega'],
    };
    final anteriores = await _lote(
      'devolucao_venda_item',
      'cd_venda_entrega_item,qt_devolvida,cd_devolucao_item',
      'cd_venda_entrega_item',
      linhas.map((r) => idVenda(r['cd_venda_entrega_item'])),
      'cd_devolucao_item',
    );
    final quantidades = <int, int>{};
    for (final r in anteriores) {
      final k = idVenda(r['cd_venda_entrega_item']);
      quantidades.update(
        k,
        (n) => n + idVenda(r['qt_devolvida']),
        ifAbsent: () => idVenda(r['qt_devolvida']),
      );
    }
    final devolucoes = await api.todos(
      'devolucao_venda',
      '*',
      'cd_devolucao',
      filtros: f,
    );
    final titulos = await api.todos(
      'vw_conta_receber_saldo',
      '*',
      'cd_conta_receber',
      filtros: f,
    );
    return {
      ...v,
      'linhas': <VendaRow>[
        for (final r in linhas)
          {
            ...r,
            'nm_produto':
                porItem[idVenda(r['cd_venda_item'])] ??
                'Produto #${r['cd_venda_item']}',
            'dt_entrega': porEntrega[idVenda(r['cd_venda_entrega'])],
            'qt_devolvida':
                quantidades[idVenda(r['cd_venda_entrega_item'])] ?? 0,
          },
      ],
      'devolucoes': devolucoes,
      'titulos': titulos,
    };
  }

  Future<VendaRow> devolucao(int id) async {
    final f = <String, Object>{'cd_devolucao': id};
    final d = await _unico('devolucao_venda', 'cd_devolucao', id);
    final s = await _unico('vw_devolucao_credito_saldo', 'cd_devolucao', id);
    final itens = await api.todos(
      'devolucao_venda_item',
      '*',
      'cd_devolucao_item',
      filtros: f,
    );
    // Nomes de produtos através dos IDs das entregas originais.
    final v = await venda(idVenda(d['cd_venda']));
    final linhas = v['linhas'] as List<VendaRow>;
    final porEntrega = {
      for (final r in linhas)
        idVenda(r['cd_venda_entrega_item']): r['nm_produto'],
    };
    return {
      ...d,
      ...s,
      'itens': <VendaRow>[
        for (final r in itens)
          {...r, 'nm_produto': porEntrega[idVenda(r['cd_venda_entrega_item'])]},
      ],
      'abatimentos': await api.todos(
        'devolucao_abatimento',
        '*',
        'cd_devolucao_abatimento',
        filtros: f,
      ),
      'movimentos': await api.todos(
        'devolucao_credito_movimento',
        '*',
        'cd_devolucao_credito_movimento',
        filtros: f,
      ),
    };
  }

  Future<List<VendaRow>> titulos(int cliente) async {
    final rows = await api.todos(
      'vw_conta_receber_saldo',
      '*',
      'cd_conta_receber',
      filtros: {'cd_cliente': cliente},
    );
    return rows.where(tituloRecebivel).toList();
  }

  Future<VendaRow> renegociacao(int id) async {
    final f = <String, Object>{'cd_renegociacao': id};
    return {
      ...await _unico('renegociacao_cliente', 'cd_renegociacao', id),
      'originais': await api.todos(
        'renegociacao_cliente_item',
        '*',
        'cd_renegociacao_item',
        filtros: f,
      ),
      'novos': await api.todos(
        'vw_conta_receber_saldo',
        '*',
        'nr_parcela',
        filtros: f,
      ),
    };
  }

  Future<int?> consultar(OperacaoPosVenda op) async {
    final rows = await api.todos(
      op.tabela,
      op.campo,
      op.campo,
      filtros: {'cd_operacao': op.chave, op.escopoCampo: op.escopoId},
    );
    return rows.isEmpty ? null : idVenda(rows.single[op.campo]);
  }

  Future<int> registrar(OperacaoPosVenda op) async {
    api.sessao(grava: true, admin: true);
    if (pendencias.containsKey(op.escopo)) {
      throw StateError('Existe operação pendente de conferência.');
    }
    final existente = await consultar(op);
    if (existente != null) {
      return existente;
    }
    return executarComConfirmacaoReceber(
      executar: () => api.rpc(op.funcao, op.args, admin: true),
      consultar: () => consultar(op),
    );
  }
}

class OperacaoPosVenda {
  const OperacaoPosVenda({
    required this.funcao,
    required this.tabela,
    required this.campo,
    required this.escopoCampo,
    required this.escopoId,
    required this.args,
  });
  final String funcao, tabela, campo, escopoCampo;
  final int escopoId;
  final VendaRow args;
  String get chave => args['p_operacao'] as String;
  String get escopo => '$escopoCampo:$escopoId';
}

bool rejeicaoPosVenda(Object e) =>
    (e is PostgrestException &&
    [
      '23514',
      '42501',
      '22P02',
      '22003',
      '40001',
      '40P01',
      'PGRST202',
      'PGRST205',
      'PGRST106',
    ].contains(e.code));

String mensagemPosVenda(Object e) => mensagemVenda(e);

import 'package:supabase_flutter/supabase_flutter.dart';

import '../empresa/empresa_acesso.dart';
import 'venda_model.dart';

class VendaRepository {
  const VendaRepository(this.client, this.empresa, this.usuario);
  final SupabaseClient client;
  final EmpresaAcesso empresa;
  final String usuario;

  void sessao({bool grava = false, bool admin = false}) {
    if (client.auth.currentUser?.id != usuario ||
        (grava && !vendaGrava(empresa.perfil)) ||
        (admin && !vendaAdmin(empresa.perfil))) {
      throw StateError('Sessão ou permissão indisponível.');
    }
  }

  Future<List<VendaRow>> todos(
    String tabela,
    String colunas,
    String ordem, {
    Map<String, Object> filtros = const {},
  }) async {
    final arr = <VendaRow>[];
    for (var offset = 0; ; offset += 100) {
      sessao();
      var q = client
          .from(tabela)
          .select(colunas)
          .eq('cd_empresa', empresa.codigo);
      for (final f in filtros.entries) {
        q = q.eq(f.key, f.value);
      }
      final rows = await q.order(ordem).range(offset, offset + 99);
      arr.addAll(rows.map((r) => VendaRow.from(r)));
      if (rows.length < 100) break;
    }
    sessao();
    return arr;
  }

  Future<List<VendaRow>> listar(int pagina, String? situacao) async {
    sessao();
    var q = client
        .from('vw_venda_resumo')
        .select()
        .eq('cd_empresa', empresa.codigo);
    if (situacao != null) q = q.eq('tp_entrega', situacao);
    final rows = await q
        .order('cd_venda', ascending: false)
        .range(pagina * 25, pagina * 25 + 25);
    sessao();
    return rows.map((r) => VendaRow.from(r)).toList();
  }

  Future<List<VendaRow>> clientes() =>
      todos('cliente', 'cd_cliente,nm_cliente,sn_ativo', 'cd_cliente');

  Future<List<VendaRow>> produtos() async {
    final rows = await todos(
      'produto',
      'cd_produto,nm_produto,sn_ativo,sn_permite_encomenda',
      'cd_produto',
    );
    final precos = await todos(
      'vw_produto_preco_vigente',
      'cd_produto,vl_preco_vigente,tp_preco',
      'cd_produto',
    );
    final estoque = await todos(
      'vw_estoque_disponivel',
      'cd_produto,qt_fisico,qt_disponivel',
      'cd_produto',
    );
    final p = {for (final x in precos) x['cd_produto']: x};
    final e = {for (final x in estoque) x['cd_produto']: x};
    return [
      for (final r in rows)
        {...r, ...?p[r['cd_produto']], ...?e[r['cd_produto']]},
    ];
  }

  Future<VendaRow> detalhe(int id) async {
    final filtros = <String, Object>{'cd_venda': id};
    final v = await todos('venda', '*', 'cd_venda', filtros: filtros);
    if (v.length != 1) throw StateError('Venda indisponível.');
    final res = await todos(
      'vw_venda_resumo',
      '*',
      'cd_venda',
      filtros: filtros,
    );
    final itens = await todos('venda_item', '*', 'nr_item', filtros: filtros);
    final status = await todos(
      'vw_venda_item_resumo',
      '*',
      'nr_item',
      filtros: filtros,
    );
    final pos = {for (final r in status) r['cd_venda_item']: r};
    final fin = await todos(
      'vw_venda_financeiro',
      '*',
      'cd_venda',
      filtros: filtros,
    );
    final parcelas = await todos(
      'vw_conta_receber_saldo',
      'cd_conta_receber,nr_parcela,tp_parcela,dt_vencimento,vl_parcela,vl_saldo,tp_status',
      'cd_conta_receber',
      filtros: filtros,
    );
    final entregas = await todos(
      'venda_entrega',
      'cd_venda_entrega,dt_entrega,cd_operacao,ds_observacao',
      'cd_venda_entrega',
      filtros: filtros,
    );
    final auth = await todos(
      'vw_venda_autorizacao_disponivel',
      '*',
      'cd_venda_autorizacao',
      filtros: filtros,
    );
    final lucro = vendaVeCusto(empresa.perfil)
        ? await todos('vw_venda_lucro', '*', 'cd_venda', filtros: filtros)
        : <VendaRow>[];
    return {
      ...v.single,
      ...res.single,
      'financeiro': fin.isEmpty ? null : fin.single,
      'lucro': lucro.isEmpty ? null : lucro.single,
      'itens': [
        for (final i in itens) {...i, ...?pos[i['cd_venda_item']]},
      ],
      'parcelas': parcelas,
      'autorizacoes': auth,
      'entregas': entregas,
    };
  }

  Future<int?> localizarOperacao(
    String tabela,
    String coluna,
    String op,
  ) async {
    sessao();
    final rows = await client
        .from(tabela)
        .select(coluna)
        .eq('cd_empresa', empresa.codigo)
        .eq('cd_operacao', op)
        .maybeSingle();
    sessao();
    return rows == null ? null : idVenda(rows[coluna]);
  }

  Future<int> rpc(String fn, VendaRow args, {bool admin = false}) async {
    sessao(grava: true, admin: admin);
    final r = await client.rpc(
      fn,
      params: {...args, 'p_empresa': empresa.codigo},
    );
    sessao();
    return idVenda(r);
  }

  // Em resposta perdida, consulta a mesma chave. Nunca gera outra chave automaticamente.
  Future<int> registrar(
    VendaRow args, {
    List<VendaRow>? formas,
    String? opRecebimento,
  }) async {
    sessao(grava: true);
    final op = args['p_operacao'] as String;
    final existente = await localizarOperacao('venda', 'cd_venda', op);
    if (existente != null) return existente;
    return rpc(
      formas == null
          ? 'fn_registrar_venda_financeira'
          : 'fn_registrar_venda_com_recebimento',
      {
        ...args,
        'p_formas': ?formas,
        if (formas != null) 'p_operacao_recebimento': opRecebimento,
      },
    );
  }
}

String mensagemVenda(Object e) {
  if (e is FormatException) return e.message;
  if (e is PostgrestException) {
    if (e.code == '42501') return 'Acesso negado para esta operação.';
    if (e.code == '23505') {
      return 'Chave já registrada. Confira o histórico antes de repetir.';
    }
    if (e.code == '23514') return 'Operação rejeitada: ${e.message}';
    if (['PGRST106', 'PGRST202', 'PGRST205'].contains(e.code)) {
      return 'Objeto indisponível na API. Confira as migrations e a exposição do schema revenda.';
    }
    if (['40001', '40P01'].contains(e.code)) {
      return 'Conflito de concorrência. Atualize os dados antes de repetir.';
    }
  }
  return 'Não foi possível confirmar a operação. Consulte o histórico e a chave antes de repetir.';
}

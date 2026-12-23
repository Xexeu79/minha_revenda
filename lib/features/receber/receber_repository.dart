import 'package:supabase_flutter/supabase_flutter.dart';

import '../empresa/empresa_acesso.dart';
import '../vendas/venda_model.dart';
import '../vendas/venda_repository.dart';
import 'receber_confirmacao.dart';

class ReceberRepository {
  ReceberRepository(
    SupabaseClient client,
    EmpresaAcesso empresa,
    String usuario,
  ) : api = VendaRepository(client, empresa, usuario);

  final VendaRepository api;
  static const tamanhoPagina = 25;
  EmpresaAcesso get empresa => api.empresa;

  Future<List<VendaRow>> clientes() => api.clientes();
  Future<List<VendaRow>> formas() => api.todos(
    'forma_pagamento',
    'cd_forma_pagamento,nm_forma_pagamento,tp_forma_pagamento,pc_taxa_referencia,qt_dias_liquidacao,sn_ativo',
    'cd_forma_pagamento',
  );
  Future<List<VendaRow>> contas() => api.todos(
    'conta_financeira',
    'cd_conta_financeira,nm_conta_financeira,sn_ativo',
    'cd_conta_financeira',
  );

  Future<List<VendaRow>> listar({
    required bool historico,
    required int pagina,
    required String status,
    int? cliente,
    int? codigo,
  }) async {
    api.sessao();
    final campoId = historico ? 'cd_recebimento' : 'cd_conta_receber';
    var q = api.client
        .from(
          historico
              ? 'vw_recebimento_cliente_resumo'
              : 'vw_conta_receber_saldo',
        )
        .select()
        .eq('cd_empresa', empresa.codigo);
    if (cliente == 0) {
      q = q.isFilter('cd_cliente', null);
    } else if (cliente != null) {
      q = q.eq('cd_cliente', cliente);
    }
    if (codigo != null) {
      q = q.eq(campoId, codigo);
    }
    if (status == 'ABERTOS' && !historico) {
      q = q.gt('vl_saldo', 0);
    } else if (status != 'TODAS') {
      q = q.eq('tp_status', status);
    }
    final rows = await q
        .order(campoId, ascending: false)
        .range(pagina * tamanhoPagina, (pagina + 1) * tamanhoPagina);
    api.sessao();
    return rows.map((r) => VendaRow.from(r)).toList();
  }

  Future<VendaRow?> credito(int cliente) async {
    final rows = await api.todos(
      'vw_cliente_credito',
      '*',
      'cd_cliente',
      filtros: {'cd_cliente': cliente},
    );
    return rows.isEmpty ? null : rows.single;
  }

  Future<VendaRow> detalhe(int id) async {
    final f = <String, Object>{'cd_recebimento': id};
    final raw = await api.todos(
      'recebimento_cliente',
      '*',
      'cd_recebimento',
      filtros: f,
    );
    final resumo = await api.todos(
      'vw_recebimento_cliente_resumo',
      '*',
      'cd_recebimento',
      filtros: f,
    );
    if (raw.length != 1 || resumo.length != 1) {
      throw StateError('Recebimento indisponível.');
    }
    final itens = await api.todos(
      'recebimento_cliente_item',
      '*',
      'cd_recebimento_item',
      filtros: f,
    );
    final formas = await api.todos(
      'vw_recebimento_forma_liquidacao',
      '*',
      'nr_item',
      filtros: f,
    );
    final estorno = await api.todos(
      'recebimento_estorno',
      '*',
      'cd_recebimento_estorno',
      filtros: f,
    );
    final liquidacoes = <int, VendaRow>{};
    if (formas.isNotEmpty) {
      api.sessao();
      final rows = await api.client
          .from('recebimento_liquidacao')
          .select('cd_recebimento_forma,cd_operacao')
          .eq('cd_empresa', empresa.codigo)
          .inFilter(
            'cd_recebimento_forma',
            formas.map((r) => idVenda(r['cd_recebimento_forma'])).toList(),
          );
      for (final row in rows) {
        liquidacoes[idVenda(row['cd_recebimento_forma'])] = VendaRow.from(row);
      }
    }
    final titulos = <int, VendaRow>{};
    // A referência ao título original permanece mesmo após estorno/renegociação.
    // Consulta em lotes para evitar uma chamada por parcela.
    for (var i = 0; i < itens.length; i += 50) {
      final ids = itens
          .skip(i)
          .take(50)
          .map((r) => idVenda(r['cd_conta_receber']))
          .toList();
      api.sessao();
      final rows = await api.client
          .from('vw_conta_receber_saldo')
          .select()
          .eq('cd_empresa', empresa.codigo)
          .inFilter('cd_conta_receber', ids);
      for (final row in rows) {
        titulos[idVenda(row['cd_conta_receber'])] = VendaRow.from(row);
      }
    }
    api.sessao();
    return {
      ...raw.single,
      ...resumo.single,
      'itens': itens,
      'formas': [
        for (final forma in formas)
          {
            ...forma,
            'cd_operacao_liquidacao':
                liquidacoes[idVenda(
                  forma['cd_recebimento_forma'],
                )]?['cd_operacao'],
          },
      ],
      'estorno': estorno.isEmpty ? null : estorno.single,
      'titulos': titulos,
    };
  }

  Future<int> registrar(VendaRow args) async {
    api.sessao(grava: true);
    final op = args['p_operacao'] as String;
    final existente = await api.localizarOperacao(
      'recebimento_cliente',
      'cd_recebimento',
      op,
    );
    if (existente != null) {
      return existente;
    }
    return executarComConfirmacaoReceber(
      executar: () => api.rpc('fn_registrar_recebimento_cliente', args),
      consultar: () => consultar(op),
    );
  }

  Future<int?> consultar(String op) =>
      api.localizarOperacao('recebimento_cliente', 'cd_recebimento', op);

  // A consulta de confirmação é somente leitura; confere empresa, chave e
  // identificador de origem, e nunca envia uma nova RPC de gravação.
  Future<int?> _confirmarAcao({
    required VendaRow args,
    required String tabela,
    required String coluna,
    required String origem,
    required String parametro,
  }) async {
    final chave = args['p_operacao'] as String;
    final rows = await api.todos(
      tabela,
      coluna,
      coluna,
      filtros: {'cd_operacao': chave, origem: idVenda(args[parametro])},
    );
    return rows.isEmpty ? null : idVenda(rows.single[coluna]);
  }

  Future<int> liquidar(VendaRow args) => executarComConfirmacaoReceber(
    executar: () =>
        api.rpc('fn_liquidar_recebimento_cliente', args, admin: true),
    consultar: () => _confirmarAcao(
      args: args,
      tabela: 'recebimento_liquidacao',
      coluna: 'cd_recebimento_liquidacao',
      origem: 'cd_recebimento_forma',
      parametro: 'p_recebimento_forma',
    ),
  );

  Future<int> estornar(VendaRow args) => executarComConfirmacaoReceber(
    executar: () =>
        api.rpc('fn_estornar_recebimento_cliente', args, admin: true),
    consultar: () => _confirmarAcao(
      args: args,
      tabela: 'recebimento_estorno',
      coluna: 'cd_recebimento_estorno',
      origem: 'cd_recebimento',
      parametro: 'p_recebimento',
    ),
  );
}

// Somente rejeições transacionais explícitas permitem corrigir e reenviar.
// Falhas de conexão, resposta ou chaves duplicadas exigem consulta ao histórico.
bool rejeicaoReceber(Object e) =>
    e is PostgrestException &&
    [
      '23514',
      '23503',
      '42501',
      '22P02',
      '22003',
      '40001',
      '40P01',
    ].contains(e.code);

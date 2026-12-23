import 'package:supabase_flutter/supabase_flutter.dart';

import '../compras/compra_model.dart';
import '../empresa/empresa_acesso.dart';
import 'estoque_model.dart';

class EstoquePagina {
  const EstoquePagina(this.rows, this.proxima);
  final List<EstoqueRow> rows;
  final bool proxima;
}

class EstoqueDetalhe {
  const EstoqueDetalhe(this.posicao, this.custo, this.temMovimento);
  final EstoqueRow posicao;
  final EstoqueRow? custo;
  final bool temMovimento;
}

class EstoqueRepository {
  const EstoqueRepository(this.client, this.empresa, this.usuario);
  final SupabaseClient client;
  final EmpresaAcesso empresa;
  final String usuario;
  static const tamanhoPagina = 25;
  static const _posCols =
      'cd_produto,nm_produto,sn_ativo,qt_estoque_minimo,qt_fisico,qt_reservada,qt_disponivel,qt_em_compra,sn_alerta_reposicao';
  static const _custoCols =
      'cd_produto,qt_fisico,vl_custo_total,vl_custo_medio,dt_ultimo_movimento';
  bool get _veCusto => estoqueVeCusto(empresa.perfil);

  void _sessao({bool admin = false, bool reserva = false, bool custo = false}) {
    if (client.auth.currentUser?.id != usuario ||
        (admin && !estoqueAdmin(empresa.perfil)) ||
        (reserva && !estoquePodeReservar(empresa.perfil)) ||
        (custo && !_veCusto)) {
      throw StateError('Sessão ou acesso indisponível.');
    }
  }

  Future<EstoquePagina> listar({
    required String pesquisa,
    required bool? ativo,
    required bool reposicao,
    required int pagina,
  }) async {
    _sessao();
    var q = client
        .from('vw_estoque_disponivel')
        .select(_posCols)
        .eq('cd_empresa', empresa.codigo);
    if (ativo != null) q = q.eq('sn_ativo', ativo);
    if (reposicao) q = q.eq('sn_alerta_reposicao', true);
    final termo = pesquisa
        .trim()
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    if (termo.isNotEmpty) q = q.ilike('nm_produto', '%$termo%');
    final start = pagina * tamanhoPagina;
    final rows = await q
        .order('nm_produto')
        .order('cd_produto')
        .range(start, start + tamanhoPagina);
    _sessao();
    return EstoquePagina(
      rows.take(tamanhoPagina).map((r) => EstoqueRow.from(r)).toList(),
      rows.length > tamanhoPagina,
    );
  }

  Future<EstoqueDetalhe> detalhe(int produto) async {
    _sessao();
    final p = await client
        .from('vw_estoque_disponivel')
        .select(_posCols)
        .eq('cd_empresa', empresa.codigo)
        .eq('cd_produto', produto)
        .single();
    EstoqueRow? custo;
    var teve = false;
    if (_veCusto) {
      final c = await client
          .from('vw_estoque_custo')
          .select(_custoCols)
          .eq('cd_empresa', empresa.codigo)
          .eq('cd_produto', produto)
          .single();
      custo = EstoqueRow.from(c);
      teve = c['dt_ultimo_movimento'] != null;
    }
    _sessao();
    return EstoqueDetalhe(EstoqueRow.from(p), custo, teve);
  }

  Future<EstoquePagina> movimentos(int produto, int pagina) async {
    _sessao(custo: true);
    final inicio = pagina * tamanhoPagina;
    final rows = await client
        .from('estoque_movimento')
        .select(
          'cd_estoque_movimento,tp_movimento,dt_movimento,qt_movimento,vl_custo_movimento,qt_saldo_anterior,qt_saldo_posterior,vl_custo_anterior,vl_custo_posterior,ds_movimento,cd_operacao,cd_compra_recebimento_item,cd_inventario_item,cd_venda_entrega_item,cd_devolucao_item',
        )
        .eq('cd_empresa', empresa.codigo)
        .eq('cd_produto', produto)
        .order('dt_movimento', ascending: false)
        .order('cd_estoque_movimento', ascending: false)
        .range(inicio, inicio + tamanhoPagina);
    _sessao(custo: true);
    return EstoquePagina(
      rows.take(tamanhoPagina).map((r) => EstoqueRow.from(r)).toList(),
      rows.length > tamanhoPagina,
    );
  }

  Future<EstoquePagina> reservas(int produto, int pagina) async {
    _sessao();
    final inicio = pagina * tamanhoPagina;
    final rows = await client
        .from('estoque_reserva')
        .select(
          'cd_estoque_reserva,cd_produto,cd_cliente,cd_venda_item,qt_reservada,dt_validade,dt_cadastro,dt_liberacao,ds_observacao,ds_motivo_liberacao,cd_usuario_cadastro',
        )
        .eq('cd_empresa', empresa.codigo)
        .eq('cd_produto', produto)
        .order('cd_estoque_reserva', ascending: false)
        .range(inicio, inicio + tamanhoPagina);
    _sessao();
    return EstoquePagina(
      rows.take(tamanhoPagina).map((r) => EstoqueRow.from(r)).toList(),
      rows.length > tamanhoPagina,
    );
  }

  Future<List<EstoqueRow>> _todos(
    String tabela,
    String colunas,
    String ordem, {
    Map<String, Object> filtros = const {},
  }) async {
    _sessao();
    final lista = <EstoqueRow>[];
    for (var i = 0; ; i += 100) {
      _sessao();
      var q = client
          .from(tabela)
          .select(colunas)
          .eq('cd_empresa', empresa.codigo);
      for (final f in filtros.entries) {
        q = q.eq(f.key, f.value);
      }
      final rows = await q.order(ordem).range(i, i + 99);
      lista.addAll(rows.map((r) => EstoqueRow.from(r)));
      if (rows.length < 100) break;
    }
    _sessao();
    return lista;
  }

  Future<List<EstoqueRow>> clientes() =>
      _todos('cliente', 'cd_cliente,nm_cliente,sn_ativo', 'cd_cliente');

  Future<List<EstoqueRow>> produtosInventario() async {
    _sessao(admin: true);
    final lista = await _todos('vw_estoque_disponivel', _posCols, 'cd_produto');
    // Versão de saldo utilizada apenas na conferência conservadora anterior
    // à finalização. Produtos sem movimento não possuem registro de saldo.
    final saldos = await _todos(
      'estoque_saldo',
      'cd_produto,qt_fisico,dt_alteracao',
      'cd_produto',
    );
    final porId = {for (final s in saldos) s['cd_produto']: s};
    for (final p in lista) {
      p['versao_saldo'] = porId[p['cd_produto']]?['dt_alteracao'];
      p['saldo_conferido'] = porId[p['cd_produto']]?['qt_fisico'] ?? 0;
    }
    _sessao(admin: true);
    return lista;
  }

  Future<EstoquePagina> inventarios(int pagina) async {
    _sessao(custo: true);
    final inicio = pagina * tamanhoPagina;
    final rows = await client
        .from('inventario')
        .select('cd_inventario,dt_inventario,ds_observacao,cd_operacao')
        .eq('cd_empresa', empresa.codigo)
        .order('dt_inventario', ascending: false)
        .order('cd_inventario', ascending: false)
        .range(inicio, inicio + tamanhoPagina);
    _sessao(custo: true);
    return EstoquePagina(
      rows.take(tamanhoPagina).map((r) => EstoqueRow.from(r)).toList(),
      rows.length > tamanhoPagina,
    );
  }

  Future<List<EstoqueRow>> itensInventario(int id) async {
    _sessao(custo: true);
    final itens = await _todos(
      'inventario_item',
      'cd_inventario_item,cd_produto,qt_sistema,qt_contada,qt_diferenca,vl_custo_entrada_informado',
      'cd_inventario_item',
      filtros: {'cd_inventario': id},
    );
    // Consulta nomes em lotes pequenos; preserva histórico se um produto for inativado.
    final ids = itens.map((r) => r['cd_produto'] as Object).toSet().toList();
    final nomes = <Object?, Object?>{};
    for (var i = 0; i < ids.length; i += 30) {
      _sessao(custo: true);
      final p = await client
          .from('produto')
          .select('cd_produto,nm_produto')
          .eq('cd_empresa', empresa.codigo)
          .inFilter('cd_produto', ids.skip(i).take(30).toList());
      for (final r in p) {
        nomes[r['cd_produto']] = r['nm_produto'];
      }
    }
    for (final i in itens) {
      i['nm_produto'] = nomes[i['cd_produto']];
    }
    _sessao(custo: true);
    return itens;
  }

  Future<int> _rpc(
    String fn,
    EstoqueRow args, {
    bool admin = false,
    bool reserva = false,
  }) async {
    _sessao(admin: admin, reserva: reserva);
    final r = await client.rpc(
      fn,
      params: {...args, 'p_empresa': empresa.codigo},
    );
    _sessao();
    return int.parse(r.toString());
  }

  Future<int> movimento(
    int produto,
    TipoMovimentoEstoque tipo,
    int quantidade,
    DateTime data,
    String op,
    String descricao,
    num? custo,
  ) => _rpc('fn_registrar_movimento_estoque', {
    'p_produto': produto,
    'p_tipo': tipo.codigo,
    'p_quantidade': quantidade,
    'p_data': isoCompra(data),
    'p_operacao': op,
    'p_descricao': descricao,
    'p_custo_total': custo,
  }, admin: true);

  Future<int> reservar(
    int produto,
    int quantidade,
    String op,
    int? cliente,
    DateTime? validade,
    String? obs,
  ) => _rpc('fn_reservar_estoque', {
    'p_produto': produto,
    'p_quantidade': quantidade,
    'p_operacao': op,
    'p_cliente': cliente,
    'p_validade': validade?.toIso8601String(),
    'p_obs': obs,
  }, reserva: true);

  Future<int> liberar(int reserva, String motivo) => _rpc(
    'fn_liberar_reserva_estoque',
    {'p_reserva': reserva, 'p_motivo': motivo},
    reserva: true,
  );

  Future<int> inventariar(
    DateTime data,
    String op,
    String descricao,
    List<ContagemEstoque> contagens,
    List<EstoqueRow> originais,
  ) async {
    _sessao(admin: true);
    final itens = itensInventarioEstoque(contagens);
    final ids = contagens.map((r) => r.produto).toList();
    final porId = {for (final r in originais) r['cd_produto']: r};
    // Não há parâmetro de versão na RPC. Detecta mudanças observáveis
    // antes do envio; o servidor ainda valida os saldos atomicamente.
    for (var i = 0; i < ids.length; i += 30) {
      final lote = ids.skip(i).take(30).toList();
      final atuais = await client
          .from('vw_estoque_disponivel')
          .select(_posCols)
          .eq('cd_empresa', empresa.codigo)
          .inFilter('cd_produto', lote);
      final saldos = await client
          .from('estoque_saldo')
          .select('cd_produto,qt_fisico,dt_alteracao')
          .eq('cd_empresa', empresa.codigo)
          .inFilter('cd_produto', lote);
      final ps = {for (final s in saldos) s['cd_produto']: s};
      if (atuais.length != lote.length) {
        throw const FormatException(
          'Produto indisponível. Reabra o inventário e reconfira os itens.',
        );
      }
      for (final a in atuais) {
        final o = porId[a['cd_produto']];
        if (o == null ||
            a['qt_fisico'] != o['qt_fisico'] ||
            a['qt_reservada'] != o['qt_reservada'] ||
            a['qt_fisico'] != o['saldo_conferido'] ||
            ps[a['cd_produto']]?['dt_alteracao'] != o['versao_saldo'] ||
            (ps[a['cd_produto']]?['qt_fisico'] ?? 0) != o['saldo_conferido']) {
          throw const FormatException(
            'Estoque ou reservas mudaram desde a abertura. Volte, atualize e refaça a contagem.',
          );
        }
      }
    }
    return _rpc('fn_registrar_inventario', {
      'p_data': isoCompra(data),
      'p_operacao': op,
      'p_descricao': descricao,
      'p_itens': itens,
    }, admin: true);
  }
}

String mensagemEstoque(Object e) {
  if (e is FormatException) return e.message;
  if (e is PostgrestException) {
    switch (e.code) {
      case '42501':
        return 'Acesso não permitido para esta operação.';
      case '23505':
        return 'Operação duplicada. Consulte o histórico antes de repetir.';
      case '23514':
      case '23503':
      case '22003':
      case '22P02':
        return 'Operação rejeitada pelo banco. Confira saldo físico, reservas, data, custo e produto.';
      case 'PGRST106':
      case 'PGRST202':
      case 'PGRST205':
        return 'Objeto indisponível na API. Verifique a exposição do schema revenda e das funções de estoque.';
    }
  }
  return 'Não foi possível confirmar a operação. Atualize o histórico antes de repetir.';
}

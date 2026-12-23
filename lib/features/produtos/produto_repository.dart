import 'package:supabase_flutter/supabase_flutter.dart';

import '../empresa/empresa_acesso.dart';
import 'produto_model.dart';

class ProdutoConflito implements Exception {
  const ProdutoConflito();
}

class ProdutoPagina {
  const ProdutoPagina(this.registros, this.temProxima);
  final List<ProdutoRow> registros;
  final bool temProxima;
}

class ProdutoDetalhe {
  const ProdutoDetalhe(
    this.produto,
    this.vigente,
    this.fornecedores,
    this.precos,
    this.fotos,
  );
  final ProdutoRow produto;
  final ProdutoRow? vigente;
  final List<ProdutoRow> fornecedores, precos, fotos;
}

class ProdutoRepository {
  const ProdutoRepository(this.client, this.empresa, this.usuario);
  final SupabaseClient client;
  final EmpresaAcesso empresa;
  final String usuario;
  static const tamanhoPagina = 25;
  static const colunasProduto =
      'cd_empresa,cd_produto,cd_marca,cd_categoria,nm_produto,ds_produto,cd_referencia,nr_codigo_barras,qt_estoque_minimo,vl_preco_sugerido,sn_permite_encomenda,sn_ativo,dt_alteracao';
  static const colunasVigente =
      'cd_produto,cd_produto_preco,tp_preco,vl_preco_vigente,dt_inicio,dt_fim';

  void _sessao({bool editar = false}) {
    if (client.auth.currentUser?.id != usuario ||
        (editar && !produtoPodeEditar(empresa.perfil))) {
      throw StateError('Acesso não disponível.');
    }
  }

  Future<ProdutoPagina> listar({
    required String pesquisa,
    required bool? ativo,
    required int pagina,
    int? marca,
  }) async {
    _sessao();
    var q = client
        .from('produto')
        .select(colunasProduto)
        .eq('cd_empresa', empresa.codigo);
    if (ativo != null) q = q.eq('sn_ativo', ativo);
    if (marca != null) q = q.eq('cd_marca', marca);
    final termo = pesquisa
        .trim()
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    if (termo.isNotEmpty) q = q.ilike('nm_produto', '%$termo%');
    final inicio = pagina * tamanhoPagina;
    final linhas = await q
        .order('nm_produto')
        .order('cd_produto')
        .range(inicio, inicio + tamanhoPagina);
    final produtos = linhas
        .take(tamanhoPagina)
        .map((r) => ProdutoRow.from(r))
        .toList();
    if (produtos.isNotEmpty) {
      final precos = await client
          .from('vw_produto_preco_vigente')
          .select(colunasVigente)
          .eq('cd_empresa', empresa.codigo)
          .inFilter(
            'cd_produto',
            produtos.map((r) => r['cd_produto'] as Object).toList(),
          );
      final porId = {for (final p in precos) p['cd_produto']: p};
      for (final p in produtos) {
        p['vigente'] = porId[p['cd_produto']];
      }
    }
    _sessao();
    return ProdutoPagina(produtos, linhas.length > tamanhoPagina);
  }

  Future<List<ProdutoRow>> _todos(
    String tabela,
    String colunas,
    String ordem, {
    int? produto,
    bool desc = false,
  }) async {
    _sessao();
    final resultados = <ProdutoRow>[];
    const lote = 100;
    for (var offset = 0; ; offset += lote) {
      _sessao();
      var q = client
          .from(tabela)
          .select(colunas)
          .eq('cd_empresa', empresa.codigo);
      if (produto != null) q = q.eq('cd_produto', produto);
      final linhas = await q
          .order(ordem, ascending: !desc)
          .range(offset, offset + lote - 1);
      resultados.addAll(linhas.map((r) => ProdutoRow.from(r)));
      if (linhas.length < lote) break;
    }
    _sessao();
    return resultados;
  }

  Future<List<ProdutoRow>> opcoes(String tipo) {
    if (!['marca', 'categoria', 'fornecedor'].contains(tipo)) {
      throw ArgumentError('Tipo inválido.');
    }
    return _todos(tipo, 'cd_$tipo,nm_$tipo,sn_ativo', 'cd_$tipo');
  }

  Future<ProdutoDetalhe> detalhe(int id) async {
    _sessao();
    final produto = await client
        .from('produto')
        .select(colunasProduto)
        .eq('cd_empresa', empresa.codigo)
        .eq('cd_produto', id)
        .single();
    final vigente = await client
        .from('vw_produto_preco_vigente')
        .select(colunasVigente)
        .eq('cd_empresa', empresa.codigo)
        .eq('cd_produto', id)
        .maybeSingle();
    final fornecedores = await _todos(
      'produto_fornecedor',
      'cd_empresa,cd_produto,cd_produto_fornecedor,cd_fornecedor,cd_referencia_fornecedor,vl_custo_referencia,ds_observacao,sn_ativo,dt_alteracao',
      'cd_produto_fornecedor',
      produto: id,
    );
    final precos = await _todos(
      'produto_preco',
      'cd_produto_preco,tp_preco,vl_preco,dt_inicio,dt_fim,ds_observacao,dt_cancelamento',
      'cd_produto_preco',
      produto: id,
      desc: true,
    );
    final fotos = await _todos(
      'produto_foto',
      'cd_produto_foto,ds_caminho,nr_ordem,sn_principal,sn_ativo',
      'cd_produto_foto',
      produto: id,
    );
    _sessao();
    return ProdutoDetalhe(
      ProdutoRow.from(produto),
      vigente,
      fornecedores,
      precos,
      fotos,
    );
  }

  Future<int> salvarProduto(
    Map<String, dynamic> dados,
    ProdutoRow? original,
  ) async {
    _sessao(editar: true);
    if (original == null) {
      final novo = await client
          .from('produto')
          .insert({...dados, 'cd_empresa': empresa.codigo})
          .select('cd_produto')
          .single();
      _sessao();
      return novo['cd_produto'] as int;
    }
    await _atualizar('produto', 'cd_produto', original, dados);
    return original['cd_produto'] as int;
  }

  Future<void> _atualizar(
    String tabela,
    String chave,
    ProdutoRow original,
    Map<String, dynamic> dados,
  ) async {
    _sessao(editar: true);
    if (original['cd_empresa'] != empresa.codigo ||
        original[chave] == null ||
        original['dt_alteracao'] == null) {
      throw const ProdutoConflito();
    }
    final changes = <String, dynamic>{};
    for (final campo in dados.entries) {
      if (original[campo.key] != campo.value) changes[campo.key] = campo.value;
    }
    if (changes.isEmpty) return;
    final result = await client
        .from(tabela)
        .update(changes)
        .eq('cd_empresa', empresa.codigo)
        .eq(chave, original[chave]!)
        .eq('dt_alteracao', original['dt_alteracao']!)
        .select(chave)
        .maybeSingle();
    if (result == null) throw const ProdutoConflito();
    _sessao();
  }

  Future<void> salvarFornecedor(
    int produto,
    Map<String, dynamic> dados,
    ProdutoRow? original,
  ) async {
    _sessao(editar: true);
    if (original == null) {
      await client
          .from('produto_fornecedor')
          .insert({
            ...dados,
            'cd_empresa': empresa.codigo,
            'cd_produto': produto,
          })
          .select('cd_produto_fornecedor')
          .single();
    } else {
      if (original['cd_produto'] != produto) throw const ProdutoConflito();
      await _atualizar(
        'produto_fornecedor',
        'cd_produto_fornecedor',
        original,
        dados,
      );
    }
    _sessao();
  }

  Future<void> registrarPreco(int produto, Map<String, dynamic> dados) async {
    _sessao(editar: true);
    await client
        .from('produto_preco')
        .insert({...dados, 'cd_empresa': empresa.codigo, 'cd_produto': produto})
        .select('cd_produto_preco')
        .single();
    _sessao();
  }

  Future<void> cancelarPreco(int produto, int preco) async {
    _sessao(editar: true);
    final retorno = await client
        .from('produto_preco')
        .update({'dt_cancelamento': DateTime.now().toUtc().toIso8601String()})
        .eq('cd_empresa', empresa.codigo)
        .eq('cd_produto', produto)
        .eq('cd_produto_preco', preco)
        .isFilter('dt_cancelamento', null)
        .select('cd_produto_preco')
        .maybeSingle();
    if (retorno == null) throw const ProdutoConflito();
    _sessao();
  }
}

String mensagemProduto(Object e) {
  if (e is FormatException) return e.message;
  if (e is ProdutoConflito) {
    return 'Registro alterado ou indisponível. Volte e atualize os dados.';
  }
  if (e is PostgrestException) {
    switch (e.code) {
      case '23505':
        return 'Registro duplicado: confira referência, código de barras, fornecedor ou início do preço.';
      case '23503':
        return 'Vínculo inválido ou indisponível nesta empresa.';
      case '23514':
      case '23502':
      case '22003':
      case '22P02':
        return 'O banco rejeitou a operação. Confira os campos e a vigência dos preços.';
      case '42501':
        return 'Operação não permitida para seu perfil ou empresa.';
      case 'PGRST106':
      case 'PGRST205':
        return 'Objeto indisponível. Confira o schema revenda e a Data API.';
    }
  }
  return 'Não foi possível confirmar a operação. Atualize os registros antes de tentar novamente.';
}

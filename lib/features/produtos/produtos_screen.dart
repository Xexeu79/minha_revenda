import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../auth/session_controller.dart';
import '../empresa/empresa_acesso.dart';
import 'produto_form.dart';
import 'produto_model.dart';
import 'produto_repository.dart';

class ProdutosScreen extends StatefulWidget {
  const ProdutosScreen({
    super.key,
    required this.controller,
    required this.empresa,
    required this.onBack,
  });
  final SessionController controller;
  final EmpresaAcesso empresa;
  final VoidCallback onBack;

  @override
  State<ProdutosScreen> createState() => _ProdutosScreenState();
}

class _ProdutosScreenState extends State<ProdutosScreen> {
  late final ProdutoRepository _repo;
  late Future<List<List<ProdutoRow>>> _opcoes;
  late Future<ProdutoPagina> _lista;
  Future<ProdutoDetalhe>? _detalhe;
  final _pesquisa = TextEditingController();
  String _termo = '';
  bool? _ativo = true;
  int? _marca, _produto;
  int _pagina = 0;
  ProdutoFormTipo? _form;
  ProdutoRow? _original;
  String? _erro, _aviso;
  int? _confirmarCancelamento;
  bool _cancelando = false;

  bool get _edita => produtoPodeEditar(widget.empresa.perfil);

  @override
  void initState() {
    super.initState();
    _repo = ProdutoRepository(
      widget.controller.client,
      widget.empresa,
      widget.controller.session!.user.id,
    );
    _opcoes = _buscarOpcoes();
    _lista = _buscarLista();
  }

  Future<List<List<ProdutoRow>>> _buscarOpcoes() => Future.wait([
    _repo.opcoes('marca'),
    _repo.opcoes('categoria'),
    _repo.opcoes('fornecedor'),
  ]);
  Future<T> _acompanhar<T>(Future<T> future) {
    // FutureBuilder pode ser montado depois do carregamento das opções.
    // Registra um ouvinte imediatamente, mantendo o erro no Future original.
    future.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return future;
  }

  Future<ProdutoPagina> _buscarLista() => _acompanhar(
    _repo.listar(
      pesquisa: _termo,
      ativo: _ativo,
      pagina: _pagina,
      marca: _marca,
    ),
  );
  Future<ProdutoDetalhe> _buscarDetalhe(int id) =>
      _acompanhar(_repo.detalhe(id));

  void _atualizarLista({bool primeira = false}) {
    if (primeira) _pagina = 0;
    _lista = _buscarLista();
  }

  void _abrir(int id, {String? aviso}) {
    setState(() {
      _form = null;
      _original = null;
      _produto = id;
      _aviso = aviso;
      _erro = null;
      _confirmarCancelamento = null;
      _detalhe = _buscarDetalhe(id);
    });
  }

  void _voltarLista() {
    setState(() {
      _produto = null;
      _form = null;
      _original = null;
      _aviso = null;
      _erro = null;
      _confirmarCancelamento = null;
      _atualizarLista();
    });
  }

  void _voltar() {
    if (_cancelando) return;
    if (_form != null) {
      if (_produto == null) {
        _voltarLista();
      } else {
        _abrir(_produto!);
      }
    } else if (_produto != null) {
      _voltarLista();
    } else {
      widget.onBack();
    }
  }

  void _editar(ProdutoFormTipo tipo, [ProdutoRow? original]) {
    if (!_edita) return;
    setState(() {
      _form = tipo;
      _original = original;
      _erro = null;
      _aviso = null;
    });
  }

  Future<void> _cancelar(int id) async {
    if (_cancelando || _produto == null || !_edita) return;
    final produto = _produto!;
    setState(() {
      _cancelando = true;
      _erro = null;
    });
    try {
      await _repo.cancelarPreco(produto, id);
      if (mounted) {
        _abrir(produto, aviso: 'Preço cancelado. O histórico foi preservado.');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _confirmarCancelamento = null;
          _detalhe = _buscarDetalhe(produto);
          _erro = mensagemProduto(e);
        });
      }
    } finally {
      if (mounted) setState(() => _cancelando = false);
    }
  }

  @override
  void dispose() {
    _pesquisa.dispose();
    super.dispose();
  }

  String _nome(List<ProdutoRow> linhas, String tipo, Object? id) {
    if (id == null) return '—';
    for (final r in linhas) {
      if (r['cd_$tipo'] == id) return '${r['nm_$tipo']}';
    }
    return 'Código $id';
  }

  Widget _listaProdutos(List<ProdutoRow> marcas) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Produtos',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          if (_edita)
            FilledButton.icon(
              onPressed: () => _editar(ProdutoFormTipo.produto),
              icon: const Icon(Icons.add),
              label: const Text('Novo'),
            ),
        ],
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _pesquisa,
        onSubmitted: (_) => setState(() {
          _termo = _pesquisa.text;
          _atualizarLista(primeira: true);
        }),
        decoration: InputDecoration(
          labelText: 'Pesquisar por nome',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: IconButton(
            tooltip: 'Pesquisar',
            icon: const Icon(Icons.arrow_forward),
            onPressed: () => setState(() {
              _termo = _pesquisa.text;
              _atualizarLista(primeira: true);
            }),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final item in [
            (true, 'Ativos'),
            (false, 'Inativos'),
            (null, 'Todos'),
          ])
            ChoiceChip(
              label: Text(item.$2),
              selected: _ativo == item.$1,
              onSelected: (_) => setState(() {
                _ativo = item.$1;
                _atualizarLista(primeira: true);
              }),
            ),
          SizedBox(
            width: 230,
            child: DropdownButtonFormField<int>(
              initialValue: _marca ?? 0,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Marca'),
              items: [
                const DropdownMenuItem(
                  value: 0,
                  child: Text('Todas as marcas'),
                ),
                for (final m in marcas)
                  DropdownMenuItem(
                    value: m['cd_marca'] as int,
                    child: Text(
                      m['nm_marca'].toString(),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() {
                _marca = v == 0 ? null : v;
                _atualizarLista(primeira: true);
              }),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      FutureBuilder<ProdutoPagina>(
        future: _lista,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator();
          }
          if (snap.hasError || !snap.hasData) {
            return Column(
              children: [
                MessageBox(
                  mensagemProduto(
                    snap.error ?? StateError('Consulta indisponível'),
                  ),
                  error: true,
                ),
                TextButton(
                  onPressed: () => setState(() => _atualizarLista()),
                  child: const Text('Tentar novamente'),
                ),
              ],
            );
          }
          final dados = snap.data!;
          return Column(
            children: [
              if (dados.registros.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(30),
                  child: Text('Nenhum produto encontrado.'),
                ),
              for (final p in dados.registros)
                Card(
                  elevation: 0,
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  child: ListTile(
                    leading: const Icon(
                      Icons.inventory_2_outlined,
                      color: brandColor,
                    ),
                    title: Text(p['nm_produto'].toString()),
                    subtitle: Text(
                      [
                        _nome(marcas, 'marca', p['cd_marca']),
                        if (p['cd_referencia'] != null)
                          'Ref. ${p['cd_referencia']}',
                        if (p['sn_ativo'] == false) 'Inativo',
                        if (p['sn_permite_encomenda'] == true) 'Encomenda',
                      ].join(' • '),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          (p['vigente'] as Map?)?['vl_preco_vigente'] == null
                              ? 'Sem preço'
                              : dinheiroProduto(
                                  (p['vigente'] as Map)['vl_preco_vigente'],
                                ),
                        ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                    onTap: () => _abrir(p['cd_produto'] as int),
                  ),
                ),
              Row(
                children: [
                  Text('Página ${_pagina + 1}'),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Anterior',
                    onPressed: _pagina == 0
                        ? null
                        : () => setState(() {
                            _pagina--;
                            _atualizarLista();
                          }),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  IconButton(
                    tooltip: 'Próxima',
                    onPressed: !dados.temProxima
                        ? null
                        : () => setState(() {
                            _pagina++;
                            _atualizarLista();
                          }),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    ],
  );

  Widget _titulo(String titulo, {String? botao, VoidCallback? acao}) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 8),
    child: Wrap(
      spacing: 12,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(titulo, style: Theme.of(context).textTheme.titleLarge),
        if (botao != null && acao != null)
          OutlinedButton.icon(
            onPressed: _cancelando ? null : acao,
            icon: const Icon(Icons.add),
            label: Text(botao),
          ),
      ],
    ),
  );

  Widget _info(String label, Object? valor) => SizedBox(
    width: 270,
    child: Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          Text(
            valor?.toString() ?? '—',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    ),
  );

  Widget _mostrarDetalhe(ProdutoDetalhe dados, List<List<ProdutoRow>> opcoes) {
    final p = dados.produto;
    final v = dados.vigente;
    final agora = DateTime.now().toUtc();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              p['nm_produto'].toString(),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Chip(label: Text(p['sn_ativo'] == true ? 'Ativo' : 'Inativo')),
            if (_edita)
              OutlinedButton.icon(
                onPressed: _cancelando
                    ? null
                    : () => _editar(ProdutoFormTipo.produto, p),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Editar'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Preço de venda vigente'),
                Text(
                  v?['vl_preco_vigente'] == null
                      ? 'Sem preço cadastrado'
                      : dinheiroProduto(v?['vl_preco_vigente']),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                if (v?['tp_preco'] != null)
                  Text(
                    v?['tp_preco'] == 'PROMOCIONAL'
                        ? 'Promocional • até ${exibirDataProduto(v?['dt_fim'])}'
                        : 'Normal',
                  ),
                const Divider(),
                Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    _info('Marca', _nome(opcoes[0], 'marca', p['cd_marca'])),
                    _info(
                      'Categoria',
                      _nome(opcoes[1], 'categoria', p['cd_categoria']),
                    ),
                    _info('Referência', p['cd_referencia']),
                    _info('Código de barras', p['nr_codigo_barras']),
                    _info('Estoque mínimo', p['qt_estoque_minimo']),
                    _info(
                      'Permite encomenda',
                      p['sn_permite_encomenda'] == true ? 'Sim' : 'Não',
                    ),
                    _info(
                      'Preço sugerido',
                      dinheiroProduto(p['vl_preco_sugerido']),
                    ),
                    _info('Código', p['cd_produto']),
                  ],
                ),
                if (p['ds_produto'] != null) ...[
                  const SizedBox(height: 10),
                  Text(p['ds_produto'].toString()),
                ],
              ],
            ),
          ),
        ),
        _titulo(
          'Fornecedores',
          botao: _edita ? 'Vincular' : null,
          acao: () => _editar(ProdutoFormTipo.fornecedor),
        ),
        if (dados.fornecedores.isEmpty)
          const Text('Nenhum fornecedor vinculado.'),
        for (final f in dados.fornecedores)
          Card(
            elevation: 0,
            child: ListTile(
              title: Text(_nome(opcoes[2], 'fornecedor', f['cd_fornecedor'])),
              subtitle: Text(
                [
                  f['sn_ativo'] == true ? 'Ativo' : 'Inativo',
                  if (f['cd_referencia_fornecedor'] != null)
                    'Ref. ${f['cd_referencia_fornecedor']}',
                  if (f['vl_custo_referencia'] != null)
                    'Cotação: ${dinheiroProduto(f['vl_custo_referencia'])}',
                  if (f['ds_observacao'] != null) f['ds_observacao'].toString(),
                ].join(' • '),
              ),
              trailing: _edita
                  ? IconButton(
                      tooltip: 'Editar vínculo',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: _cancelando
                          ? null
                          : () => _editar(ProdutoFormTipo.fornecedor, f),
                    )
                  : null,
            ),
          ),
        _titulo(
          'Histórico de preços',
          botao: _edita ? 'Registrar preço' : null,
          acao: () => _editar(ProdutoFormTipo.preco),
        ),
        const Text(
          'Horários de Brasília (UTC−3). Atualize para consultar a vigência atual.',
        ),
        const SizedBox(height: 6),
        if (dados.precos.isEmpty) const Text('Nenhum preço registrado.'),
        for (final r in dados.precos)
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        dinheiroProduto(r['vl_preco']),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        r['tp_preco'] == 'NORMAL' ? 'Normal' : 'Promocional',
                      ),
                      Chip(
                        label: Text(
                          situacaoPreco(r, v?['cd_produto_preco'], agora),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Início: ${exibirDataProduto(r['dt_inicio'])}${r['dt_fim'] == null ? '' : ' • Fim: ${exibirDataProduto(r['dt_fim'])}'}',
                  ),
                  if (r['dt_cancelamento'] != null)
                    Text(
                      'Cancelado em: ${exibirDataProduto(r['dt_cancelamento'])}',
                    ),
                  if (r['ds_observacao'] != null)
                    Text(r['ds_observacao'].toString()),
                  if (_confirmarCancelamento == r['cd_produto_preco']) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Confirma o cancelamento deste preço? O histórico será mantido.',
                    ),
                    Wrap(
                      spacing: 10,
                      children: [
                        FilledButton(
                          onPressed: _cancelando
                              ? null
                              : () => _cancelar(r['cd_produto_preco'] as int),
                          child: const Text('Confirmar cancelamento'),
                        ),
                        TextButton(
                          onPressed: _cancelando
                              ? null
                              : () => setState(
                                  () => _confirmarCancelamento = null,
                                ),
                          child: const Text('Voltar'),
                        ),
                      ],
                    ),
                  ] else if (_edita && podeCancelarPreco(r, agora))
                    TextButton(
                      onPressed: _cancelando
                          ? null
                          : () => setState(
                              () => _confirmarCancelamento =
                                  r['cd_produto_preco'] as int,
                            ),
                      child: const Text('Cancelar preço'),
                    ),
                ],
              ),
            ),
          ),
        _titulo('Fotos'),
        const Text(
          'Somente metadados cadastrados. Envio de imagens será disponibilizado futuramente.',
        ),
        if (dados.fotos.isEmpty) const Text('Nenhuma foto cadastrada.'),
        for (final f
            in (dados.fotos.toList()..sort(
              (a, b) => (a['nr_ordem'] as int).compareTo(b['nr_ordem'] as int),
            )))
          ListTile(
            leading: const Icon(Icons.image_outlined),
            title: Text(f['ds_caminho'].toString()),
            subtitle: Text(
              '${f['sn_principal'] == true ? 'Principal • ' : ''}${f['sn_ativo'] == true ? 'Ativa' : 'Inativa'}',
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: _form != null || _cancelando
            ? null
            : IconButton(
                tooltip: 'Voltar',
                icon: const Icon(Icons.arrow_back),
                onPressed: _voltar,
              ),
        automaticallyImplyLeading: false,
        title: const Text('Produtos e preços'),
        actions: [
          if (_form == null)
            IconButton(
              tooltip: 'Atualizar',
              icon: const Icon(Icons.refresh),
              onPressed: _cancelando
                  ? null
                  : () => setState(() {
                      _opcoes = _buscarOpcoes();
                      if (_produto == null) {
                        _marca = null;
                        _atualizarLista(primeira: true);
                      } else {
                        _detalhe = _buscarDetalhe(_produto!);
                      }
                      _aviso = null;
                      _erro = null;
                      _confirmarCancelamento = null;
                    }),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1050),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.empresa.nome,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(widget.empresa.perfil.rotulo),
                  const SizedBox(height: 16),
                  if (_aviso != null) ...[
                    MessageBox(_aviso!),
                    const SizedBox(height: 12),
                  ],
                  if (_erro != null) ...[
                    MessageBox(_erro!, error: true),
                    const SizedBox(height: 12),
                  ],
                  if (_cancelando) const LinearProgressIndicator(),
                  FutureBuilder<List<List<ProdutoRow>>>(
                    future: _opcoes,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const LinearProgressIndicator();
                      }
                      if (snap.hasError || !snap.hasData) {
                        return const MessageBox(
                          'Não foi possível consultar marcas, categorias e fornecedores. Atualize e confira a API.',
                          error: true,
                        );
                      }
                      final opcoes = snap.data!;
                      if (_form == ProdutoFormTipo.produto &&
                          _produto == null) {
                        return ProdutoForm(
                          repo: _repo,
                          tipo: _form!,
                          marcas: opcoes[0],
                          categorias: opcoes[1],
                          fornecedores: opcoes[2],
                          onVoltar: _voltar,
                          onSalvo: (id) =>
                              _abrir(id, aviso: 'Produto cadastrado.'),
                        );
                      }
                      if (_produto == null) return _listaProdutos(opcoes[0]);
                      return FutureBuilder<ProdutoDetalhe>(
                        future: _detalhe,
                        builder: (context, ds) {
                          if (ds.connectionState != ConnectionState.done) {
                            return const LinearProgressIndicator();
                          }
                          if (ds.hasError || !ds.hasData) {
                            return MessageBox(
                              mensagemProduto(
                                ds.error ?? StateError('Produto indisponível'),
                              ),
                              error: true,
                            );
                          }
                          final dados = ds.data!;
                          if (_form != null) {
                            return ProdutoForm(
                              repo: _repo,
                              tipo: _form!,
                              original: _original,
                              produto: _produto,
                              marcas: opcoes[0],
                              categorias: opcoes[1],
                              fornecedores: opcoes[2],
                              fornecedoresVinculados: dados.fornecedores,
                              onVoltar: _voltar,
                              onSalvo: (id) =>
                                  _abrir(id, aviso: 'Registro salvo.'),
                            );
                          }
                          return _mostrarDetalhe(dados, opcoes);
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

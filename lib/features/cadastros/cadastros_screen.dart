import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../auth/session_controller.dart';
import '../empresa/empresa_acesso.dart';
import 'cadastro_form.dart';
import 'cadastro_model.dart';
import 'cadastro_repository.dart';

class CadastrosScreen extends StatefulWidget {
  const CadastrosScreen({
    super.key,
    required this.controller,
    required this.empresa,
    required this.onBack,
  });

  final SessionController controller;
  final EmpresaAcesso empresa;
  final VoidCallback onBack;

  @override
  State<CadastrosScreen> createState() => _CadastrosScreenState();
}

class _CadastrosScreenState extends State<CadastrosScreen> {
  late final CadastroRepository _repository;
  late Future<CadastroPagina> _future;
  final _search = TextEditingController();
  CadastroTipo _tipo = CadastroTipo.cliente;
  FiltroSituacao _situacao = FiltroSituacao.ativos;
  int _pagina = 0;
  String _appliedSearch = '';
  bool _editing = false;
  Map<String, dynamic>? _original;

  @override
  void initState() {
    super.initState();
    _repository = CadastroRepository(
      widget.controller.client,
      widget.empresa,
      widget.controller.session!.user.id,
    );
    _future = _query();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<CadastroPagina> _query() => _repository.listar(
    tipo: _tipo,
    pesquisa: _appliedSearch,
    situacao: _situacao,
    pagina: _pagina,
  );

  void _load({bool first = false, bool applySearch = false}) {
    setState(() {
      if (first) {
        _pagina = 0;
      }
      if (applySearch) {
        _appliedSearch = _search.text.trim();
      }
      _future = _query();
    });
  }

  void _select(CadastroTipo tipo) {
    if (tipo == _tipo) {
      return;
    }
    setState(() {
      _tipo = tipo;
      _pagina = 0;
      _search.clear();
      _appliedSearch = '';
      _situacao = FiltroSituacao.ativos;
      _future = _query();
    });
  }

  void _open(Map<String, dynamic>? original) {
    setState(() {
      _original = original;
      _editing = true;
    });
  }

  void _close({bool saved = false}) {
    setState(() {
      _editing = false;
      _original = null;
      _pagina = 0;
      _future = _query();
    });
    if (saved) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Cadastro salvo.')));
    }
  }

  IconData _icon(CadastroTipo tipo) => switch (tipo) {
    CadastroTipo.cliente => Icons.people_outline,
    CadastroTipo.fornecedor => Icons.local_shipping_outlined,
    CadastroTipo.marca => Icons.label_outline,
    CadastroTipo.categoria => Icons.category_outlined,
  };

  String _description(Map<String, dynamic> row) {
    final fields = switch (_tipo) {
      CadastroTipo.cliente => ['nr_cpf', 'nr_whatsapp', 'ds_email'],
      CadastroTipo.fornecedor => ['nm_fantasia', 'nr_cpf_cnpj', 'nr_telefone'],
      CadastroTipo.marca => ['ds_observacao'],
      CadastroTipo.categoria => ['ds_categoria'],
    };
    return fields
        .map((f) => row[f]?.toString() ?? '')
        .where((v) => v.trim().isNotEmpty)
        .join(' • ');
  }

  Widget _results() => FutureBuilder<CadastroPagina>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: LinearProgressIndicator(),
        );
      }
      if (snapshot.hasError || !snapshot.hasData) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MessageBox(
              snapshot.hasError
                  ? mensagemCadastro(snapshot.error!, salvando: false)
                  : 'Não foi possível consultar os registros.',
              error: true,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _load(first: true),
                icon: const Icon(Icons.refresh),
                label: const Text('Tentar novamente'),
              ),
            ),
          ],
        );
      }
      final result = snapshot.data!;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (result.registros.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('Nenhum cadastro encontrado.')),
            )
          else
            Card(
              elevation: 0,
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < result.registros.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    Builder(
                      builder: (context) {
                        final row = result.registros[i];
                        final ativo = row['sn_ativo'] == true;
                        final description = _description(row);
                        return ListTile(
                          leading: Icon(_icon(_tipo), color: brandColor),
                          title: Text(
                            row[_tipo.nome]?.toString() ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            description.isEmpty
                                ? 'Código ${row[_tipo.chave]}'
                                : description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Chip(
                                label: Text(ativo ? 'Ativo' : 'Inativo'),
                                backgroundColor: ativo
                                    ? Theme.of(context)
                                          .colorScheme
                                          .secondaryContainer
                                    : Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest,
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                          onTap: () => _open(row),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: Text('Página ${_pagina + 1}')),
              IconButton(
                tooltip: 'Página anterior',
                onPressed: _pagina == 0
                    ? null
                    : () {
                        setState(() {
                          _pagina--;
                          _future = _query();
                        });
                      },
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                tooltip: 'Próxima página',
                onPressed: result.temProxima
                    ? () {
                        setState(() {
                          _pagina++;
                          _future = _query();
                        });
                      }
                    : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      return CadastroForm(
        tipo: _tipo,
        repository: _repository,
        original: _original,
        onCancel: () => _close(),
        onSaved: () => _close(saved: true),
      );
    }
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Voltar ao dashboard',
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
        ),
        title: const Text('Cadastros comerciais'),
        actions: [
          IconButton(
            tooltip: 'Atualizar lista',
            icon: const Icon(Icons.refresh),
            onPressed: () => _load(first: true),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.empresa.nome,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(widget.empresa.perfil.rotulo),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final tipo in CadastroTipo.values)
                        ChoiceChip(
                          avatar: Icon(_icon(tipo), size: 18),
                          label: Text(tipo.plural),
                          selected: tipo == _tipo,
                          onSelected: (_) => _select(tipo),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _tipo.plural,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                      if (podeEditar(widget.empresa.perfil))
                        FilledButton.icon(
                          onPressed: () => _open(null),
                          icon: const Icon(Icons.add),
                          label: const Text('Novo'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _search,
                    maxLength: 120,
                    onSubmitted: (_) => _load(first: true, applySearch: true),
                    decoration: InputDecoration(
                      labelText: 'Pesquisar por nome',
                      counterText: '',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        tooltip: 'Pesquisar',
                        icon: const Icon(Icons.arrow_forward),
                        onPressed: () => _load(first: true, applySearch: true),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (filter, label) in [
                        (FiltroSituacao.ativos, 'Ativos'),
                        (FiltroSituacao.inativos, 'Inativos'),
                        (FiltroSituacao.todos, 'Todos'),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: filter == _situacao,
                          onSelected: (_) => setState(() {
                            _situacao = filter;
                            _pagina = 0;
                            _future = _query();
                          }),
                        ),
                      if (_appliedSearch.isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            _search.clear();
                            _load(first: true, applySearch: true);
                          },
                          icon: const Icon(Icons.clear),
                          label: const Text('Limpar pesquisa'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _results(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

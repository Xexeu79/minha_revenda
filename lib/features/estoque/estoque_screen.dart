import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../auth/session_controller.dart';
import '../compras/compra_model.dart';
import '../empresa/empresa_acesso.dart';
import '../produtos/produto_model.dart';
import 'estoque_form.dart';
import 'estoque_model.dart';
import 'estoque_repository.dart';
import 'inventario_form.dart';

class EstoqueScreen extends StatefulWidget {
  const EstoqueScreen({
    super.key,
    required this.controller,
    required this.empresa,
    required this.onBack,
  });
  final SessionController controller;
  final EmpresaAcesso empresa;
  final VoidCallback onBack;
  @override
  State<EstoqueScreen> createState() => _EstoqueScreenState();
}

class _EstoqueScreenState extends State<EstoqueScreen> {
  late final EstoqueRepository _repo;
  final _pesquisa = TextEditingController();
  late Future<EstoquePagina> _lista;
  Future<EstoqueDetalhe>? _detalhe;
  Future<EstoquePagina>? _historico, _reservas, _inventarios;
  Future<List<EstoqueRow>>? _clientes, _opcoesInv, _itensInv;
  int? _produto;
  int _pagina = 0, _paginaMov = 0, _paginaRes = 0, _paginaInv = 0;
  bool? _ativo = true;
  bool _reposicao = false, _emInventarios = false, _novoInventario = false;
  bool _movTab = true;
  String _termo = '';
  String? _aviso;
  AcaoEstoque? _acao;
  EstoqueRow? _reserva, _inventario;
  bool get _admin => estoqueAdmin(widget.empresa.perfil);
  bool get _veCusto => estoqueVeCusto(widget.empresa.perfil);
  bool get _reservaPermitida => estoquePodeReservar(widget.empresa.perfil);
  bool get _form => _acao != null || _novoInventario;

  @override
  void initState() {
    super.initState();
    _repo = EstoqueRepository(
      widget.controller.client,
      widget.empresa,
      widget.controller.session!.user.id,
    );
    _movTab = _veCusto;
    _lista = _buscarLista();
  }

  Future<T> _acompanhar<T>(Future<T> f) {
    f.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return f;
  }

  Future<EstoquePagina> _buscarLista() => _acompanhar(
    _repo.listar(
      pesquisa: _termo,
      ativo: _ativo,
      reposicao: _reposicao,
      pagina: _pagina,
    ),
  );

  void _abrir(int id, {String? aviso}) => setState(() {
    _produto = id;
    _acao = null;
    _reserva = null;
    _aviso = aviso;
    _paginaMov = 0;
    _paginaRes = 0;
    _detalhe = _acompanhar(_repo.detalhe(id));
    _historico = _veCusto
        ? _acompanhar(_repo.movimentos(id, _paginaMov))
        : null;
    _reservas = _acompanhar(_repo.reservas(id, _paginaRes));
    _clientes = _acompanhar(_repo.clientes());
  });

  void _voltarLista() => setState(() {
    _produto = null;
    _acao = null;
    _reserva = null;
    _aviso = null;
    _emInventarios = false;
    _novoInventario = false;
    _inventario = null;
    _lista = _buscarLista();
  });

  void _abrirInv({String? aviso}) => setState(() {
    _emInventarios = true;
    _novoInventario = false;
    _inventario = null;
    _aviso = aviso;
    _inventarios = _acompanhar(_repo.inventarios(_paginaInv));
  });

  void _abrirInvDetalhe(EstoqueRow inv) => setState(() {
    _inventario = inv;
    _aviso = null;
    _itensInv = _acompanhar(_repo.itensInventario(inv['cd_inventario'] as int));
  });

  void _novoInv() => setState(() {
    _novoInventario = true;
    _aviso = null;
    _opcoesInv = _acompanhar(_repo.produtosInventario());
  });

  void _voltar() {
    if (_acao != null) {
      _abrir(_produto!);
    } else if (_novoInventario || _inventario != null) {
      _abrirInv();
    } else if (_produto != null || _emInventarios) {
      _voltarLista();
    } else {
      widget.onBack();
    }
  }

  void _atualizar() {
    if (_produto != null) {
      _abrir(_produto!);
    } else if (_inventario != null) {
      _abrirInvDetalhe(_inventario!);
    } else if (_emInventarios) {
      _abrirInv();
    } else {
      setState(() {
        _aviso = null;
        _lista = _buscarLista();
      });
    }
  }

  void _abrirAcao(AcaoEstoque acao, {EstoqueRow? reserva}) => setState(() {
    _acao = acao;
    _reserva = reserva;
    _aviso = null;
  });

  @override
  void dispose() {
    _pesquisa.dispose();
    super.dispose();
  }

  Widget _erro(Object? e, VoidCallback tentar) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      MessageBox(
        mensagemEstoque(e ?? StateError('Consulta indisponível')),
        error: true,
      ),
      TextButton(onPressed: tentar, child: const Text('Atualizar')),
    ],
  );

  Widget _paginacao(
    int pagina,
    bool proxima,
    VoidCallback anterior,
    VoidCallback seguinte,
  ) => Row(
    children: [
      Text('Página ${pagina + 1}'),
      const Spacer(),
      IconButton(
        tooltip: 'Anterior',
        icon: const Icon(Icons.chevron_left),
        onPressed: pagina == 0 ? null : anterior,
      ),
      IconButton(
        tooltip: 'Próxima',
        icon: const Icon(Icons.chevron_right),
        onPressed: !proxima ? null : seguinte,
      ),
    ],
  );

  Widget _info(String label, String valor) => SizedBox(
    width: 210,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          Text(valor, style: Theme.of(context).textTheme.titleLarge),
        ],
      ),
    ),
  );

  Widget _listaEstoque() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Posição de estoque',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (_veCusto)
            OutlinedButton.icon(
              onPressed: _abrirInv,
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Inventários'),
            ),
        ],
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _pesquisa,
        onSubmitted: (_) => setState(() {
          _termo = _pesquisa.text;
          _pagina = 0;
          _lista = _buscarLista();
        }),
        decoration: InputDecoration(
          labelText: 'Pesquisar produto por nome',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: IconButton(
            tooltip: 'Pesquisar',
            icon: const Icon(Icons.arrow_forward),
            onPressed: () => setState(() {
              _termo = _pesquisa.text;
              _pagina = 0;
              _lista = _buscarLista();
            }),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final filtro in [
            (true, 'Ativos'),
            (false, 'Inativos'),
            (null, 'Todos'),
          ])
            ChoiceChip(
              label: Text(filtro.$2),
              selected: _ativo == filtro.$1,
              onSelected: (_) => setState(() {
                _ativo = filtro.$1;
                _pagina = 0;
                _lista = _buscarLista();
              }),
            ),
          FilterChip(
            label: const Text('Reposição necessária'),
            selected: _reposicao,
            onSelected: (v) => setState(() {
              _reposicao = v;
              _pagina = 0;
              _lista = _buscarLista();
            }),
          ),
        ],
      ),
      const SizedBox(height: 12),
      FutureBuilder<EstoquePagina>(
        future: _lista,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator();
          }
          if (s.hasError || !s.hasData) return _erro(s.error, _atualizar);
          final p = s.data!;
          return Column(
            children: [
              if (p.rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(30),
                  child: Text('Nenhum produto encontrado.'),
                ),
              for (final r in p.rows)
                Card(
                  elevation: 0,
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    leading: Icon(
                      r['sn_alerta_reposicao'] == true
                          ? Icons.warning_amber_outlined
                          : Icons.inventory_2_outlined,
                      color: r['sn_alerta_reposicao'] == true
                          ? Theme.of(context).colorScheme.error
                          : brandColor,
                    ),
                    title: Text(r['nm_produto'].toString()),
                    subtitle: Text(
                      'Físico: ${r['qt_fisico']} • Reservado: ${r['qt_reservada']} • Em compra: ${r['qt_em_compra']}${r['sn_alerta_reposicao'] == true ? ' • Repor' : ''}${r['sn_ativo'] == false ? ' • Inativo' : ''}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${r['qt_disponivel']} disp.'),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                    onTap: () => _abrir(r['cd_produto'] as int),
                  ),
                ),
              _paginacao(
                _pagina,
                p.proxima,
                () => setState(() {
                  _pagina--;
                  _lista = _buscarLista();
                }),
                () => setState(() {
                  _pagina++;
                  _lista = _buscarLista();
                }),
              ),
            ],
          );
        },
      ),
    ],
  );

  Widget _movimentos() => FutureBuilder<EstoquePagina>(
    future: _historico,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      if (s.hasError || !s.hasData) return _erro(s.error, _atualizar);
      final p = s.data!;
      return Column(
        children: [
          if (p.rows.isEmpty) const Text('Nenhuma movimentação registrada.'),
          for (final m in p.rows)
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            rotuloMovimentoEstoque(m['tp_movimento']),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        Text(
                          '${quantidadeEstoque(m['qt_movimento']) > 0 ? '+' : ''}${m['qt_movimento']} un.',
                        ),
                      ],
                    ),
                    Text(
                      '${exibirDataCompra(m['dt_movimento'])} • Movimento ${m['cd_estoque_movimento']}',
                    ),
                    Text(
                      'Físico: ${m['qt_saldo_anterior']} → ${m['qt_saldo_posterior']}',
                    ),
                    Text(
                      'Custo do movimento: ${brlCompra(m['vl_custo_movimento'])} • Custo total após: ${brlCompra(m['vl_custo_posterior'])}',
                    ),
                    Text(m['ds_movimento'].toString()),
                    if (m['cd_compra_recebimento_item'] != null)
                      Text(
                        'Item recebido nº ${m['cd_compra_recebimento_item']}',
                      ),
                    if (m['cd_inventario_item'] != null)
                      Text('Item de inventário nº ${m['cd_inventario_item']}'),
                    if (m['cd_venda_entrega_item'] != null)
                      Text(
                        'Item de entrega de venda nº ${m['cd_venda_entrega_item']}',
                      ),
                    if (m['cd_devolucao_item'] != null)
                      Text('Item de devolução nº ${m['cd_devolucao_item']}'),
                  ],
                ),
              ),
            ),
          _paginacao(
            _paginaMov,
            p.proxima,
            () => setState(() {
              _paginaMov--;
              _historico = _acompanhar(_repo.movimentos(_produto!, _paginaMov));
            }),
            () => setState(() {
              _paginaMov++;
              _historico = _acompanhar(_repo.movimentos(_produto!, _paginaMov));
            }),
          ),
        ],
      );
    },
  );

  String _clienteNome(List<EstoqueRow> clientes, Object? id) {
    if (id == null) return 'Sem cliente';
    for (final c in clientes) {
      if (c['cd_cliente'] == id) return c['nm_cliente'].toString();
    }
    return 'Cliente cód. $id';
  }

  Widget _mostrarReservas(
    List<EstoqueRow> clientes,
  ) => FutureBuilder<EstoquePagina>(
    future: _reservas,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      if (s.hasError || !s.hasData) return _erro(s.error, _atualizar);
      final p = s.data!;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!_veCusto)
            const Text(
              'O total reservado inclui todas as reservas; seu histórico mostra somente registros autorizados pelo banco.',
            ),
          if (p.rows.isEmpty) const Text('Nenhuma reserva visível.'),
          for (final r in p.rows)
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Reserva ${r['cd_estoque_reserva']} • ${r['qt_reservada']} un.',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Chip(
                          label: Text(
                            situacaoReservaEstoque(r, DateTime.now().toUtc()),
                          ),
                        ),
                      ],
                    ),
                    Text(_clienteNome(clientes, r['cd_cliente'])),
                    Text('Cadastro: ${exibirDataProduto(r['dt_cadastro'])}'),
                    Text(
                      r['dt_validade'] == null
                          ? 'Sem vencimento'
                          : 'Validade: ${exibirDataProduto(r['dt_validade'])}',
                    ),
                    if (r['cd_venda_item'] != null)
                      Text('Vinculada ao item de venda ${r['cd_venda_item']}'),
                    if (r['ds_observacao'] != null)
                      Text(r['ds_observacao'].toString()),
                    if (r['dt_liberacao'] != null)
                      Text(
                        'Liberada em ${exibirDataProduto(r['dt_liberacao'])} • ${r['ds_motivo_liberacao']}',
                      ),
                    if (podeLiberarReservaEstoque(
                      widget.empresa.perfil,
                      _repo.usuario,
                      r,
                    ))
                      TextButton(
                        onPressed: () =>
                            _abrirAcao(AcaoEstoque.liberar, reserva: r),
                        child: const Text('Liberar reserva'),
                      ),
                  ],
                ),
              ),
            ),
          _paginacao(
            _paginaRes,
            p.proxima,
            () => setState(() {
              _paginaRes--;
              _reservas = _acompanhar(_repo.reservas(_produto!, _paginaRes));
            }),
            () => setState(() {
              _paginaRes++;
              _reservas = _acompanhar(_repo.reservas(_produto!, _paginaRes));
            }),
          ),
        ],
      );
    },
  );

  Widget _mostrarDetalhe(EstoqueDetalhe d, List<EstoqueRow> clientes) {
    final p = d.posicao;
    final c = d.custo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              p['nm_produto'].toString(),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            if (p['sn_alerta_reposicao'] == true)
              const Chip(label: Text('Reposição necessária')),
            if (p['sn_ativo'] == false) const Chip(label: Text('Inativo')),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    _info('Estoque físico', p['qt_fisico'].toString()),
                    _info('Reservado', p['qt_reservada'].toString()),
                    _info('Disponível', p['qt_disponivel'].toString()),
                    _info('Em compra', p['qt_em_compra'].toString()),
                    _info('Estoque mínimo', p['qt_estoque_minimo'].toString()),
                    if (_veCusto && c != null) ...[
                      _info(
                        'Custo médio unitário',
                        custoMedioEstoque(c['vl_custo_medio']),
                      ),
                      _info(
                        'Custo total do estoque',
                        brlCompra(c['vl_custo_total']),
                      ),
                      _info(
                        'Último movimento',
                        exibirDataCompra(c['dt_ultimo_movimento']),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            if (_admin)
              FilledButton.icon(
                onPressed: () => _abrirAcao(AcaoEstoque.movimento),
                icon: const Icon(Icons.swap_vert),
                label: const Text('Movimentar estoque'),
              ),
            if (_reservaPermitida && p['sn_ativo'] == true)
              OutlinedButton.icon(
                onPressed: quantidadeEstoque(p['qt_disponivel']) <= 0
                    ? null
                    : () => _abrirAcao(AcaoEstoque.reservar),
                icon: const Icon(Icons.lock_outline),
                label: const Text('Reservar mercadoria'),
              ),
          ],
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          children: [
            if (_veCusto)
              ChoiceChip(
                label: const Text('Movimentações'),
                selected: _movTab,
                onSelected: (_) => setState(() => _movTab = true),
              ),
            ChoiceChip(
              label: const Text('Reservas'),
              selected: !_movTab,
              onSelected: (_) => setState(() => _movTab = false),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_veCusto && _movTab) _movimentos() else _mostrarReservas(clientes),
      ],
    );
  }

  Widget _listaInventarios() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('Inventários', style: Theme.of(context).textTheme.headlineSmall),
          if (_admin)
            FilledButton.icon(
              onPressed: _novoInv,
              icon: const Icon(Icons.add),
              label: const Text('Novo inventário'),
            ),
        ],
      ),
      const SizedBox(height: 12),
      FutureBuilder<EstoquePagina>(
        future: _inventarios,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator();
          }
          if (s.hasError || !s.hasData) return _erro(s.error, _atualizar);
          final p = s.data!;
          return Column(
            children: [
              if (p.rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Nenhum inventário finalizado.'),
                ),
              for (final inv in p.rows)
                Card(
                  elevation: 0,
                  child: ListTile(
                    title: Text(
                      'Inventário nº ${inv['cd_inventario']} • ${exibirDataCompra(inv['dt_inventario'])}',
                    ),
                    subtitle: Text(inv['ds_observacao'].toString()),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _abrirInvDetalhe(inv),
                  ),
                ),
              _paginacao(
                _paginaInv,
                p.proxima,
                () => setState(() {
                  _paginaInv--;
                  _inventarios = _acompanhar(_repo.inventarios(_paginaInv));
                }),
                () => setState(() {
                  _paginaInv++;
                  _inventarios = _acompanhar(_repo.inventarios(_paginaInv));
                }),
              ),
            ],
          );
        },
      ),
    ],
  );

  Widget _detalheInventario() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Inventário nº ${_inventario!['cd_inventario']}',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      Text(exibirDataCompra(_inventario!['dt_inventario'])),
      Text(_inventario!['ds_observacao'].toString()),
      const SizedBox(height: 12),
      FutureBuilder<List<EstoqueRow>>(
        future: _itensInv,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator();
          }
          if (s.hasError || !s.hasData) return _erro(s.error, _atualizar);
          return Column(
            children: [
              for (final i in s.data!)
                Card(
                  elevation: 0,
                  child: ListTile(
                    title: Text(
                      (i['nm_produto'] ?? 'Produto cód. ${i['cd_produto']}')
                          .toString(),
                    ),
                    subtitle: Text(
                      'Sistema: ${i['qt_sistema']} • Contado: ${i['qt_contada']}${i['vl_custo_entrada_informado'] == null ? '' : ' • Custo documentado: ${brlCompra(i['vl_custo_entrada_informado'])}'}',
                    ),
                    trailing: Text(
                      'Dif. ${quantidadeEstoque(i['qt_diferenca']) > 0 ? '+' : ''}${i['qt_diferenca']}',
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );

  Widget _conteudo() {
    if (_novoInventario) {
      return FutureBuilder<List<EstoqueRow>>(
        future: _opcoesInv,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator();
          }
          if (s.hasError || !s.hasData) {
            return Column(
              children: [
                _erro(s.error, _novoInv),
                OutlinedButton(onPressed: _voltar, child: const Text('Voltar')),
              ],
            );
          }
          return InventarioForm(
            repo: _repo,
            produtos: s.data!,
            onVoltar: _voltar,
            onSalvo: (id) {
              _paginaInv = 0;
              _abrirInv(aviso: 'Inventário nº $id finalizado.');
            },
          );
        },
      );
    }
    if (_inventario != null) return _detalheInventario();
    if (_emInventarios) return _listaInventarios();
    if (_produto == null) return _listaEstoque();
    return FutureBuilder<EstoqueDetalhe>(
      future: _detalhe,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator();
        }
        if (s.hasError || !s.hasData) return _erro(s.error, _atualizar);
        final d = s.data!;
        return FutureBuilder<List<EstoqueRow>>(
          future: _clientes,
          builder: (context, cs) {
            if (cs.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            if (cs.hasError || !cs.hasData) return _erro(cs.error, _atualizar);
            if (_acao != null) {
              return EstoqueForm(
                repo: _repo,
                acao: _acao!,
                reserva: _reserva,
                detalhe: d,
                clientes: cs.data!,
                onVoltar: _voltar,
                onSalvo: () {
                  _movTab = _acao == AcaoEstoque.movimento;
                  _abrir(_produto!, aviso: 'Operação registrada com sucesso.');
                },
              );
            }
            return _mostrarDetalhe(d, cs.data!);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      leading: _form
          ? null
          : IconButton(
              tooltip: 'Voltar',
              onPressed: _voltar,
              icon: const Icon(Icons.arrow_back),
            ),
      title: const Text('Estoque'),
      actions: [
        if (!_form)
          IconButton(
            tooltip: 'Atualizar',
            onPressed: _atualizar,
            icon: const Icon(Icons.refresh),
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
                _conteudo(),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

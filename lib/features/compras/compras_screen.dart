import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../auth/session_controller.dart';
import '../empresa/empresa_acesso.dart';
import 'compra_form.dart';
import 'compra_model.dart';
import 'compra_operacao.dart';
import 'compra_repository.dart';

class ComprasScreen extends StatefulWidget {
  const ComprasScreen({
    super.key,
    required this.controller,
    required this.empresa,
    required this.onBack,
    this.contasAPagar = false,
  });
  final SessionController controller;
  final EmpresaAcesso empresa;
  final VoidCallback onBack;
  final bool contasAPagar;
  @override
  State<ComprasScreen> createState() => _ComprasScreenState();
}

class _ComprasScreenState extends State<ComprasScreen> {
  late final CompraRepository _repo;
  late Future<List<List<CompraRow>>> _opcoes;
  late Future<CompraPagina> _lista;
  Future<CompraDetalhe>? _detalhe;
  int? _compra, _fornecedor;
  String? _situacao;
  bool _nova = false;
  late bool _somenteAbertas;
  int _pagina = 0;
  AcaoCompra? _acao;
  CompraRow? _pagamento;
  String? _aviso;
  bool get _grava => compraPodeGravar(widget.empresa.perfil);
  bool get _admin => compraPodeEstornar(widget.empresa.perfil);
  bool get _form => _nova || _acao != null;

  @override
  void initState() {
    super.initState();
    _repo = CompraRepository(
      widget.controller.client,
      widget.empresa,
      widget.controller.session!.user.id,
    );
    _somenteAbertas = widget.contasAPagar;
    _opcoes = _buscarOpcoes();
    _lista = _buscarLista();
  }

  Future<T> _acompanhar<T>(Future<T> f) {
    f.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return f;
  }

  Future<List<List<CompraRow>>> _buscarOpcoes() => Future.wait([
    _repo.opcoes('fornecedor'),
    _repo.opcoes('produto'),
    _repo.opcoes('conta_financeira'),
    _repo.opcoes('forma_pagamento'),
  ]);
  Future<CompraPagina> _buscarLista() => _acompanhar(
    _repo.listar(
      indice: _pagina,
      somenteAbertas: _somenteAbertas,
      fornecedor: _fornecedor,
      situacao: _situacao,
    ),
  );
  Future<CompraDetalhe> _buscarDetalhe(int id) =>
      _acompanhar(_repo.detalhe(id));

  void _abrir(int id, {String? aviso}) => setState(() {
    _compra = id;
    _nova = false;
    _acao = null;
    _pagamento = null;
    _aviso = aviso;
    _detalhe = _buscarDetalhe(id);
  });
  void _voltarLista({String? aviso, bool atualizaOpcoes = false}) =>
      setState(() {
        _compra = null;
        _nova = false;
        _acao = null;
        _pagamento = null;
        _aviso = aviso;
        if (atualizaOpcoes) _opcoes = _buscarOpcoes();
        _lista = _buscarLista();
      });
  void _voltar() {
    if (_form) {
      if (_compra != null) {
        _abrir(_compra!);
      } else {
        _voltarLista(atualizaOpcoes: true);
      }
    } else if (_compra != null) {
      _voltarLista();
    } else {
      widget.onBack();
    }
  }

  void _atualizar() => setState(() {
    _opcoes = _buscarOpcoes();
    if (_compra == null) {
      _lista = _buscarLista();
    } else {
      _detalhe = _buscarDetalhe(_compra!);
    }
    _aviso = null;
  });
  void _abrirAcao(AcaoCompra acao, {CompraRow? pagamento}) => setState(() {
    _acao = acao;
    _pagamento = pagamento;
    _aviso = null;
  });

  String _nome(List<CompraRow> opcoes, String tipo, Object? id) {
    if (id == null) return '—';
    for (final r in opcoes) {
      if (r['cd_$tipo'] == id) return r['nm_$tipo'].toString();
    }
    return 'Código $id';
  }

  String _situacaoRecebimento(Object? s) => switch (s) {
    'ABERTA' => 'Aguardando mercadorias',
    'RECEBIDA_PARCIAL' => 'Recebida parcialmente',
    'RECEBIDA' => 'Recebida',
    'CANCELADA' => 'Cancelada',
    _ => s.toString(),
  };

  Widget _erro(Object? e, {VoidCallback? tentar}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      MessageBox(
        mensagemCompra(e ?? StateError('Consulta indisponível')),
        error: true,
      ),
      if (tentar != null)
        TextButton(onPressed: tentar, child: const Text('Atualizar')),
    ],
  );

  Widget _listaCompras(List<List<CompraRow>> opcoes) {
    final fornecedores = opcoes[0].toList()
      ..sort(
        (a, b) => a['nm_fornecedor'].toString().compareTo(
          b['nm_fornecedor'].toString(),
        ),
      );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              widget.contasAPagar ? 'Contas a pagar por compra' : 'Compras',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            if (_grava && !widget.contasAPagar)
              FilledButton.icon(
                onPressed: () => setState(() {
                  _nova = true;
                  _aviso = null;
                }),
                icon: const Icon(Icons.add),
                label: const Text('Nova compra'),
              ),
            if (_admin)
              OutlinedButton.icon(
                onPressed: () => _abrirAcao(AcaoCompra.conta),
                icon: const Icon(Icons.account_balance_wallet_outlined),
                label: const Text('Nova conta financeira'),
              ),
          ],
        ),
        if (_admin && ativosCompra(opcoes[2], 'conta_financeira').isEmpty) ...[
          const SizedBox(height: 10),
          const MessageBox(
            'Ainda não há conta financeira ativa. Cadastre uma conta antes de efetuar pagamentos.',
          ),
        ],
        const SizedBox(height: 16),
        escolhaCompra(
          'fornecedor',
          'Fornecedor',
          fornecedores,
          _fornecedor,
          (v) => setState(() {
            _fornecedor = v;
            _pagina = 0;
            _lista = _buscarLista();
          }),
          vazio: 'Todos',
        ),
        DropdownButtonFormField<String>(
          initialValue: _situacao ?? '',
          decoration: const InputDecoration(
            labelText: 'Situação do recebimento',
          ),
          items: const [
            DropdownMenuItem(value: '', child: Text('Todas')),
            DropdownMenuItem(
              value: 'ABERTA',
              child: Text('Aguardando mercadorias'),
            ),
            DropdownMenuItem(
              value: 'RECEBIDA_PARCIAL',
              child: Text('Recebida parcialmente'),
            ),
            DropdownMenuItem(value: 'RECEBIDA', child: Text('Recebida')),
            DropdownMenuItem(value: 'CANCELADA', child: Text('Cancelada')),
          ],
          onChanged: (v) => setState(() {
            _situacao = v == '' ? null : v;
            _pagina = 0;
            _lista = _buscarLista();
          }),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _somenteAbertas,
          title: const Text('Somente compras com saldo a pagar'),
          onChanged: (v) => setState(() {
            _somenteAbertas = v ?? false;
            _pagina = 0;
            _lista = _buscarLista();
          }),
        ),
        FutureBuilder<CompraPagina>(
          future: _lista,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            if (s.hasError || !s.hasData) {
              return _erro(s.error, tentar: _atualizar);
            }
            final dados = s.data!;
            return Column(
              children: [
                if (dados.rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(28),
                    child: Text('Nenhuma compra encontrada.'),
                  ),
                for (final r in dados.rows)
                  Card(
                    elevation: 0,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      leading: const Icon(
                        Icons.shopping_cart_outlined,
                        color: brandColor,
                      ),
                      title: Text(
                        'Compra ${r['cd_compra']} • ${_nome(opcoes[0], 'fornecedor', r['cd_fornecedor'])}',
                      ),
                      subtitle: Text(
                        '${exibirDataCompra(r['dt_compra'])} • ${_situacaoRecebimento(r['tp_recebimento'])}\nTotal: ${brlCompra(r['vl_total'])} • A pagar: ${brlCompra(r['vl_saldo_a_pagar'])}',
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _abrir(r['cd_compra'] as int),
                    ),
                  ),
                Row(
                  children: [
                    Text('Página ${_pagina + 1}'),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Anterior',
                      icon: const Icon(Icons.chevron_left),
                      onPressed: _pagina == 0
                          ? null
                          : () => setState(() {
                              _pagina--;
                              _lista = _buscarLista();
                            }),
                    ),
                    IconButton(
                      tooltip: 'Próxima',
                      icon: const Icon(Icons.chevron_right),
                      onPressed: !dados.proxima
                          ? null
                          : () => setState(() {
                              _pagina++;
                              _lista = _buscarLista();
                            }),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _info(String label, String texto) => SizedBox(
    width: 220,
    child: Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          Text(texto, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    ),
  );
  Widget _secao(String titulo) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(titulo, style: Theme.of(context).textTheme.titleLarge),
  );

  Widget _mostrarDetalhe(CompraDetalhe d, List<List<CompraRow>> opcoes) {
    final c = d.compra, r = d.resumo;
    final cancelada = c['dt_cancelamento'] != null;
    final temSaldo = centavosBancoCompra(r['vl_saldo_a_pagar']) > 0;
    final pendente = (r['qt_pendente'] as num) > 0;
    final pagamentoAtivo = d.pagamentos.any(
      (p) => p['cd_caixa_movimento_estorno'] == null,
    );
    String produto(Object? id) => _nome(opcoes[1], 'produto', id);
    String itemNome(Object? id) {
      for (final i in d.itens) {
        if (i['cd_compra_item'] == id) return produto(i['cd_produto']);
      }
      return 'Item $id';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Compra nº ${c['cd_compra']}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Chip(label: Text(_situacaoRecebimento(r['tp_recebimento']))),
          ],
        ),
        Text(
          '${_nome(opcoes[0], 'fornecedor', c['cd_fornecedor'])} • ${exibirDataCompra(c['dt_compra'])}',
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
                    _info('Valor total', brlCompra(c['vl_total'])),
                    _info('Saldo a pagar', brlCompra(r['vl_saldo_a_pagar'])),
                    _info('Principal baixado', brlCompra(r['vl_baixado'])),
                    _info(
                      'Recebido / pendente',
                      '${r['qt_recebida']} / ${r['qt_pendente']}',
                    ),
                    _info('Bruto', brlCompra(c['vl_bruto'])),
                    _info('Desconto', brlCompra(c['vl_desconto'])),
                    _info('Frete', brlCompra(c['vl_frete'])),
                    _info(
                      'Acréscimo financeiro',
                      brlCompra(c['vl_acrescimo_financeiro']),
                    ),
                    if (c['nr_pedido'] != null)
                      _info('Pedido', c['nr_pedido'].toString()),
                    if (c['nr_nota_fiscal'] != null)
                      _info('Nota fiscal', c['nr_nota_fiscal'].toString()),
                  ],
                ),
                if (c['ds_observacao'] != null)
                  Text(c['ds_observacao'].toString()),
                if (cancelada)
                  MessageBox(
                    'Cancelada. Motivo: ${c['ds_motivo_cancelamento']}',
                  ),
              ],
            ),
          ),
        ),
        if (!cancelada && _grava)
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              if (pendente)
                FilledButton.icon(
                  onPressed: () => _abrirAcao(AcaoCompra.receber),
                  icon: const Icon(Icons.local_shipping_outlined),
                  label: const Text('Receber mercadorias'),
                ),
              if (temSaldo)
                OutlinedButton.icon(
                  onPressed: ativosCompra(opcoes[2], 'conta_financeira').isEmpty
                      ? null
                      : () => _abrirAcao(AcaoCompra.pagar),
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Pagar parcelas'),
                ),
              if (temSaldo &&
                  _admin &&
                  ativosCompra(opcoes[2], 'conta_financeira').isEmpty)
                OutlinedButton.icon(
                  onPressed: () => _abrirAcao(AcaoCompra.conta),
                  icon: const Icon(Icons.add),
                  label: const Text('Cadastrar conta financeira'),
                ),
              if (_admin && d.entregas.isEmpty && !pagamentoAtivo)
                TextButton(
                  onPressed: () => _abrirAcao(AcaoCompra.cancelar),
                  child: const Text('Cancelar compra'),
                ),
            ],
          ),
        _secao('Itens da compra'),
        for (final i in d.itens)
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    produto(i['cd_produto']),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    'Quantidade: ${i['qt_produto']} • Recebida: ${i['qt_recebida']} • Pendente: ${i['qt_pendente']}',
                  ),
                  Text(
                    'Unitário: R\$ ${i['vl_unitario']} • Custo total: ${brlCompra(i['vl_custo_total'])}',
                  ),
                  Text('Custo recebido: ${brlCompra(i['vl_custo_recebido'])}'),
                ],
              ),
            ),
          ),
        _secao('Parcelas a pagar'),
        for (final p in d.parcelas)
          Card(
            elevation: 0,
            child: ListTile(
              title: Text(
                'Parcela ${p['nr_parcela']} • ${exibirDataCompra(p['dt_vencimento'])}',
              ),
              subtitle: Text(
                '${p['tp_situacao']} • Valor: ${brlCompra(p['vl_parcela'])} • Baixado: ${brlCompra(p['vl_baixado'])}',
              ),
              trailing: Text(brlCompra(p['vl_saldo'])),
            ),
          ),
        _secao('Recebimentos de mercadorias'),
        if (d.entregas.isEmpty) const Text('Nenhuma entrega registrada.'),
        for (final entrega in d.entregas.reversed)
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Entrega ${entrega['cd_compra_recebimento']} • ${exibirDataCompra(entrega['dt_recebimento'])}',
                  ),
                  for (final i in d.entregaItens.where(
                    (i) =>
                        i['cd_compra_recebimento'] ==
                        entrega['cd_compra_recebimento'],
                  ))
                    Text(
                      '${itemNome(i['cd_compra_item'])} • ${i['qt_recebida']} un. • ${brlCompra(i['vl_custo_recebido'])}',
                    ),
                  if (entrega['ds_observacao'] != null)
                    Text(entrega['ds_observacao'].toString()),
                ],
              ),
            ),
          ),
        _secao('Pagamentos'),
        if (d.pagamentos.isEmpty) const Text('Nenhum pagamento registrado.'),
        for (final p in d.pagamentos)
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Pagamento ${p['cd_pagamento']} • ${exibirDataCompra(p['dt_pagamento'])}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Chip(
                        label: Text(
                          p['cd_caixa_movimento_estorno'] == null
                              ? 'Efetivado'
                              : 'Estornado',
                        ),
                      ),
                    ],
                  ),
                  Text('Total do pagamento: ${brlCompra(p['vl_pagamento'])}'),
                  Text(
                    'Conta: ${_nome(opcoes[2], 'conta_financeira', p['cd_conta_financeira'])} • Forma: ${_nome(opcoes[3], 'forma_pagamento', p['cd_forma_pagamento'])}',
                  ),
                  for (final i in d.pagamentoItens.where(
                    (i) => i['cd_pagamento'] == p['cd_pagamento'],
                  ))
                    Text(
                      'Parcela cód. ${i['cd_compra_parcela']} • Principal ${brlCompra(i['vl_baixa'])} • Pago ${brlCompra(i['vl_pago'])}',
                    ),
                  if (p['ds_observacao'] != null)
                    Text(p['ds_observacao'].toString()),
                  if (_admin && p['cd_caixa_movimento_estorno'] == null)
                    TextButton(
                      onPressed: () =>
                          _abrirAcao(AcaoCompra.estornar, pagamento: p),
                      child: const Text('Estornar pagamento integral'),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _operacao(List<List<CompraRow>> opcoes, CompraDetalhe? d) {
    return CompraOperacao(
      repo: _repo,
      acao: _acao!,
      detalhe: d,
      pagamento: _pagamento,
      contas: opcoes[2],
      formas: opcoes[3],
      nomeProduto: (id) => _nome(opcoes[1], 'produto', id),
      onVoltar: _voltar,
      onSalvo: () {
        final id = _compra;
        if (id == null) {
          _voltarLista(
            aviso: 'Conta financeira cadastrada.',
            atualizaOpcoes: true,
          );
        } else {
          if (_acao == AcaoCompra.conta) _opcoes = _buscarOpcoes();
          _abrir(id, aviso: 'Operação registrada com sucesso.');
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: _form
            ? null
            : IconButton(
                tooltip: 'Voltar',
                onPressed: _voltar,
                icon: const Icon(Icons.arrow_back),
              ),
        title: Text(widget.contasAPagar ? 'Contas a pagar' : 'Compras'),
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
              constraints: const BoxConstraints(maxWidth: 1000),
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
                  FutureBuilder<List<List<CompraRow>>>(
                    future: _opcoes,
                    builder: (context, s) {
                      if (s.connectionState != ConnectionState.done) {
                        return const LinearProgressIndicator();
                      }
                      if (s.hasError || !s.hasData) {
                        return _erro(s.error, tentar: _atualizar);
                      }
                      final opcoes = s.data!;
                      if (_nova) {
                        return NovaCompraForm(
                          repo: _repo,
                          fornecedores: opcoes[0],
                          produtos: opcoes[1],
                          onVoltar: _voltar,
                          onSalvo: (id) =>
                              _abrir(id, aviso: 'Compra registrada.'),
                        );
                      }
                      if (_compra == null) {
                        if (_acao == AcaoCompra.conta) {
                          return _operacao(opcoes, null);
                        }
                        return _listaCompras(opcoes);
                      }
                      return FutureBuilder<CompraDetalhe>(
                        future: _detalhe,
                        builder: (context, ds) {
                          if (ds.connectionState != ConnectionState.done) {
                            return const LinearProgressIndicator();
                          }
                          if (ds.hasError || !ds.hasData) {
                            return _erro(ds.error, tentar: _atualizar);
                          }
                          if (_acao != null) return _operacao(opcoes, ds.data!);
                          return _mostrarDetalhe(ds.data!, opcoes);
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

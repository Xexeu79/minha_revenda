import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_theme.dart';
import '../auth/session_controller.dart';
import '../compras/compra_model.dart';
import '../empresa/empresa_acesso.dart';
import 'venda_dialog.dart';
import 'venda_form.dart';
import 'venda_model.dart';
import 'venda_repository.dart';

class VendasScreen extends StatefulWidget {
  const VendasScreen({
    super.key,
    required this.controller,
    required this.empresa,
    required this.onBack,
  });
  final SessionController controller;
  final EmpresaAcesso empresa;
  final VoidCallback onBack;
  @override
  State<VendasScreen> createState() => _VendasScreenState();
}

class _VendasScreenState extends State<VendasScreen> {
  late final VendaRepository _repo;
  late Future<({List<VendaRow> vendas, List<VendaRow> clientes})> _lista;
  Future<({VendaRow venda, List<VendaRow> produtos, List<VendaRow> clientes})>?
  _detalhe;
  int _pagina = 0;
  int? _id;
  String? _situacao, _erro;
  bool _busy = false;
  bool _revisar = false;
  bool get _grava => vendaGrava(widget.empresa.perfil);
  bool get _admin => vendaAdmin(widget.empresa.perfil);
  @override
  void initState() {
    super.initState();
    _repo = VendaRepository(
      widget.controller.client,
      widget.empresa,
      widget.controller.session!.user.id,
    );
    _lista = _carregar();
  }

  Future<({List<VendaRow> vendas, List<VendaRow> clientes})> _carregar() async {
    final vendas = await _repo.listar(_pagina, _situacao);
    final clientes = await _repo.clientes();
    return (vendas: vendas, clientes: clientes);
  }

  Future<({VendaRow venda, List<VendaRow> produtos, List<VendaRow> clientes})>
  _carregarDetalhe(int id) async {
    final venda = await _repo.detalhe(id);
    final produtos = await _repo.produtos();
    final clientes = await _repo.clientes();
    return (venda: venda, produtos: produtos, clientes: clientes);
  }

  void _abrir(int id) => setState(() {
    _revisar = false;
    _id = id;
    _detalhe = _carregarDetalhe(id);
    _erro = null;
  });
  void _atualizar() => setState(() {
    _erro = null;
    if (_id == null) {
      _lista = _carregar();
    } else {
      _detalhe = _carregarDetalhe(_id!);
    }
  });
  void _voltar() {
    if (_busy) return;
    if (_id != null) {
      setState(() {
        _id = null;
        _detalhe = null;
        _erro = null;
        _lista = _carregar();
      });
    } else {
      widget.onBack();
    }
  }

  Future<void> _nova() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _erro = null;
    });
    try {
      final clientes = await _repo.clientes();
      final produtos = await _repo.produtos();
      final formas = await _repo.todos(
        'forma_pagamento',
        'cd_forma_pagamento,nm_forma_pagamento',
        'cd_forma_pagamento',
        filtros: {'sn_ativo': true},
      );
      final contas = await _repo.todos(
        'conta_financeira',
        'cd_conta_financeira,nm_conta_financeira',
        'cd_conta_financeira',
        filtros: {'sn_ativo': true},
      );
      if (!mounted) return;
      final id = await Navigator.push<int>(
        context,
        MaterialPageRoute(
          builder: (ctx) => VendaForm(
            repo: _repo,
            clientes: clientes,
            produtos: produtos,
            formas: formas,
            contas: contas,
            onSalva: (id) => Navigator.pop(ctx, id),
          ),
        ),
      );
      if (mounted && id != null) _abrir(id);
    } catch (e) {
      if (mounted) setState(() => _erro = mensagemVenda(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _nome(List<VendaRow> rows, String tipo, Object? id) {
    if (id == null) return 'Sem cliente identificado';
    for (final r in rows) {
      if (r['cd_$tipo'] == id) return r['nm_$tipo'].toString();
    }
    return '#$id';
  }

  // Ações são confirmadas uma a uma. Em caso incerto, não repetir antes de
  // atualizar o histórico; operações com UUID consultam a chave quando possível.
  Future<void> _acao(
    String tipo,
    VendaRow venda, {
    VendaRow? item,
    List<VendaRow> aut = const [],
  }) async {
    if (_busy || _revisar) return;
    final quantidade = TextEditingController(
      text: item == null
          ? ''
          : tipo == 'reservar'
          ? (idVenda(item['qt_pendente']) - idVenda(item['qt_reservada']))
                .toString()
          : idVenda(item['qt_pendente']).toString(),
    );
    final motivo = TextEditingController(),
        data = TextEditingController(text: textoDataCompra(hojeCompra()));
    int? autorizacao;
    final op = operacaoCompra();
    final titulo = switch (tipo) {
      'entregar' => 'Registrar entrega',
      'reservar' => 'Reservar para a venda',
      'autorizar' => 'Autorizar venda abaixo do custo',
      _ => 'Cancelar venda',
    };
    setState(() => _busy = true);
    try {
      final ok = await mostrarModalVenda<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, change) => AlertDialog(
            title: Text(titulo),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (tipo == 'entregar') ...[
                      const Text(
                        'Confirme apenas mercadoria efetivamente entregue. A operação baixa o estoque.',
                      ),
                      campoVenda(data, 'Data (DD/MM/AAAA)'),
                    ],
                    if (tipo != 'cancelar')
                      campoVenda(quantidade, 'Quantidade', numero: true),
                    if (tipo == 'entregar')
                      listaVenda<
                        int
                      >('Autorização de custo (se exigida)', autorizacao ?? 0, [
                        (0, 'Sem autorização'),
                        for (final a in aut.where(
                          (r) =>
                              r['sn_utilizada'] == false &&
                              r['qt_entregue_anterior'] == item!['qt_entregue'],
                        ))
                          (
                            idVenda(a['cd_venda_autorizacao']),
                            '#${a['cd_venda_autorizacao']} • ${a['qt_autorizada']} un.',
                          ),
                      ], (v) => change(() => autorizacao = v == 0 ? null : v)),
                    if (tipo == 'cancelar')
                      const Text(
                        'Somente venda sem entrega, sem recebimento ativo e sem impedimento financeiro.',
                      ),
                    if (tipo != 'reservar')
                      campoVenda(
                        motivo,
                        tipo == 'entregar'
                            ? 'Observação'
                            : 'Motivo obrigatório',
                      ),
                    SelectableText(
                      'Chave: $op',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Voltar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Confirmar'),
              ),
            ],
          ),
        ),
      );
      if (ok != true || !mounted) return;
      setState(() {
        _busy = true;
        _erro = null;
      });
      final vn = idVenda(venda['cd_venda']);
      final ds = motivo.text.trim();
      if (tipo == 'cancelar') {
        if (ds.isEmpty) {
          throw const FormatException('Informe o motivo do cancelamento.');
        }
        await _repo.rpc('fn_cancelar_venda', {
          'p_venda': vn,
          'p_motivo': ds,
        }, admin: true);
      } else {
        final linha = item!;
        final vi = idVenda(linha['cd_venda_item']);
        final qt = inteiroCompra(quantidade.text);
        final pend = idVenda(linha['qt_pendente']);
        if (qt > pend) {
          throw const FormatException('Quantidade superior ao pendente.');
        }
        if (tipo == 'reservar') {
          if (qt > pend - idVenda(linha['qt_reservada'])) {
            throw const FormatException(
              'Quantidade superior ao pendente sem reserva.',
            );
          }
          await _repo.rpc('fn_reservar_item_venda', {
            'p_venda_item': vi,
            'p_quantidade': qt,
          });
        } else if (tipo == 'autorizar') {
          if (ds.isEmpty) {
            throw const FormatException('Informe o motivo da autorização.');
          }
          await _repo.rpc('fn_autorizar_item_venda', {
            'p_venda_item': vi,
            'p_quantidade': qt,
            'p_operacao': op,
            'p_motivo': ds,
          }, admin: true);
        } else {
          final dt = dataCompra(data.text);
          validarDataLancamentoCompra(
            dt,
            minima: DateTime.parse('${venda['dt_venda']}T00:00:00Z'),
          );
          await _repo.rpc('fn_registrar_entrega_venda', {
            'p_venda': vn,
            'p_data': isoCompra(dt),
            'p_itens': [
              {
                'cd_venda_item': vi,
                'qt_entregue': qt,
                'cd_venda_autorizacao': autorizacao,
              },
            ],
            'p_operacao': op,
            'p_obs': opcionalCompra(ds),
          });
        }
      }
      if (mounted) _atualizar();
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = mensagemVenda(e);
          if (e is! FormatException &&
              (e is! PostgrestException ||
                  ![
                    '23514',
                    '23503',
                    '42501',
                    '22P02',
                    '22003',
                    '40001',
                    '40P01',
                  ].contains(e.code))) {
            _revisar = true;
            _erro =
                '$_erro Chave: $op. Atualize e confira as entregas/reservas antes de repetir.';
          }
          // Recarrega os dados antes de habilitar nova ação.
          if (_id != null) _detalhe = _carregarDetalhe(_id!);
        });
      }
    } finally {
      quantidade.dispose();
      motivo.dispose();
      data.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _erroCarga() => const MessageBox(
    'Não foi possível carregar os dados. Atualize ou confira a API do schema revenda.',
    error: true,
  );
  Widget
  _listaWidget() => FutureBuilder<({List<VendaRow> vendas, List<VendaRow> clientes})>(
    future: _lista,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      if (s.hasError || !s.hasData) return _erroCarga();
      final d = s.data!;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (_grava)
                FilledButton.icon(
                  onPressed: _busy ? null : _nova,
                  icon: const Icon(Icons.add),
                  label: const Text('Nova venda'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          listaVenda<String>(
            'Situação da entrega',
            _situacao ?? 'TODAS',
            const [
              ('TODAS', 'Todas'),
              ('ABERTA', 'Aberta'),
              ('ENTREGA_PARCIAL', 'Entrega parcial'),
              ('ENTREGUE', 'Entregue'),
              ('CANCELADA', 'Cancelada'),
            ],
            _busy
                ? null
                : (v) => setState(() {
                    _situacao = v == 'TODAS' ? null : v;
                    _pagina = 0;
                    _lista = _carregar();
                  }),
          ),
          if (d.vendas.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Nenhuma venda encontrada.'),
            ),
          for (final v in d.vendas.take(25))
            Card(
              child: ListTile(
                title: Text(
                  '#${v['cd_venda']} • ${_nome(d.clientes, 'cliente', v['cd_cliente'])}',
                ),
                subtitle: Text(
                  '${exibirDataCompra(v['dt_venda'])} • ${situacaoVenda(v['tp_entrega'] as String?)}\nPendente: ${v['qt_pendente']} un. • ${v['tp_condicao_pagamento']}',
                ),
                trailing: Text(
                  brlCompra(v['vl_total']),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onTap: _busy ? null : () => _abrir(idVenda(v['cd_venda'])),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: _pagina == 0 || _busy
                    ? null
                    : () => setState(() {
                        _pagina--;
                        _lista = _carregar();
                      }),
                child: const Text('Anterior'),
              ),
              Text('Página ${_pagina + 1}'),
              TextButton(
                onPressed: d.vendas.length <= 25 || _busy
                    ? null
                    : () => setState(() {
                        _pagina++;
                        _lista = _carregar();
                      }),
                child: const Text('Próxima'),
              ),
            ],
          ),
        ],
      );
    },
  );
  Widget
  _detalheWidget() => FutureBuilder<({VendaRow venda, List<VendaRow> produtos, List<VendaRow> clientes})>(
    future: _detalhe,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      if (s.hasError || !s.hasData) return _erroCarga();
      final d = s.data!, v = d.venda;
      final itens = v['itens'] as List<VendaRow>,
          parcelas = v['parcelas'] as List<VendaRow>,
          auth = v['autorizacoes'] as List<VendaRow>;
      final fin = v['financeiro'] as VendaRow?, lucro = v['lucro'] as VendaRow?;
      final aberta = v['dt_cancelamento'] == null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Venda #${v['cd_venda']}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Text(
            '${_nome(d.clientes, 'cliente', v['cd_cliente'])} • ${exibirDataCompra(v['dt_venda'])}',
          ),
          const SizedBox(height: 12),
          MessageBox(
            '${situacaoVenda(v['tp_entrega'] as String?)} • ${v['tp_condicao_pagamento']}\nTotal: ${brlCompra(v['vl_total'])}\nDesconto itens: ${brlCompra(v['vl_desconto_itens'])} • Global: ${brlCompra(v['vl_desconto'])}\nAcréscimo financeiro: ${brlCompra(v['vl_acrescimo_financeiro'])}',
          ),
          if (v['ds_observacao'] != null) Text(v['ds_observacao'].toString()),
          if (!aberta)
            Text('Motivo do cancelamento: ${v['ds_motivo_cancelamento']}'),
          if (fin != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Financeiro: ${situacaoVenda(fin['tp_financeiro'] as String?)}\nRecebido: ${brlCompra(fin['vl_recebido'])}\nSaldo: ${brlCompra(fin['vl_saldo'])}',
                ),
              ),
            ),
          if (lucro != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Resultado das entregas (líquido de devoluções)\nReceita: ${brlCompra(lucro['vl_receita_liquida'])}\nCusto efetivo: ${brlCompra(lucro['vl_custo'])}\nLucro bruto: ${brlCompra(lucro['vl_lucro_bruto'])}',
                ),
              ),
            ),
          const SizedBox(height: 12),
          const Text(
            'Itens e entregas',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          for (final i in itens)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _nome(d.produtos, 'produto', i['cd_produto']),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${i['tp_atendimento']} • ${i['qt_produto']} × ${brlCompra(i['vl_preco_unitario'])} • Líquido: ${brlCompra(i['vl_liquido'])}',
                    ),
                    Text(
                      'Entregue: ${i['qt_entregue']} • Reservado: ${i['qt_reservada']} • Pendente: ${i['qt_pendente']}',
                    ),
                    if (aberta &&
                        idVenda(i['qt_pendente']) > 0 &&
                        i['sn_requer_autorizacao_inicial'] == true)
                      const Text(
                        'Atenção: estimativa inicial abaixo do custo. O banco reavalia na entrega.',
                      ),
                    if (aberta &&
                        idVenda(i['qt_pendente']) > 0 &&
                        i['sn_custo_indefinido_inicial'] == true)
                      const Text(
                        'Custo inicial indefinido; será apurado na entrega.',
                      ),
                    if (aberta &&
                        _grava &&
                        !_revisar &&
                        idVenda(i['qt_pendente']) > 0)
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          FilledButton(
                            onPressed: _busy
                                ? null
                                : () => _acao(
                                    'entregar',
                                    v,
                                    item: i,
                                    aut: auth
                                        .where(
                                          (a) =>
                                              a['cd_venda_item'] ==
                                              i['cd_venda_item'],
                                        )
                                        .toList(),
                                  ),
                            child: const Text('Registrar entrega'),
                          ),
                          if (idVenda(i['qt_pendente']) >
                              idVenda(i['qt_reservada']))
                            OutlinedButton(
                              onPressed: _busy
                                  ? null
                                  : () => _acao('reservar', v, item: i),
                              child: const Text('Reservar saldo'),
                            ),
                          if (_admin)
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () => _acao('autorizar', v, item: i),
                              child: const Text('Autorizar abaixo do custo'),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          const Text(
            'Histórico de entregas',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          for (final e in v['entregas'] as List<VendaRow>)
            Card(
              child: ListTile(
                title: Text(
                  'Entrega #${e['cd_venda_entrega']} • ${exibirDataCompra(e['dt_entrega'])}',
                ),
                subtitle: SelectableText('Operação: ${e['cd_operacao']}'),
              ),
            ),
          if (_revisar) ...[
            const MessageBox(
              'Resultado incerto: confira o histórico e os saldos antes de habilitar outra operação.',
              error: true,
            ),
            OutlinedButton(
              onPressed: _busy ? null : () => setState(() => _revisar = false),
              child: const Text('Conferi o histórico e os saldos'),
            ),
          ],
          const SizedBox(height: 12),
          const Text(
            'Contas a receber',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          for (final p in parcelas)
            Card(
              child: ListTile(
                title: Text(
                  p['tp_parcela'] == 'ENTRADA'
                      ? 'Entrada'
                      : 'Parcela ${p['nr_parcela']}',
                ),
                subtitle: Text(
                  '${p['dt_vencimento'] == null ? 'Sem vencimento' : exibirDataCompra(p['dt_vencimento'])} • ${situacaoVenda(p['tp_status'] as String?)}\nSaldo: ${brlCompra(p['vl_saldo'])}',
                ),
                trailing: Text(brlCompra(p['vl_parcela'])),
              ),
            ),
          if (aberta && _admin && !_revisar && idVenda(v['qt_entregue']) == 0)
            OutlinedButton(
              onPressed: _busy ? null : () => _acao('cancelar', v),
              child: const Text('Cancelar venda'),
            ),
          if (aberta && idVenda(v['qt_entregue']) > 0)
            const Text(
              'Para venda com entrega, utilize o futuro módulo de devoluções.',
            ),
          SelectableText(
            'Operação: ${v['cd_operacao']}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      );
    },
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        onPressed: _busy ? null : _voltar,
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Vendas e encomendas'),
      actions: [
        IconButton(
          tooltip: 'Atualizar',
          onPressed: _busy ? null : _atualizar,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_erro != null) MessageBox(_erro!, error: true),
                if (_busy) const LinearProgressIndicator(),
                const SizedBox(height: 8),
                if (_id == null) _listaWidget() else _detalheWidget(),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

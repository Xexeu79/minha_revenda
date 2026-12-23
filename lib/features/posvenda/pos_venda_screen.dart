import 'package:material_ui/material_ui.dart';

import '../auth/session_controller.dart';
import '../compras/compra_model.dart';
import '../empresa/empresa_acesso.dart';
import '../receber/receber_model.dart';
import '../vendas/venda_dialog.dart';
import '../vendas/venda_model.dart';
import 'pos_venda_form.dart';
import 'pos_venda_model.dart';
import 'pos_venda_repository.dart';

typedef _ListaPos = ({List<VendaRow> rows, List<VendaRow> clientes});

class PosVendaScreen extends StatefulWidget {
  const PosVendaScreen({
    super.key,
    required this.controller,
    required this.empresa,
    required this.onBack,
    required this.renegociacoes,
  });
  final SessionController controller;
  final EmpresaAcesso empresa;
  final VoidCallback onBack;
  final bool renegociacoes;
  @override
  State<PosVendaScreen> createState() => _PosVendaScreenState();
}

class _PosVendaScreenState extends State<PosVendaScreen> {
  late final PosVendaRepository _repo;
  late ModuloPosVenda _modulo;
  late Future<_ListaPos> _lista;
  Future<VendaRow>? _detalhe;
  List<VendaRow> _clientes = [];
  final _codigo = TextEditingController();
  int? _cliente, _filtroCodigo, _id;
  int _pagina = 0;
  bool _comCredito = false, _busy = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _repo = PosVendaRepository(
      widget.controller.client,
      widget.empresa,
      widget.controller.session!.user.id,
    );
    _modulo = widget.renegociacoes
        ? ModuloPosVenda.renegociacoes
        : ModuloPosVenda.vendas;
    _lista = _carregar();
  }

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<_ListaPos> _carregar() async {
    final rows = await _repo.listar(
      _modulo,
      _pagina,
      _cliente,
      _filtroCodigo,
      _comCredito,
    );
    final clientes = await _repo.api.clientes();
    return (rows: rows, clientes: clientes);
  }

  Future<VendaRow> _carregarDetalhe(ModuloPosVenda modulo, int id) =>
      switch (modulo) {
        ModuloPosVenda.vendas => _repo.venda(id),
        ModuloPosVenda.devolucoes => _repo.devolucao(id),
        ModuloPosVenda.renegociacoes => _repo.renegociacao(id),
      };

  void _atualizar() {
    setState(() {
      _erro = null;
      if (_id != null) {
        _detalhe = _carregarDetalhe(_modulo, _id!);
      } else {
        _lista = _carregar();
      }
    });
  }

  void _modo(ModuloPosVenda m) {
    setState(() {
      _modulo = m;
      _id = null;
      _detalhe = null;
      _pagina = 0;
      _filtroCodigo = null;
      _codigo.clear();
      _erro = null;
      if (m == ModuloPosVenda.renegociacoes && _cliente == 0) {
        _cliente = null;
      }
      _lista = _carregar();
    });
  }

  void _abrir(ModuloPosVenda m, int id) {
    setState(() {
      _modulo = m;
      _id = id;
      _erro = null;
      _detalhe = _carregarDetalhe(m, id);
    });
  }

  Future<void> _voltar() async {
    if (_busy) {
      return;
    }
    if (_id != null) {
      _modo(_modulo);
      return;
    }
    if (_repo.pendencias.isNotEmpty) {
      final ok = await mostrarModalVenda<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Operações pendentes'),
          content: const Text(
            'Há chaves ainda não confirmadas. Anote as chaves e confira o banco antes de repetir. O bloqueio local não permanece ao sair deste módulo.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Permanecer'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Sair sem repetir'),
            ),
          ],
        ),
      );
      if (!mounted || ok != true) {
        return;
      }
    }
    widget.onBack();
  }

  bool _bloqueado(String campo, int id) =>
      _repo.pendencias.containsKey('$campo:$id');

  Future<void> _form(AcaoPosVenda acao, VendaRow row) async {
    if (_busy || !_repo.admin) {
      return;
    }
    final campo = switch (acao) {
      AcaoPosVenda.devolver => 'cd_venda',
      AcaoPosVenda.renegociar => 'cd_cliente',
      _ => 'cd_devolucao',
    };
    if (_bloqueado(campo, idVenda(row[campo]))) {
      setState(
        () => _erro = 'Consulte a operação pendente antes de registrar outra.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _erro = null;
    });
    try {
      final clientes = await _repo.api.clientes();
      final titulos = <VendaRow>[];
      var formas = <VendaRow>[], contas = <VendaRow>[];
      if (acao == AcaoPosVenda.renegociar || acao == AcaoPosVenda.aplicar) {
        titulos.addAll(await _repo.titulos(idVenda(row['cd_cliente'])));
        if (acao == AcaoPosVenda.aplicar) {
          titulos.retainWhere((t) => tituloCreditoElegivel(t, row));
        }
        if (titulos.isEmpty) {
          throw const FormatException('Não há títulos elegíveis com saldo.');
        }
      }
      if (acao == AcaoPosVenda.reembolsar) {
        formas = (await _repo.receber.formas())
            .where((r) => r['sn_ativo'] == true)
            .toList();
        contas = (await _repo.receber.contas())
            .where((r) => r['sn_ativo'] == true)
            .toList();
        if (formas.isEmpty || contas.isEmpty) {
          throw const FormatException(
            'Cadastre uma forma de pagamento e uma conta financeira ativas.',
          );
        }
      }
      if (!mounted) {
        return;
      }
      final id = await Navigator.of(context).push<int>(
        MaterialPageRoute(
          builder: (_) => PosVendaForm(
            repo: _repo,
            acao: acao,
            row: row,
            clientes: clientes,
            titulos: titulos,
            formas: formas,
            contas: contas,
          ),
        ),
      );
      if (!mounted) {
        return;
      }
      _clientes = clientes;
      if (id != null) {
        if (acao == AcaoPosVenda.renegociar) {
          _abrir(ModuloPosVenda.renegociacoes, id);
        } else if (acao == AcaoPosVenda.devolver) {
          _abrir(ModuloPosVenda.devolucoes, id);
        } else {
          _abrir(ModuloPosVenda.devolucoes, idVenda(row['cd_devolucao']));
        }
      } else {
        _atualizar();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _erro = mensagemPosVenda(e));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _consultar(OperacaoPosVenda op) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _erro = null;
    });
    try {
      final id = await _repo.consultar(op);
      if (!mounted) {
        return;
      }
      if (id == null) {
        setState(
          () => _erro = 'Chave ainda não localizada. Confira o histórico antes de repetir.',
        );
      } else {
        _repo.pendencias.remove(op.escopo);
        if (op.tabela == 'renegociacao_cliente') {
          _abrir(ModuloPosVenda.renegociacoes, id);
        } else if (op.tabela == 'devolucao_venda') {
          _abrir(ModuloPosVenda.devolucoes, id);
        } else {
          _abrir(ModuloPosVenda.devolucoes, op.escopoId);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _erro = 'Não foi possível confirmar a chave. Não repita.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _buscar() {
    try {
      final valor = _codigo.text.trim();
      final id = valor.isEmpty
          ? null
          : inteiroCompra(valor, max: 9007199254740991);
      setState(() {
        _filtroCodigo = id;
        _pagina = 0;
        _erro = null;
        _lista = _carregar();
      });
    } on FormatException catch (e) {
      setState(() => _erro = e.message);
    }
  }

  Widget _listaWidget(_ListaPos data) {
    _clientes = data.clientes;
    final rows = data.rows;
    final opcoes = <(int, String)>[
      (0, 'Sem cliente identificado'),
      for (final c in data.clientes)
        (idVenda(c['cd_cliente']), c['nm_cliente'].toString()),
    ];
    final clientesReneg = data.clientes.where(
      (c) => c['sn_ativo'] == true && idVenda(c['cd_cliente']) == _cliente,
    );
    final campo = switch (_modulo) {
      ModuloPosVenda.vendas => 'cd_venda',
      ModuloPosVenda.devolucoes => 'cd_devolucao',
      ModuloPosVenda.renegociacoes => 'cd_renegociacao',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (m, label) in const [
              (ModuloPosVenda.vendas, 'Vendas entregues'),
              (ModuloPosVenda.devolucoes, 'Devoluções e créditos'),
              (ModuloPosVenda.renegociacoes, 'Renegociações'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _modulo == m,
                onSelected: _busy ? null : (_) => _modo(m),
              ),
          ],
        ),
        const SizedBox(height: 12),
        escolhaPos<int>(
          label: 'Cliente',
          value: _cliente == null || !opcoes.any((i) => i.$1 == _cliente)
              ? -1
              : _cliente,
          itens: [
            (-1, 'Todos os clientes'),
            for (final i in opcoes)
              if (_modulo != ModuloPosVenda.renegociacoes || i.$1 != 0) i,
          ],
          onChanged: _busy
              ? null
              : (v) => setState(() {
                  _cliente = v == -1 ? null : v;
                  _pagina = 0;
                  _lista = _carregar();
                }),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _codigo,
                enabled: !_busy,
                decoration: const InputDecoration(
                  labelText: 'Número do registro',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                onSubmitted: (_) => _buscar(),
              ),
            ),
            IconButton(
              onPressed: _busy ? null : _buscar,
              icon: const Icon(Icons.search),
              tooltip: 'Buscar',
            ),
          ],
        ),
        if (_modulo == ModuloPosVenda.devolucoes)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Somente com crédito disponível'),
            value: _comCredito,
            onChanged: _busy
                ? null
                : (v) => setState(() {
                    _comCredito = v == true;
                    _pagina = 0;
                    _lista = _carregar();
                  }),
          ),
        if (_modulo == ModuloPosVenda.renegociacoes && _repo.admin) ...[
          const SizedBox(height: 8),
          if (clientesReneg.isEmpty)
            const Text('Selecione um cliente ativo para renegociar.'),
          FilledButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Nova renegociação'),
            onPressed:
                _busy ||
                    clientesReneg.isEmpty ||
                    _bloqueado('cd_cliente', _cliente!)
                ? null
                : () => _form(AcaoPosVenda.renegociar, clientesReneg.single),
          ),
        ],
        const SizedBox(height: 12),
        if (rows.isEmpty) const Text('Nenhum registro encontrado.'),
        for (final r in rows.take(25))
          Card(
            child: ListTile(
              onTap: _busy ? null : () => _abrir(_modulo, idVenda(r[campo])),
              title: Text(
                '${switch (_modulo) {
                  ModuloPosVenda.vendas => 'Venda',
                  ModuloPosVenda.devolucoes => 'Devolução',
                  ModuloPosVenda.renegociacoes => 'Renegociação',
                }} #${r[campo]} • ${nomeClientePos(data.clientes, r['cd_cliente'])}',
              ),
              subtitle: Text(switch (_modulo) {
                ModuloPosVenda.vendas =>
                  'Entregues: ${r['qt_entregue']} • Devolvidas: ${r['qt_devolvida']} • Líquidas: ${r['qt_entregue_liquida']}',
                ModuloPosVenda.devolucoes =>
                  'Venda #${r['cd_venda']} • ${exibirDataCompra(r['dt_devolucao'])}\nCrédito disponível: ${brlCompra(r['vl_saldo_credito'])}',
                ModuloPosVenda.renegociacoes =>
                  '${exibirDataCompra(r['dt_renegociacao'])} • Total: ${brlCompra(r['vl_total'])}',
              }),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: _busy || _pagina == 0
                  ? null
                  : () => setState(() {
                      _pagina--;
                      _lista = _carregar();
                    }),
              child: const Text('Anterior'),
            ),
            Text('Página ${_pagina + 1}'),
            TextButton(
              onPressed: _busy || rows.length <= 25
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
  }

  Widget _titulo(String t) =>
      Text(t, style: Theme.of(context).textTheme.titleMedium);
  Widget _detalheVenda(VendaRow r) {
    final itens = r['linhas'] as List<VendaRow>;
    final devolucoes = r['devolucoes'] as List<VendaRow>;
    final titulos = r['titulos'] as List<VendaRow>;
    final renegociada = titulos.any((t) => t['tp_status'] == 'RENEGOCIADA');
    final elegivel =
        r['dt_cancelamento'] == null &&
        !renegociada &&
        itens.any(
          (i) => idVenda(i['qt_entregue']) > idVenda(i['qt_devolvida']),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titulo('Venda #${r['cd_venda']}'),
        Text(
          '${nomeClientePos(_clientes, r['cd_cliente'])} • ${exibirDataCompra(r['dt_venda'])}',
        ),
        avisoPos(context, 'Total original: ${brlCompra(r['vl_total'])}'),
        const SizedBox(height: 12),
        _titulo('Mercadorias entregues'),
        for (final i in itens)
          blocoPos(context, [
            Text(
              i['nm_produto'].toString(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              'Entrega #${i['cd_venda_entrega']} • ${exibirDataCompra(i['dt_entrega'])}',
            ),
            Text(
              'Entregue: ${i['qt_entregue']} • Devolvida: ${i['qt_devolvida']} • Disponível: ${idVenda(i['qt_entregue']) - idVenda(i['qt_devolvida'])}',
            ),
            Text(
              'Receita original da entrega: ${brlCompra(i['vl_receita_liquida'])}',
            ),
          ]),
        if (renegociada)
          avisoPos(
            context,
            'Venda com dívida renegociada: exige conciliação específica antes da devolução.',
            erro: true,
          ),
        if (_repo.admin)
          FilledButton(
            onPressed:
                _busy ||
                    !elegivel ||
                    _bloqueado('cd_venda', idVenda(r['cd_venda']))
                ? null
                : () => _form(AcaoPosVenda.devolver, r),
            child: const Text('Registrar devolução'),
          ),
        const SizedBox(height: 12),
        _titulo('Devoluções registradas'),
        if (devolucoes.isEmpty) const Text('Nenhuma devolução.'),
        for (final d in devolucoes)
          Card(
            child: ListTile(
              title: Text(
                'Devolução #${d['cd_devolucao']} • ${brlCompra(d['vl_total'])}',
              ),
              subtitle: Text(
                '${exibirDataCompra(d['dt_devolucao'])} • ${d['ds_motivo']}',
              ),
              onTap: _busy
                  ? null
                  : () => _abrir(
                      ModuloPosVenda.devolucoes,
                      idVenda(d['cd_devolucao']),
                    ),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
        const SizedBox(height: 12),
        _titulo('Títulos da venda'),
        for (final t in titulos)
          blocoPos(context, [
            Text(
              'Título #${t['cd_conta_receber']} • ${statusReceber(t['tp_status'])}',
            ),
            Text(
              'Saldo: ${brlCompra(t['vl_saldo'])} • Abatido por devolução: ${brlCompra(t['vl_abatido_devolucao'])}',
            ),
          ]),
      ],
    );
  }

  Widget _detalheDevolucao(VendaRow r) {
    final saldo = centavosBancoCompra(r['vl_saldo_credito']);
    final liberar =
        _repo.admin &&
        !_busy &&
        saldo > 0 &&
        !_bloqueado('cd_devolucao', idVenda(r['cd_devolucao']));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titulo('Devolução #${r['cd_devolucao']}'),
        Text(
          '${nomeClientePos(_clientes, r['cd_cliente'])} • ${exibirDataCompra(r['dt_devolucao'])}',
        ),
        Text('Venda #${r['cd_venda']} • Motivo: ${r['ds_motivo']}'),
        if (r['cd_venda_troca'] != null)
          Text('Venda de troca #${r['cd_venda_troca']}'),
        TextButton(
          onPressed: _busy
              ? null
              : () => _abrir(ModuloPosVenda.vendas, idVenda(r['cd_venda'])),
          child: const Text('Consultar venda original'),
        ),
        avisoPos(
          context,
          'Produtos: ${brlCompra(r['vl_produtos'])}\nAcréscimo financeiro revertido: ${brlCompra(r['vl_acrescimo_financeiro'])}\nTotal devolvido: ${brlCompra(r['vl_total'])}\nAbatimento de dívida: ${brlCompra(r['vl_abatimento'])}\nDesconto revertido: ${brlCompra(r['vl_desconto_revertido'])}\nCrédito gerado: ${brlCompra(r['vl_credito_gerado'])}\nCrédito aplicado: ${brlCompra(r['vl_aplicado'])}\nReembolsado: ${brlCompra(r['vl_reembolsado'])}\nCrédito disponível: ${brlCompra(r['vl_saldo_credito'])}',
        ),
        if (_repo.admin && saldo > 0)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (r['cd_cliente'] != null)
                FilledButton(
                  onPressed: liberar
                      ? () => _form(AcaoPosVenda.aplicar, r)
                      : null,
                  child: const Text('Aplicar crédito'),
                ),
              OutlinedButton(
                onPressed: liberar
                    ? () => _form(AcaoPosVenda.reembolsar, r)
                    : null,
                child: const Text('Registrar reembolso'),
              ),
            ],
          ),
        const SizedBox(height: 12),
        _titulo('Mercadorias devolvidas'),
        for (final i in r['itens'] as List<VendaRow>)
          blocoPos(context, [
            Text(
              i['nm_produto']?.toString() ??
                  'Item de entrega #${i['cd_venda_entrega_item']}',
            ),
            Text(
              '${i['qt_devolvida']} un. • ${i['tp_condicao'] == 'REVENDA' ? 'Retorno ao estoque' : 'Avariada, sem retorno'} • ${brlCompra(i['vl_produtos'])}',
            ),
          ]),
        const SizedBox(height: 12),
        _titulo('Abatimentos'),
        if ((r['abatimentos'] as List).isEmpty)
          const Text('Nenhum abatimento.'),
        for (final a in r['abatimentos'] as List<VendaRow>)
          blocoPos(context, [
            Text(
              'Título #${a['cd_conta_receber']} • ${brlCompra(a['vl_abatimento'])}',
            ),
          ]),
        const SizedBox(height: 12),
        _titulo('Movimentos do crédito'),
        if ((r['movimentos'] as List).isEmpty)
          const Text('Nenhum consumo de crédito.'),
        for (final m in r['movimentos'] as List<VendaRow>)
          blocoPos(context, [
            Text(
              '${m['tp_movimento'] == 'APLICACAO' ? 'Aplicação de crédito' : 'Reembolso'} #${m['cd_devolucao_credito_movimento']} • ${exibirDataCompra(m['dt_movimento'])}',
            ),
            Text(
              'Valor: ${brlCompra(m['vl_movimento'])} • Motivo: ${m['ds_motivo']}',
            ),
            if (m['cd_conta_receber'] != null)
              Text('Título de destino: #${m['cd_conta_receber']}'),
            if (m['cd_caixa_movimento'] != null)
              Text('Movimento financeiro: #${m['cd_caixa_movimento']}'),
            SelectableText('Chave: ${m['cd_operacao']}'),
          ]),
        SelectableText('Chave da devolução: ${r['cd_operacao']}'),
      ],
    );
  }

  Widget _detalheReneg(VendaRow r) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _titulo('Renegociação #${r['cd_renegociacao']}'),
      Text(
        '${nomeClientePos(_clientes, r['cd_cliente'])} • ${exibirDataCompra(r['dt_renegociacao'])}',
      ),
      Text('Motivo: ${r['ds_motivo']}'),
      avisoPos(
        context,
        'Dívida original: ${brlCompra(r['vl_divida_original'])}\nDesconto: ${brlCompra(r['vl_desconto'])}\nAcréscimo: ${brlCompra(r['vl_acrescimo'])}\nTotal renegociado: ${brlCompra(r['vl_total'])}',
      ),
      const SizedBox(height: 12),
      _titulo('Títulos originais substituídos'),
      for (final t in r['originais'] as List<VendaRow>)
        blocoPos(context, [
          Text(
            'Título #${t['cd_conta_receber']} • Saldo renegociado: ${brlCompra(t['vl_saldo_original'])}',
          ),
        ]),
      const SizedBox(height: 12),
      _titulo('Novas parcelas'),
      for (final t in r['novos'] as List<VendaRow>)
        blocoPos(context, [
          Text(
            'Título #${t['cd_conta_receber']} • Parcela ${t['nr_parcela']} • ${exibirDataCompra(t['dt_vencimento'])}',
          ),
          Text(
            'Original: ${brlCompra(t['vl_parcela'])} • Saldo: ${brlCompra(t['vl_saldo'])} • ${statusReceber(t['tp_status'])}',
          ),
        ]),
      SelectableText('Chave: ${r['cd_operacao']}'),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final detalhe = _detalhe;
    return Scaffold(
      appBar: AppBar(
        title: Text(_id == null ? 'Pós-venda e renegociações' : 'Detalhe'),
        leading: IconButton(
          onPressed: _busy ? null : _voltar,
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            onPressed: _busy ? null : _atualizar,
            icon: const Icon(Icons.refresh),
            tooltip: 'Atualizar',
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
                  if (_busy) const LinearProgressIndicator(),
                  if (!_repo.admin)
                    const Text(
                      'Consulta: somente administradores podem registrar operações.',
                    ),
                  for (final op in _repo.pendencias.values)
                    blocoPos(context, [
                      avisoPos(
                        context,
                        'Operação incerta — não repita.',
                        erro: true,
                      ),
                      SelectableText('Chave: ${op.chave}'),
                      Text('${op.escopoCampo}: ${op.escopoId}'),
                      OutlinedButton(
                        onPressed: _busy ? null : () => _consultar(op),
                        child: const Text('Consultar mesma chave'),
                      ),
                    ]),
                  if (_erro != null) avisoPos(context, _erro!, erro: true),
                  if (detalhe == null)
                    FutureBuilder<_ListaPos>(
                      future: _lista,
                      builder: (context, s) {
                        if (s.connectionState != ConnectionState.done) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (s.hasError) {
                          return avisoPos(
                            context,
                            mensagemPosVenda(s.error!),
                            erro: true,
                          );
                        }
                        if (!s.hasData) {
                          return const SizedBox.shrink();
                        }
                        return _listaWidget(s.data!);
                      },
                    )
                  else
                    FutureBuilder<VendaRow>(
                      future: detalhe,
                      builder: (context, s) {
                        if (s.connectionState != ConnectionState.done) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (s.hasError) {
                          return avisoPos(
                            context,
                            mensagemPosVenda(s.error!),
                            erro: true,
                          );
                        }
                        if (!s.hasData) {
                          return const SizedBox.shrink();
                        }
                        final r = s.data!;
                        return switch (_modulo) {
                          ModuloPosVenda.vendas => _detalheVenda(r),
                          ModuloPosVenda.devolucoes => _detalheDevolucao(r),
                          ModuloPosVenda.renegociacoes => _detalheReneg(r),
                        };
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

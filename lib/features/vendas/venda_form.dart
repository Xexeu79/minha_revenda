import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_theme.dart';
import '../compras/compra_model.dart';
import 'venda_dialog.dart';
import 'venda_model.dart';
import 'venda_repository.dart';

Widget campoVenda(
  TextEditingController c,
  String label, {
  bool enabled = true,
  VoidCallback? mudou,
  bool numero = false,
  String? dica,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextField(
    controller: c,
    enabled: enabled,
    keyboardType: numero
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    decoration: InputDecoration(labelText: label, helperText: dica),
    onChanged: (_) => mudou?.call(),
  ),
);

Widget listaVenda<T>(
  String label,
  T? valor,
  List<(T, String)> itens,
  ValueChanged<T?>? mudou,
) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: DropdownButtonFormField<T>(
    key: ValueKey((label, valor)),
    initialValue: valor,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final i in itens)
        DropdownMenuItem<T>(
          value: i.$1,
          child: Text(i.$2, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: mudou,
  ),
);

class VendaForm extends StatefulWidget {
  const VendaForm({
    super.key,
    required this.repo,
    required this.clientes,
    required this.produtos,
    required this.formas,
    required this.contas,
    required this.onSalva,
  });
  final VendaRepository repo;
  final List<VendaRow> clientes, produtos, formas, contas;
  final ValueChanged<int> onSalva;
  @override
  State<VendaForm> createState() => _VendaFormState();
}

class _VendaFormState extends State<VendaForm> {
  final _op = operacaoCompra(), _opRecebimento = operacaoCompra();
  final _data = TextEditingController(text: textoDataCompra(hojeCompra()));
  final _qt = TextEditingController(text: '1'),
      _preco = TextEditingController();
  final _di = TextEditingController(text: '0'),
      _dg = TextEditingController(text: '0');
  final _ac = TextEditingController(text: '0'),
      _entrada = TextEditingController(text: '0');
  final _n = TextEditingController(text: '2'),
      _primeiro = TextEditingController(
        text: textoDataCompra(mesCompra(hojeCompra(), 1)),
      );
  final _datas = TextEditingController(),
      _obs = TextEditingController(),
      _auth = TextEditingController();
  final _motivo = TextEditingController();
  final _itens = <ItemVenda>[];
  int? _cliente, _produto, _forma, _conta;
  String _atendimento = 'ESTOQUE', _tipoItem = 'REAIS', _tipoGlobal = 'REAIS';
  String _condicao = 'AVISTA', _periodo = 'MENSAL';
  bool _receber = false, _busy = false, _incerto = false;
  String? _erro;
  bool get _edit => !_busy && !_incerto;
  @override
  void dispose() {
    for (final c in [
      _data,
      _qt,
      _preco,
      _di,
      _dg,
      _ac,
      _entrada,
      _n,
      _primeiro,
      _datas,
      _obs,
      _auth,
      _motivo,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _muda() => setState(() {});
  VendaRow? get _p => _produto == null
      ? null
      : widget.produtos.firstWhere((r) => r['cd_produto'] == _produto);
  int _money(TextEditingController c) => decimalCompra(c.text, vazioZero: true);
  String _nome(int id) => widget.produtos
      .firstWhere((r) => r['cd_produto'] == id)['nm_produto']
      .toString();
  String _brl(int cents) => brlCompra(valorRpcCompra(cents));
  void _add() {
    try {
      final p = _p;
      if (p == null) throw const FormatException('Selecione um produto.');
      final i = ItemVenda(
        produto: _produto!,
        quantidade: inteiroCompra(_qt.text),
        preco: decimalCompra(_preco.text),
        atendimento: _atendimento,
        tipoDesconto: _tipoItem,
        desconto: _money(_di),
      );
      i.descontoCalculado;
      if (i.atendimento == 'ESTOQUE') {
        final outros = _itens
            .where((x) => x.produto == i.produto && x.atendimento == 'ESTOQUE')
            .fold(0, (s, x) => s + x.quantidade);
        if (outros + i.quantidade > idVenda(p['qt_disponivel'] ?? 0)) {
          throw const FormatException(
            'Quantidade superior ao disponível. Use encomenda se permitida.',
          );
        }
      } else if (p['sn_permite_encomenda'] != true || _cliente == null) {
        throw const FormatException(
          'Encomenda exige cliente e produto habilitado.',
        );
      }
      if (_itens.length >= 500) {
        throw const FormatException('Limite de 500 itens.');
      }
      setState(() {
        _itens.add(i);
        _produto = null;
        _preco.clear();
        _qt.text = '1';
        _di.text = '0';
        _atendimento = 'ESTOQUE';
        _erro = null;
      });
    } catch (e) {
      setState(() => _erro = mensagemVenda(e));
    }
  }

  TotaisVenda _totais() =>
      TotaisVenda.calcular(_itens, _tipoGlobal, _money(_dg), _money(_ac));
  ({VendaRow args, List<ParcelaVenda> parcelas, int imediato}) _pedido() {
    widget.repo.sessao(grava: true);
    final data = dataCompra(_data.text);
    validarDataLancamentoCompra(data);
    if ((_condicao != 'AVISTA' ||
            _itens.any((x) => x.atendimento == 'ENCOMENDA')) &&
        _cliente == null) {
      throw const FormatException(
        'Cliente obrigatório para venda a prazo ou encomenda.',
      );
    }
    final t = _totais();
    final entrada = _condicao == 'AVISTA' ? 0 : _money(_entrada);
    final n = _condicao == 'PARCELADO' ? inteiroCompra(_n.text, max: 360) : 1;
    final periodo = _condicao == 'AVISTA'
        ? 'AVISTA'
        : _condicao == 'FIADO'
        ? 'SEM_VENCIMENTO'
        : _periodo;
    final primeiro = _condicao == 'PARCELADO' && periodo != 'PERSONALIZADA'
        ? dataCompra(_primeiro.text)
        : null;
    final datas = _condicao == 'PARCELADO' && periodo == 'PERSONALIZADA'
        ? _datas.text.split(RegExp(r'[;\n]+')).map(dataCompra).toList()
        : null;
    final parcelas = parcelasVenda(
      total: t.total,
      data: data,
      condicao: _condicao,
      entrada: entrada,
      quantidade: n,
      periodicidade: periodo,
      primeiro: primeiro,
      datas: datas,
    );
    final auth = _auth.text.trim().isEmpty || _condicao == 'AVISTA'
        ? null
        : inteiroCompra(_auth.text, max: 9007199254740991);
    return (
      args: {
        'p_cliente': _cliente,
        'p_data': isoCompra(data),
        'p_condicao': _condicao,
        'p_itens': _itens.map((i) => i.toJson()).toList(),
        'p_operacao': _op,
        'p_tp_desconto': _tipoGlobal,
        'p_desconto': valorRpcCompra(_money(_dg)),
        'p_acrescimo': valorRpcCompra(_money(_ac)),
        'p_obs': opcionalCompra(_obs.text),
        'p_entrada': valorRpcCompra(entrada),
        'p_qt_parcelas': n,
        'p_periodicidade': periodo,
        'p_primeiro_vencimento': primeiro == null ? null : isoCompra(primeiro),
        'p_datas': datas?.map(isoCompra).toList(),
        'p_autorizacao': auth,
      },
      parcelas: parcelas,
      imediato: _condicao == 'AVISTA' ? t.total : entrada,
    );
  }

  Future<void> _autorizar() async {
    if (!_edit) return;
    setState(() {
      _busy = true;
      _erro = null;
    });
    try {
      final pedido = _pedido();
      if (_cliente == null ||
          _condicao == 'AVISTA' ||
          _motivo.text.trim().isEmpty) {
        throw const FormatException(
          'Informe cliente, condição a prazo e motivo.',
        );
      }
      final id = await widget.repo.rpc('fn_autorizar_credito_venda', {
        'p_cliente': _cliente,
        'p_operacao_venda': _op,
        'p_valor_maximo': valorRpcCompra(_totais().total),
        'p_motivo': _motivo.text.trim(),
      }, admin: true);
      if (mounted) {
        _auth.text = id.toString();
      }
      // A chamada não registra a venda.
      if (mounted) {
        setState(() => _erro = 'Autorização #$id registrada para esta chave.');
      }
      // Validação prévia também garante cronograma válido.
      assert(pedido.parcelas.isNotEmpty);
    } catch (e) {
      if (mounted) setState(() => _erro = mensagemVenda(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _consultar() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final id = await widget.repo.localizarOperacao('venda', 'cd_venda', _op);
      if (!mounted) return;
      if (id != null) {
        widget.onSalva(id);
        return;
      }
      setState(
        () => _erro = 'Venda ainda não localizada. Aguarde e consulte novamente; não crie outra venda sem verificar o histórico.',
      );
    } catch (e) {
      if (mounted) setState(() => _erro = mensagemVenda(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _salvar() async {
    if (!_edit) return;
    setState(() {
      _busy = true;
      _erro = null;
    });
    var enviada = false;
    try {
      if (_produto != null) {
        throw const FormatException(
          'Adicione ou desmarque o produto selecionado antes de registrar.',
        );
      }
      final p = _pedido();
      List<VendaRow>? formas;
      if (_receber) {
        if (p.imediato <= 0 || _forma == null || _conta == null) {
          throw const FormatException(
            'Informe valor imediato positivo, forma e conta de destino.',
          );
        }
        formas = [
          {
            'cd_forma_pagamento': _forma,
            'cd_conta_financeira': _conta,
            'vl_recebido': valorRpcCompra(p.imediato),
          },
        ];
      }
      final ok = await mostrarModalVenda<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Confirmar registro da venda'),
          content: Text(
            'Total: ${_brl(_totais().total)}.\n${_receber ? 'Confirme que recebeu o pagamento de ${_brl(p.imediato)}.' : 'Nenhum recebimento será lançado agora.'}\nItens de estoque serão reservados; a entrega será registrada separadamente.',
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
      );
      if (ok != true || !mounted) return;
      enviada = true;
      final id = await widget.repo.registrar(
        p.args,
        formas: formas,
        opRecebimento: _opRecebimento,
      );
      if (mounted) widget.onSalva(id);
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = mensagemVenda(e);
          // Falha de transporte ou chave duplicada: resultado não confirmado.
          if (enviada &&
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
            _incerto = true;
          }
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    TotaisVenda? t;
    List<ParcelaVenda>? parcelas;
    try {
      t = _totais();
      parcelas = _pedido().parcelas;
    } catch (_) {}
    final edit = _edit;
    final clientes = [
      (0, 'Sem cliente identificado'),
      for (final r in widget.clientes.where((r) => r['sn_ativo'] == true))
        (idVenda(r['cd_cliente']), r['nm_cliente'].toString()),
    ];
    final produtos = [
      (0, 'Selecione um produto'),
      for (final r in widget.produtos.where((r) => r['sn_ativo'] == true))
        (
          idVenda(r['cd_produto']),
          '${r['nm_produto']} • Disp. ${r['qt_disponivel'] ?? 0}',
        ),
    ];
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text("Nova venda")),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    campoVenda(
                      _data,
                      'Data da venda (DD/MM/AAAA)',
                      enabled: edit,
                      mudou: _muda,
                    ),
                    listaVenda<int>(
                      'Cliente',
                      _cliente ?? 0,
                      clientes,
                      edit
                          ? (v) => setState(() => _cliente = v == 0 ? null : v)
                          : null,
                    ),
                    const Text(
                      'Produtos',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < _itens.length; i++)
                      Card(
                        child: ListTile(
                          title: Text(_nome(_itens[i].produto)),
                          subtitle: Text(
                            '${_itens[i].quantidade} × ${_brl(_itens[i].preco)} • ${_itens[i].atendimento}\nDesconto: ${_brl(_itens[i].descontoCalculado)}',
                          ),
                          trailing: IconButton(
                            tooltip: 'Remover item',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: edit
                                ? () => setState(() => _itens.removeAt(i))
                                : null,
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    listaVenda<int>(
                      'Produto',
                      _produto ?? 0,
                      produtos,
                      edit
                          ? (v) => setState(() {
                              _produto = v == 0 ? null : v;
                              final preco = _p?['vl_preco_vigente'];
                              _preco.text = preco == null
                                  ? ''
                                  : decimalTextoCompra(
                                      centavosBancoCompra(preco),
                                    );
                            })
                          : null,
                    ),
                    if (_p != null)
                      Text(
                        'Preço vigente: ${brlCompra(_p!['vl_preco_vigente'])} • ${_p!['tp_preco'] ?? 'Sem preço'}',
                      ),
                    campoVenda(_qt, 'Quantidade', enabled: edit, numero: true),
                    campoVenda(
                      _preco,
                      'Preço unitário confirmado',
                      enabled: edit,
                      numero: true,
                      dica: 'Confirmado como preço manual no histórico; confira promoções.',
                    ),
                    listaVenda<String>('Atendimento', _atendimento, const [
                      ('ESTOQUE', 'Estoque'),
                      ('ENCOMENDA', 'Encomenda'),
                    ], edit ? (v) => setState(() => _atendimento = v!) : null),
                    listaVenda<String>('Desconto do item', _tipoItem, const [
                      ('REAIS', r'R$'),
                      ('PERCENTUAL', '%'),
                    ], edit ? (v) => setState(() => _tipoItem = v!) : null),
                    campoVenda(
                      _di,
                      'Valor do desconto do item',
                      enabled: edit,
                      numero: true,
                    ),
                    OutlinedButton.icon(
                      onPressed: edit ? _add : null,
                      icon: const Icon(Icons.add),
                      label: const Text('Adicionar item'),
                    ),
                    const SizedBox(height: 18),
                    listaVenda<String>('Desconto da venda', _tipoGlobal, const [
                      ('REAIS', r'R$'),
                      ('PERCENTUAL', '%'),
                    ], edit ? (v) => setState(() => _tipoGlobal = v!) : null),
                    campoVenda(
                      _dg,
                      'Desconto global',
                      enabled: edit,
                      numero: true,
                      mudou: _muda,
                    ),
                    campoVenda(
                      _ac,
                      'Acréscimo financeiro',
                      enabled: edit,
                      numero: true,
                      mudou: _muda,
                    ),
                    if (t != null)
                      MessageBox(
                        'Bruto: ${_brl(t.bruto)}\nDescontos: ${_brl(t.descontoItens + t.desconto)}\nTotal: ${_brl(t.total)}',
                      ),
                    const SizedBox(height: 16),
                    listaVenda<String>(
                      'Condição de pagamento',
                      _condicao,
                      const [
                        ('AVISTA', 'À vista'),
                        ('PARCELADO', 'Parcelado'),
                        ('FIADO', 'Fiado'),
                      ],
                      edit
                          ? (v) => setState(() {
                              _condicao = v!;
                              _receber = false;
                              _auth.clear();
                            })
                          : null,
                    ),
                    if (_condicao != 'AVISTA')
                      campoVenda(
                        _entrada,
                        'Entrada prevista',
                        enabled: edit,
                        numero: true,
                        mudou: _muda,
                      ),
                    if (_condicao == 'PARCELADO') ...[
                      campoVenda(
                        _n,
                        'Número de parcelas (saldo)',
                        enabled: edit,
                        numero: true,
                        mudou: _muda,
                      ),
                      listaVenda<String>('Periodicidade', _periodo, const [
                        ('MENSAL', 'Mensal'),
                        ('SEMANAL', 'Semanal'),
                        ('QUINZENAL', 'Quinzenal'),
                        ('PERSONALIZADA', 'Personalizada'),
                      ], edit ? (v) => setState(() => _periodo = v!) : null),
                      if (_periodo == 'PERSONALIZADA')
                        campoVenda(
                          _datas,
                          'Datas DD/MM/AAAA separadas por ;',
                          enabled: edit,
                          mudou: _muda,
                        )
                      else
                        campoVenda(
                          _primeiro,
                          'Primeiro vencimento (DD/MM/AAAA)',
                          enabled: edit,
                          mudou: _muda,
                        ),
                    ],
                    if (parcelas != null) ...[
                      const Text('Prévia das parcelas'),
                      for (final p in parcelas)
                        ListTile(
                          dense: true,
                          title: Text(
                            p.numero == 0 ? 'Entrada' : 'Parcela ${p.numero}',
                          ),
                          subtitle: Text(
                            p.data == null
                                ? 'Sem vencimento'
                                : textoDataCompra(p.data!),
                          ),
                          trailing: Text(_brl(p.centavos)),
                        ),
                    ],
                    SwitchListTile(
                      title: const Text('Registrar pagamento já recebido'),
                      subtitle: const Text(
                        'Somente se o valor realmente foi recebido. Sem isso, ficará em aberto.',
                      ),
                      value: _receber,
                      onChanged: edit
                          ? (v) => setState(() => _receber = v)
                          : null,
                    ),
                    if (_receber) ...[
                      listaVenda<int>('Forma de pagamento', _forma, [
                        for (final r in widget.formas)
                          (
                            idVenda(r['cd_forma_pagamento']),
                            r['nm_forma_pagamento'].toString(),
                          ),
                      ], edit ? (v) => setState(() => _forma = v) : null),
                      listaVenda<int>('Conta financeira', _conta, [
                        for (final r in widget.contas)
                          (
                            idVenda(r['cd_conta_financeira']),
                            r['nm_conta_financeira'].toString(),
                          ),
                      ], edit ? (v) => setState(() => _conta = v) : null),
                      const Text(
                        'Taxa e liquidação seguem a configuração da forma; cartão fica pendente de liquidação por padrão.',
                      ),
                    ],
                    if (_condicao != 'AVISTA') ...[
                      const SizedBox(height: 12),
                      campoVenda(
                        _auth,
                        'Código de autorização de crédito (se exigido)',
                        enabled: edit,
                        numero: true,
                      ),
                      if (vendaAdmin(widget.repo.empresa.perfil)) ...[
                        campoVenda(
                          _motivo,
                          'Motivo da autorização de crédito',
                          enabled: edit,
                        ),
                        OutlinedButton(
                          onPressed: edit ? _autorizar : null,
                          child: const Text(
                            'Autorizar crédito para esta venda',
                          ),
                        ),
                      ],
                    ],
                    campoVenda(_obs, 'Observação', enabled: edit),
                    SelectableText(
                      'Chave da operação: $_op',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (_erro != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: MessageBox(_erro!, error: true),
                      ),
                    if (_busy) const LinearProgressIndicator(),
                    if (_incerto)
                      OutlinedButton(
                        onPressed: _busy ? null : _consultar,
                        child: const Text('Consultar registro pela chave'),
                      )
                    else
                      FilledButton.icon(
                        onPressed: edit ? _salvar : null,
                        icon: const Icon(Icons.check),
                        label: const Text('Registrar venda'),
                      ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

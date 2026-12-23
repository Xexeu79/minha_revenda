import 'package:material_ui/material_ui.dart';

import '../compras/compra_model.dart';
import '../receber/receber_model.dart';
import '../vendas/venda_dialog.dart';
import '../vendas/venda_model.dart';
import 'pos_venda_model.dart';
import 'pos_venda_repository.dart';

enum AcaoPosVenda { devolver, aplicar, reembolsar, renegociar }

String dinheiroPos(int cents) => brlCompra(valorRpcCompra(cents));
String nomeClientePos(List<VendaRow> clientes, Object? id) {
  if (id == null) {
    return 'Sem cliente identificado';
  }
  for (final c in clientes) {
    if (idVenda(c['cd_cliente']) == idVenda(id)) {
      return c['nm_cliente'].toString();
    }
  }
  return 'Cliente #$id';
}

Widget blocoPos(BuildContext context, List<Widget> children) => Card(
  child: Padding(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  ),
);

Widget avisoPos(BuildContext context, String texto, {bool erro = false}) =>
    Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: erro
            ? Theme.of(context).colorScheme.errorContainer
            : Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(texto),
    );

Widget escolhaPos<T>({
  required String label,
  required T? value,
  required List<(T, String)> itens,
  required ValueChanged<T?>? onChanged,
}) => InputDecorator(
  decoration: InputDecoration(
    labelText: label,
    border: const OutlineInputBorder(),
  ),
  child: DropdownButtonHideUnderline(
    child: DropdownButton<T>(
      value: value,
      isExpanded: true,
      isDense: true,
      onChanged: onChanged,
      items: [
        for (final i in itens)
          DropdownMenuItem<T>(
            value: i.$1,
            child: Text(i.$2, overflow: TextOverflow.ellipsis),
          ),
      ],
    ),
  ),
);

class PosVendaForm extends StatefulWidget {
  const PosVendaForm({
    super.key,
    required this.repo,
    required this.acao,
    required this.row,
    required this.clientes,
    this.titulos = const [],
    this.formas = const [],
    this.contas = const [],
  });
  final PosVendaRepository repo;
  final AcaoPosVenda acao;
  final VendaRow row;
  final List<VendaRow> clientes, titulos, formas, contas;
  @override
  State<PosVendaForm> createState() => _PosVendaFormState();
}

class _LinhaDevolucao {
  _LinhaDevolucao(this.row);
  final VendaRow row;
  final quantidade = TextEditingController(text: '0');
  String condicao = 'REVENDA';
  int get restante =>
      idVenda(row['qt_entregue']) - idVenda(row['qt_devolvida']);
}

class _PosVendaFormState extends State<PosVendaForm> {
  final _op = operacaoCompra();
  final _data = TextEditingController(text: textoDataCompra(hojeCompra()));
  final _motivo = TextEditingController();
  final _valor = TextEditingController();
  final _desconto = TextEditingController(text: '0');
  final _acrescimo = TextEditingController(text: '0');
  final _parcelas = TextEditingController(text: '3');
  final _primeiro = TextEditingController(
    text: textoDataCompra(mesCompra(hojeCompra(), 1)),
  );
  final _juros = TextEditingController(text: '0');
  final _multa = TextEditingController(text: '0');
  final _troca = TextEditingController();
  late final List<_LinhaDevolucao> _linhas;
  final _marcados = <int>{};
  int? _titulo, _forma, _conta;
  String _periodicidade = 'MENSAL';
  bool _busy = false;
  String? _erro;
  OperacaoPosVenda? _incerto;

  bool get _edit => !_busy && _incerto == null;
  bool get _devolver => widget.acao == AcaoPosVenda.devolver;
  bool get _renegociar => widget.acao == AcaoPosVenda.renegociar;
  bool get _aplicar => widget.acao == AcaoPosVenda.aplicar;
  String get _tituloTela => switch (widget.acao) {
    AcaoPosVenda.devolver => 'Registrar devolução',
    AcaoPosVenda.aplicar => 'Aplicar crédito',
    AcaoPosVenda.reembolsar => 'Registrar reembolso',
    AcaoPosVenda.renegociar => 'Nova renegociação',
  };

  @override
  void initState() {
    super.initState();
    _linhas = _devolver
        ? [
            for (final r in widget.row['linhas'] as List<VendaRow>)
              if (idVenda(r['qt_entregue']) > idVenda(r['qt_devolvida']))
                _LinhaDevolucao(r),
          ]
        : [];
    if (!_devolver && !_renegociar) {
      _valor.text = decimalTextoCompra(
        centavosBancoCompra(widget.row['vl_saldo_credito']),
      );
    }
  }

  @override
  void dispose() {
    for (final c in [
      _data,
      _motivo,
      _valor,
      _desconto,
      _acrescimo,
      _parcelas,
      _primeiro,
      _juros,
      _multa,
      _troca,
    ]) {
      c.dispose();
    }
    for (final l in _linhas) {
      l.quantidade.dispose();
    }
    super.dispose();
  }

  Widget _campo(String label, TextEditingController c, {bool numero = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          enabled: _edit,
          keyboardType: numero
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() => _erro = null),
        ),
      );

  List<ItemDevolucao> _itens() {
    final itens = <ItemDevolucao>[];
    for (final l in _linhas) {
      final q = inteiroCompra(l.quantidade.text, zero: true, max: l.restante);
      if (q > 0) {
        itens.add(ItemDevolucao(l.row, q, l.condicao));
      }
    }
    if (itens.isEmpty) {
      throw const FormatException('Informe ao menos uma unidade devolvida.');
    }
    return itens;
  }

  PlanoRenegociacao _plano(DateTime data) => PlanoRenegociacao(
    cliente: idVenda(widget.row['cd_cliente']),
    titulos: widget.titulos
        .where((t) => _marcados.contains(idVenda(t['cd_conta_receber'])))
        .toList(),
    data: data,
    desconto: decimalCompra(_desconto.text, vazioZero: true),
    acrescimo: decimalCompra(_acrescimo.text, vazioZero: true),
    quantidade: inteiroCompra(_parcelas.text, max: 360),
    periodicidade: _periodicidade,
    primeiro: dataCompra(_primeiro.text),
    juros: decimalCompra(_juros.text, casas: 4, inteiros: 3, vazioZero: true),
    multa: decimalCompra(_multa.text, casas: 4, inteiros: 3, vazioZero: true),
  );

  Future<void> _enviar() async {
    if (!_edit) {
      return;
    }
    late final OperacaoPosVenda operacao;
    var iniciou = false;
    try {
      final r = widget.row;
      final motivo = motivoPosVenda(_motivo.text);
      final d = dataPosVenda(_data.text);
      final args = <String, dynamic>{
        'p_data': isoCompra(d),
        'p_operacao': _op,
        'p_motivo': motivo,
      };
      final linhas = <String>[];
      if (_devolver) {
        final itens = _itens();
        for (final item in itens) {
          final entrega = DateTime.tryParse(
            item.entrega['dt_entrega'].toString(),
          );
          if (entrega == null ||
              isoCompra(d).compareTo(isoCompra(entrega)) < 0) {
            throw const FormatException('Devolução anterior à entrega.');
          }
          linhas.add(
            '${item.entrega['nm_produto']} • ${item.quantidade} un. • ${item.condicao} • ${dinheiroPos(item.produtos)}',
          );
        }
        final soma = itens.fold(0, (s, i) => s + i.produtos);
        linhas.addAll([
          'Produtos (estimativa): ${dinheiroPos(soma)}',
          'O banco calcula o rateio financeiro, abatimentos e crédito. REVENDA retorna ao estoque; AVARIA não retorna.',
        ]);
        final troca = opcionalCompra(_troca.text);
        if (troca != null) {
          if (r['cd_cliente'] == null ||
              inteiroCompra(troca, max: 9007199254740991) ==
                  idVenda(r['cd_venda'])) {
            throw const FormatException(
              'Troca exige outra venda do mesmo cliente.',
            );
          }
          args['p_venda_troca'] = inteiroCompra(troca, max: 9007199254740991);
          linhas.add('Venda de troca #$troca (o banco valida o vínculo)');
        }
        args.addAll({
          'p_venda': idVenda(r['cd_venda']),
          'p_itens': itens.map((i) => i.toJson()).toList(),
        });
        operacao = OperacaoPosVenda(
          funcao: 'fn_registrar_devolucao_venda',
          tabela: 'devolucao_venda',
          campo: 'cd_devolucao',
          escopoCampo: 'cd_venda',
          escopoId: idVenda(r['cd_venda']),
          args: args,
        );
      } else if (_renegociar) {
        final p = _plano(d);
        linhas.addAll([
          'Dívida original: ${dinheiroPos(p.original)}',
          'Desconto: ${dinheiroPos(p.desconto)} • Acréscimo: ${dinheiroPos(p.acrescimo)}',
          'Novo total: ${dinheiroPos(p.total)}',
          'Juros mensais: ${decimalTextoCompra(p.juros, casas: 4)}% • Multa: ${decimalTextoCompra(p.multa, casas: 4)}%',
          '${p.titulos.length} título(s) original(is) serão substituídos; nenhum dinheiro será recebido nesta operação.',
          for (final parcela in p.parcelas)
            'Parcela ${parcela.numero} • ${textoDataCompra(parcela.data!)} • ${dinheiroPos(parcela.centavos)}',
        ]);
        operacao = OperacaoPosVenda(
          funcao: 'fn_renegociar_cliente_conferido',
          tabela: 'renegociacao_cliente',
          campo: 'cd_renegociacao',
          escopoCampo: 'cd_cliente',
          escopoId: p.cliente,
          args: p.parametros(_op, motivo),
        );
      } else {
        final valor = decimalCompra(_valor.text);
        final saldo = centavosBancoCompra(r['vl_saldo_credito']);
        dataPosVenda(
          _data.text,
          minima: DateTime.parse('${r['dt_devolucao']}T00:00:00Z'),
        );
        args.addAll({
          'p_devolucao': idVenda(r['cd_devolucao']),
          'p_valor': valorRpcCompra(valor),
        });
        linhas.add('Valor: ${dinheiroPos(valor)}');
        if (_aplicar) {
          if (_titulo == null) {
            throw const FormatException('Selecione o título de destino.');
          }
          final t = widget.titulos.singleWhere(
            (t) => idVenda(t['cd_conta_receber']) == _titulo,
          );
          if (!tituloCreditoElegivel(t, r)) {
            throw const FormatException('Título de destino inválido.');
          }
          validarCredito(
            valor,
            saldo,
            saldoTitulo: centavosBancoCompra(t['vl_saldo']),
          );
          args['p_titulo'] = _titulo;
          linhas.addAll([
            'Título #$_titulo • ${origemReceber(t)}',
            'A aplicação reduz o saldo do título e não movimenta caixa.',
          ]);
        } else {
          validarCredito(valor, saldo);
          if (_conta == null || _forma == null) {
            throw const FormatException(
              'Selecione a conta de origem e a forma.',
            );
          }
          args.addAll({'p_conta': _conta, 'p_forma': _forma});
          linhas.addAll([
            'Conta: ${widget.contas.singleWhere((c) => idVenda(c['cd_conta_financeira']) == _conta)['nm_conta_financeira']}',
            'Forma: ${widget.formas.singleWhere((f) => idVenda(f['cd_forma_pagamento']) == _forma)['nm_forma_pagamento']}',
            'Confirme somente se o reembolso já foi efetivamente pago. O sistema apenas registra a saída financeira; não realiza PIX ou transferência.',
          ]);
        }
        operacao = OperacaoPosVenda(
          funcao: _aplicar
              ? 'fn_aplicar_credito_devolucao'
              : 'fn_registrar_reembolso_cliente',
          tabela: 'devolucao_credito_movimento',
          campo: 'cd_devolucao_credito_movimento',
          escopoCampo: 'cd_devolucao',
          escopoId: idVenda(r['cd_devolucao']),
          args: args,
        );
      }
      setState(() {
        _busy = true;
        _erro = null;
      });
      final confirmou = await mostrarModalVenda<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(switch (widget.acao) {
            AcaoPosVenda.devolver => 'Confirmar devolução',
            AcaoPosVenda.aplicar => 'Confirmar aplicação do crédito',
            AcaoPosVenda.reembolsar => 'Confirmar reembolso',
            AcaoPosVenda.renegociar => 'Confirmar renegociação',
          }),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nomeClientePos(widget.clientes, r['cd_cliente'])),
                Text('Data: ${textoDataCompra(d)} • Motivo: $motivo'),
                const SizedBox(height: 12),
                for (final l in linhas)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(l),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Voltar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      );
      if (!mounted || confirmou != true) {
        return;
      }
      iniciou = true;
      final id = await widget.repo.registrar(operacao);
      if (!mounted) {
        return;
      }
      // PopScope volta a permitir a saída antes da navegação.
      setState(() => _busy = false);
      Navigator.of(context).pop(id);
    } catch (e) {
      if (!mounted) {
        return;
      }
      final tentativa = iniciou ? operacao : null;
      setState(() {
        _erro = mensagemPosVenda(e);
        if (iniciou && tentativa != null && !rejeicaoPosVenda(e)) {
          _incerto = tentativa;
          widget.repo.pendencias[tentativa.escopo] = tentativa;
          _erro = 'Resultado incerto. Consulte a mesma chave antes de repetir qualquer operação.';
        }
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _consultar() async {
    final op = _incerto;
    if (op == null || _busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final id = await widget.repo.consultar(op);
      if (!mounted) {
        return;
      }
      if (id == null) {
        setState(
          () => _erro = 'Registro ainda não localizado. Não repita sem conferir os dados no banco.',
        );
      } else {
        widget.repo.pendencias.remove(op.escopo);
        setState(() {
          _incerto = null;
          _busy = false;
        });
        Navigator.of(context).pop(id);
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _erro = 'Não foi possível consultar a chave. Mantenha a operação bloqueada.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.row;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(_tituloTela)),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      nomeClientePos(widget.clientes, r['cd_cliente']),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    if (_busy) const LinearProgressIndicator(),
                    _campo('Data (DD/MM/AAAA)', _data),
                    if (_devolver) ...[
                      Text(
                        'Venda #${r['cd_venda']} • ${exibirDataCompra(r['dt_venda'])}',
                      ),
                      const Text(
                        'Selecione somente mercadorias efetivamente devolvidas.',
                      ),
                      for (final l in _linhas)
                        blocoPos(context, [
                          Text(
                            l.row['nm_produto'].toString(),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Entrega #${l.row['cd_venda_entrega']} • ${exibirDataCompra(l.row['dt_entrega'])}',
                          ),
                          Text(
                            'Entregue: ${l.row['qt_entregue']} • Já devolvida: ${l.row['qt_devolvida']} • Disponível: ${l.restante}',
                          ),
                          const SizedBox(height: 8),
                          _campo(
                            'Quantidade a devolver',
                            l.quantidade,
                            numero: true,
                          ),
                          escolhaPos<String>(
                            label: 'Condição da mercadoria',
                            value: l.condicao,
                            itens: const [
                              ('REVENDA', 'Apta para revenda'),
                              ('AVARIA', 'Avariada / sem retorno ao estoque'),
                            ],
                            onChanged: _edit
                                ? (v) => setState(() => l.condicao = v!)
                                : null,
                          ),
                        ]),
                      if (r['cd_cliente'] != null)
                        _campo(
                          'Nº da venda de troca (opcional)',
                          _troca,
                          numero: true,
                        ),
                    ] else if (_renegociar) ...[
                      const Text('Selecione os títulos da renegociação'),
                      for (final t in widget.titulos)
                        Card(
                          child: CheckboxListTile(
                            title: Text(
                              'Título #${t['cd_conta_receber']} • ${origemReceber(t)}',
                            ),
                            subtitle: Text(
                              '${exibirDataCompra(t['dt_vencimento'])} • Saldo: ${brlCompra(t['vl_saldo'])}',
                            ),
                            value: _marcados.contains(
                              idVenda(t['cd_conta_receber']),
                            ),
                            onChanged: _edit
                                ? (v) => setState(() {
                                    final id = idVenda(t['cd_conta_receber']);
                                    if (v == true) {
                                      _marcados.add(id);
                                    } else {
                                      _marcados.remove(id);
                                    }
                                  })
                                : null,
                          ),
                        ),
                      Text('${_marcados.length} título(s) selecionado(s)'),
                      _campo('Desconto (R\$)', _desconto, numero: true),
                      _campo('Acréscimo (R\$)', _acrescimo, numero: true),
                      _campo('Quantidade de parcelas', _parcelas, numero: true),
                      escolhaPos<String>(
                        label: 'Periodicidade',
                        value: _periodicidade,
                        itens: const [
                          ('MENSAL', 'Mensal'),
                          ('SEMANAL', 'Semanal'),
                          ('QUINZENAL', 'Quinzenal'),
                        ],
                        onChanged: _edit
                            ? (v) => setState(() => _periodicidade = v!)
                            : null,
                      ),
                      const SizedBox(height: 10),
                      _campo('Primeiro vencimento (DD/MM/AAAA)', _primeiro),
                      _campo('Juros mensais (%)', _juros, numero: true),
                      _campo('Multa (%)', _multa, numero: true),
                    ] else ...[
                      avisoPos(
                        context,
                        'Crédito disponível: ${brlCompra(r['vl_saldo_credito'])}',
                      ),
                      const SizedBox(height: 10),
                      if (_aplicar)
                        escolhaPos<int>(
                          label: 'Título de destino',
                          value: _titulo,
                          itens: [
                            for (final t in widget.titulos)
                              (
                                idVenda(t['cd_conta_receber']),
                                '#${t['cd_conta_receber']} • ${origemReceber(t)} • ${brlCompra(t['vl_saldo'])}',
                              ),
                          ],
                          onChanged: _edit
                              ? (v) => setState(() => _titulo = v)
                              : null,
                        )
                      else ...[
                        escolhaPos<int>(
                          label: 'Conta de origem',
                          value: _conta,
                          itens: [
                            for (final c in widget.contas)
                              (
                                idVenda(c['cd_conta_financeira']),
                                c['nm_conta_financeira'].toString(),
                              ),
                          ],
                          onChanged: _edit
                              ? (v) => setState(() => _conta = v)
                              : null,
                        ),
                        const SizedBox(height: 10),
                        escolhaPos<int>(
                          label: 'Forma de reembolso',
                          value: _forma,
                          itens: [
                            for (final f in widget.formas)
                              (
                                idVenda(f['cd_forma_pagamento']),
                                f['nm_forma_pagamento'].toString(),
                              ),
                          ],
                          onChanged: _edit
                              ? (v) => setState(() => _forma = v)
                              : null,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Registre apenas dinheiro já devolvido ao cliente.',
                        ),
                      ],
                      const SizedBox(height: 10),
                      _campo('Valor (R\$)', _valor, numero: true),
                    ],
                    _campo('Motivo obrigatório', _motivo),
                    SelectableText(
                      'Chave: $_op',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (_erro != null) avisoPos(context, _erro!, erro: true),
                    const SizedBox(height: 8),
                    if (_incerto != null) ...[
                      FilledButton(
                        onPressed: _busy ? null : _consultar,
                        child: const Text('Consultar mesma chave'),
                      ),
                      OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: const Text('Voltar sem repetir'),
                      ),
                    ] else
                      FilledButton(
                        onPressed: _edit ? _enviar : null,
                        child: const Text('Revisar e confirmar'),
                      ),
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

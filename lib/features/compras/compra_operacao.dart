import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'compra_form.dart';
import 'compra_model.dart';
import 'compra_repository.dart';

enum AcaoCompra { receber, pagar, cancelar, estornar, conta }

class CompraOperacao extends StatefulWidget {
  const CompraOperacao({
    super.key,
    required this.repo,
    required this.acao,
    required this.onVoltar,
    required this.onSalvo,
    required this.nomeProduto,
    required this.contas,
    required this.formas,
    this.detalhe,
    this.pagamento,
  });
  final CompraRepository repo;
  final AcaoCompra acao;
  final CompraDetalhe? detalhe;
  final CompraRow? pagamento;
  final List<CompraRow> contas, formas;
  final String Function(Object?) nomeProduto;
  final VoidCallback onVoltar, onSalvo;
  @override
  State<CompraOperacao> createState() => _CompraOperacaoState();
}

class _ValoresBaixa {
  final principal = TextEditingController();
  final acrescimo = TextEditingController(text: '0');
  final desconto = TextEditingController(text: '0');
  void dispose() {
    principal.dispose();
    acrescimo.dispose();
    desconto.dispose();
  }
}

class _CompraOperacaoState extends State<CompraOperacao> {
  final _data = TextEditingController(text: textoDataCompra(hojeCompra()));
  final _obs = TextEditingController();
  final _nome = TextEditingController();
  final _quantidades = <int, TextEditingController>{};
  final _baixas = <int, _ValoresBaixa>{};
  final _selecionadas = <int>{};
  final _op = operacaoCompra();
  String _tipoConta = 'DINHEIRO';
  int? _conta, _forma;
  bool _busy = false, _bloqueado = false, _confirmado = false;
  String? _erro;
  bool get _habilitado => !_busy && !_bloqueado;

  @override
  void initState() {
    super.initState();
    final d = widget.detalhe;
    if (d != null && widget.acao == AcaoCompra.receber) {
      for (final i in d.itens.where((r) => (r['qt_pendente'] as num) > 0)) {
        _quantidades[i['cd_compra_item'] as int] = TextEditingController(
          text: '0',
        );
      }
    }
    if (d != null && widget.acao == AcaoCompra.pagar) {
      for (final p in d.parcelas.where(
        (r) => centavosBancoCompra(r['vl_saldo']) > 0,
      )) {
        _baixas[p['cd_compra_parcela'] as int] = _ValoresBaixa()
          ..principal.text = decimalTextoCompra(
            centavosBancoCompra(p['vl_saldo']),
          );
      }
    }
  }

  @override
  void dispose() {
    for (final c in [_data, _obs, _nome, ..._quantidades.values]) {
      c.dispose();
    }
    for (final b in _baixas.values) {
      b.dispose();
    }
    super.dispose();
  }

  void _mudou() => setState(() {
    _confirmado = false;
    _erro = null;
  });

  List<CompraRow> _recebimentos() {
    final itens = <CompraRow>[];
    for (final i in widget.detalhe!.itens) {
      final id = i['cd_compra_item'] as int;
      final c = _quantidades[id];
      if (c == null) continue;
      final qt = inteiroCompra(
        c.text.trim().isEmpty ? '0' : c.text,
        zero: true,
      );
      if (qt > (i['qt_pendente'] as num)) {
        throw const FormatException('Quantidade informada acima da pendente.');
      }
      if (qt > 0) itens.add({'cd_compra_item': id, 'qt_recebida': qt});
    }
    if (itens.isEmpty) {
      throw const FormatException('Informe pelo menos um item recebido.');
    }
    return itens;
  }

  (List<CompraRow>, int) _pagamentos() {
    final itens = <CompraRow>[];
    var soma = BigInt.zero;
    for (final p in widget.detalhe!.parcelas) {
      final id = p['cd_compra_parcela'] as int;
      if (!_selecionadas.contains(id)) continue;
      final b = _baixas[id]!;
      final principal = decimalCompra(b.principal.text);
      final ac = decimalCompra(b.acrescimo.text, vazioZero: true);
      final dc = decimalCompra(b.desconto.text, vazioZero: true);
      final pago = totalBaixaCompra(
        principal,
        ac,
        dc,
        centavosBancoCompra(p['vl_saldo']),
      );
      soma += BigInt.from(pago);
      itens.add({
        'cd_compra_parcela': id,
        'vl_baixa': valorRpcCompra(principal),
        'vl_acrescimo': valorRpcCompra(ac),
        'vl_desconto': valorRpcCompra(dc),
      });
    }
    if (itens.isEmpty || soma > BigInt.from(limiteCentavosCompra)) {
      throw const FormatException(
        'Selecione parcelas e confira o total do pagamento.',
      );
    }
    return (itens, soma.toInt());
  }

  Future<void> _executar() async {
    if (!_habilitado || !_confirmado) return;
    late Future<void> Function() executar;
    try {
      final d = widget.detalhe;
      final id = d?.compra['cd_compra'] as int?;
      final obs = opcionalCompra(_obs.text);
      switch (widget.acao) {
        case AcaoCompra.receber:
          final dt = dataCompra(_data.text);
          validarDataLancamentoCompra(
            dt,
            minima: DateTime.parse('${d!.compra['dt_compra']}T00:00:00Z'),
          );
          final itens = _recebimentos();
          executar = () async {
            await widget.repo.receber(id!, dt, itens, _op, obs);
          };
        case AcaoCompra.pagar:
          if (_conta == null) {
            throw const FormatException('Selecione a conta financeira.');
          }
          final dt = dataCompra(_data.text);
          final compra = d!.compra;
          validarDataLancamentoCompra(
            dt,
            minima: DateTime.parse('${compra['dt_compra']}T00:00:00Z'),
          );
          final fornecedor = compra['cd_fornecedor'] as int;
          final p = _pagamentos();
          executar = () async {
            await widget.repo.pagar(
              fornecedor,
              _conta!,
              _forma,
              dt,
              p.$1,
              _op,
              obs,
            );
          };
        case AcaoCompra.cancelar:
          if (obs == null) {
            throw const FormatException('Informe o motivo do cancelamento.');
          }
          executar = () async {
            await widget.repo.cancelar(id!, obs);
          };
        case AcaoCompra.estornar:
          if (obs == null) {
            throw const FormatException('Informe o motivo do estorno.');
          }
          final dt = dataCompra(_data.text);
          validarDataLancamentoCompra(
            dt,
            minima: DateTime.parse(
              '${widget.pagamento!['dt_pagamento']}T00:00:00Z',
            ),
          );
          executar = () async {
            await widget.repo.estornar(
              widget.pagamento!['cd_pagamento'] as int,
              dt,
              obs,
              _op,
            );
          };
        case AcaoCompra.conta:
          final nome = _nome.text.trim();
          if (nome.isEmpty) {
            throw const FormatException('Informe o nome da conta.');
          }
          executar = () => widget.repo.criarConta(nome, _tipoConta);
      }
    } on FormatException catch (e) {
      setState(() => _erro = e.message);
      return;
    }
    setState(() {
      _busy = true;
      _erro = null;
    });
    try {
      await executar();
      if (mounted) widget.onSalvo();
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = mensagemCompra(e);
          _bloqueado = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.detalhe;
    final titulo = switch (widget.acao) {
      AcaoCompra.receber => 'Receber mercadorias',
      AcaoCompra.pagar => 'Pagar fornecedor',
      AcaoCompra.cancelar => 'Cancelar compra',
      AcaoCompra.estornar => 'Estornar pagamento',
      AcaoCompra.conta => 'Cadastrar conta financeira',
    };
    int? valor;
    if (widget.acao == AcaoCompra.pagar) {
      try {
        valor = _pagamentos().$2;
      } on FormatException {
        /* Montante ainda incompleto. */
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: Theme.of(context).textTheme.headlineSmall),
        if (d != null) Text('Compra nº ${d.compra['cd_compra']}'),
        const SizedBox(height: 16),
        if ([
          AcaoCompra.receber,
          AcaoCompra.pagar,
          AcaoCompra.estornar,
        ].contains(widget.acao))
          campoCompra(
            _data,
            'Data *',
            dica: 'DD/MM/AAAA',
            habilitado: _habilitado,
            mudou: _mudou,
          ),
        if (widget.acao == AcaoCompra.receber) ...[
          const MessageBox(
            'Registre somente mercadorias efetivamente recebidas. Esta operação integra o estoque e não movimenta o caixa.',
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: !_habilitado
                ? null
                : () => setState(() {
                    for (final i in d!.itens) {
                      _quantidades[i['cd_compra_item']]?.text =
                          (i['qt_pendente'] as num).toInt().toString();
                    }
                    _confirmado = false;
                  }),
            child: const Text('Preencher todas as quantidades pendentes'),
          ),
          for (final i in d!.itens)
            if (_quantidades.containsKey(i['cd_compra_item']))
              Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.nomeProduto(i['cd_produto'])),
                      Text(
                        'Comprado: ${i['qt_produto']} • Recebido: ${i['qt_recebida']} • Pendente: ${i['qt_pendente']}',
                      ),
                      const SizedBox(height: 8),
                      campoCompra(
                        _quantidades[i['cd_compra_item']]!,
                        'Quantidade recebida agora',
                        numero: true,
                        habilitado: _habilitado,
                        mudou: _mudou,
                      ),
                    ],
                  ),
                ),
              ),
        ],
        if (widget.acao == AcaoCompra.pagar) ...[
          escolhaCompra(
            'conta_financeira',
            'Conta financeira *',
            ativosCompra(widget.contas, 'conta_financeira'),
            _conta,
            !_habilitado
                ? null
                : (v) => setState(() {
                    _conta = v;
                    _confirmado = false;
                  }),
          ),
          escolhaCompra(
            'forma_pagamento',
            'Forma de pagamento',
            ativosCompra(widget.formas, 'forma_pagamento'),
            _forma,
            !_habilitado
                ? null
                : (v) => setState(() {
                    _forma = v;
                    _confirmado = false;
                  }),
            vazio: 'Não informada',
          ),
          const Text(
            'Selecione as parcelas desta compra. É possível baixar parte do saldo.',
          ),
          for (final p in d!.parcelas)
            if (_baixas.containsKey(p['cd_compra_parcela']))
              Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _selecionadas.contains(p['cd_compra_parcela']),
                        title: Text(
                          'Parcela ${p['nr_parcela']} • ${exibirDataCompra(p['dt_vencimento'])}',
                        ),
                        subtitle: Text('Saldo: ${brlCompra(p['vl_saldo'])}'),
                        onChanged: !_habilitado
                            ? null
                            : (v) => setState(() {
                                final id = p['cd_compra_parcela'] as int;
                                if (v == true) {
                                  _selecionadas.add(id);
                                } else {
                                  _selecionadas.remove(id);
                                }
                                _confirmado = false;
                              }),
                      ),
                      if (_selecionadas.contains(p['cd_compra_parcela'])) ...[
                        campoCompra(
                          _baixas[p['cd_compra_parcela']]!.principal,
                          'Principal a baixar (R\$)',
                          numero: true,
                          habilitado: _habilitado,
                          mudou: _mudou,
                        ),
                        campoCompra(
                          _baixas[p['cd_compra_parcela']]!.acrescimo,
                          'Juros / acréscimo (R\$)',
                          numero: true,
                          habilitado: _habilitado,
                          mudou: _mudou,
                        ),
                        campoCompra(
                          _baixas[p['cd_compra_parcela']]!.desconto,
                          'Desconto financeiro (R\$)',
                          numero: true,
                          habilitado: _habilitado,
                          mudou: _mudou,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          Text(
            'Saída do caixa: ${valor == null ? '—' : brlCompra(valorRpcCompra(valor))}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 10),
          const MessageBox(
            'Confirme somente um pagamento efetivamente realizado. O banco baixa as parcelas e registra a saída de caixa na mesma transação.',
          ),
        ],
        if (widget.acao == AcaoCompra.cancelar)
          const MessageBox(
            'O cancelamento preserva a compra no histórico e elimina a obrigação aberta. Compras recebidas não podem ser canceladas; pagamentos precisam ser estornados antes.',
          ),
        if (widget.acao == AcaoCompra.estornar)
          MessageBox(
            'Estorno integral do pagamento nº ${widget.pagamento!['cd_pagamento']}, no valor de ${brlCompra(widget.pagamento!['vl_pagamento'])}. Todas as parcelas abrangidas serão reabertas e o caixa terá a contrapartida.',
          ),
        if (widget.acao == AcaoCompra.conta) ...[
          campoCompra(
            _nome,
            'Nome da conta *',
            habilitado: _habilitado,
            mudou: _mudou,
          ),
          DropdownButtonFormField<String>(
            initialValue: _tipoConta,
            decoration: const InputDecoration(labelText: 'Tipo da conta'),
            items: const [
              DropdownMenuItem(value: 'DINHEIRO', child: Text('Dinheiro')),
              DropdownMenuItem(value: 'BANCO', child: Text('Banco')),
              DropdownMenuItem(value: 'CARTEIRA', child: Text('Carteira')),
              DropdownMenuItem(value: 'OUTRA', child: Text('Outra')),
            ],
            onChanged: !_habilitado
                ? null
                : (v) => setState(() {
                    _tipoConta = v ?? 'DINHEIRO';
                    _confirmado = false;
                  }),
          ),
          const SizedBox(height: 10),
          const MessageBox(
            'A conta é criada sem lançamento inicial. O saldo inicial será tratado no módulo financeiro.',
          ),
        ] else ...[
          const SizedBox(height: 12),
          campoCompra(
            _obs,
            [AcaoCompra.cancelar, AcaoCompra.estornar].contains(widget.acao)
                ? 'Motivo *'
                : 'Observação',
            linhas: 2,
            habilitado: _habilitado,
            mudou: _mudou,
          ),
        ],
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Conferi os dados e confirmo esta operação'),
          value: _confirmado,
          onChanged: !_habilitado
              ? null
              : (v) => setState(() => _confirmado = v ?? false),
        ),
        if (_erro != null) MessageBox(_erro!, error: true),
        if (_bloqueado &&
            [
              AcaoCompra.receber,
              AcaoCompra.pagar,
              AcaoCompra.estornar,
            ].contains(widget.acao))
          Text('Identificador da operação: $_op'),
        if (_busy) const LinearProgressIndicator(),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          children: [
            FilledButton(
              onPressed: !_habilitado || !_confirmado ? null : _executar,
              child: Text(titulo),
            ),
            OutlinedButton(
              onPressed: _busy ? null : widget.onVoltar,
              child: Text(_bloqueado ? 'Voltar e consultar' : 'Cancelar'),
            ),
          ],
        ),
      ],
    );
  }
}

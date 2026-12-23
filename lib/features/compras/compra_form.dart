import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'compra_model.dart';
import 'compra_repository.dart';

Widget campoCompra(
  TextEditingController controller,
  String label, {
  bool habilitado = true,
  String? dica,
  bool numero = false,
  VoidCallback? mudou,
  int linhas = 1,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextField(
    controller: controller,
    enabled: habilitado,
    maxLines: linhas,
    keyboardType: numero
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    onChanged: mudou == null ? null : (_) => mudou(),
    decoration: InputDecoration(labelText: label, helperText: dica),
  ),
);

List<CompraRow> ativosCompra(List<CompraRow> rows, String tipo) =>
    rows.where((r) => r['sn_ativo'] == true).toList()..sort(
      (a, b) => a['nm_$tipo'].toString().toLowerCase().compareTo(
        b['nm_$tipo'].toString().toLowerCase(),
      ),
    );

Widget escolhaCompra(
  String tipo,
  String label,
  List<CompraRow> rows,
  int? valor,
  ValueChanged<int?>? mudou, {
  String? vazio,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: DropdownButtonFormField<int>(
    initialValue: valor ?? (vazio != null ? 0 : null),
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      if (vazio != null) DropdownMenuItem(value: 0, child: Text(vazio)),
      for (final r in rows)
        DropdownMenuItem(
          value: r['cd_$tipo'] as int,
          child: Text(
            r['nm_$tipo'].toString(),
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ],
    onChanged: mudou == null ? null : (v) => mudou(v == 0 ? null : v),
  ),
);

class _ItemEntrada {
  int? produto;
  final qt = TextEditingController(text: '1');
  final valor = TextEditingController();
  void dispose() {
    qt.dispose();
    valor.dispose();
  }

  ItemCompra ler() {
    if (produto == null) {
      throw const FormatException('Selecione o produto de cada item.');
    }
    return ItemCompra(
      produto!,
      inteiroCompra(qt.text),
      decimalCompra(valor.text, casas: 4, inteiros: 10),
    );
  }
}

class _ParcelaEntrada {
  _ParcelaEntrada(DateTime d, int? centavos)
    : data = TextEditingController(text: textoDataCompra(d)),
      valor = TextEditingController(
        text: centavos == null ? '' : decimalTextoCompra(centavos),
      );
  final TextEditingController data, valor;
  ParcelaCompra ler() =>
      ParcelaCompra(dataCompra(data.text), decimalCompra(valor.text));
  void dispose() {
    data.dispose();
    valor.dispose();
  }
}

class NovaCompraForm extends StatefulWidget {
  const NovaCompraForm({
    super.key,
    required this.repo,
    required this.fornecedores,
    required this.produtos,
    required this.onVoltar,
    required this.onSalvo,
  });
  final CompraRepository repo;
  final List<CompraRow> fornecedores, produtos;
  final VoidCallback onVoltar;
  final ValueChanged<int> onSalvo;
  @override
  State<NovaCompraForm> createState() => _NovaCompraFormState();
}

class _NovaCompraFormState extends State<NovaCompraForm> {
  final _data = TextEditingController(text: textoDataCompra(hojeCompra()));
  final _pedido = TextEditingController();
  final _nota = TextEditingController();
  final _obs = TextEditingController();
  final _desconto = TextEditingController(text: '0');
  final _frete = TextEditingController(text: '0');
  final _acrescimo = TextEditingController(text: '0');
  final _numero = TextEditingController(text: '1');
  final _primeiro = TextEditingController(text: textoDataCompra(hojeCompra()));
  final _entrada = TextEditingController(text: '0');
  final _itens = <_ItemEntrada>[_ItemEntrada()];
  final _parcelas = <_ParcelaEntrada>[];
  final _operacao = operacaoCompra();
  int? _fornecedor;
  String _tipo = 'REAIS';
  String? _erro;
  bool _busy = false, _bloqueado = false;
  bool get _habilitado => !_busy && !_bloqueado;

  @override
  void dispose() {
    for (final c in [
      _data,
      _pedido,
      _nota,
      _obs,
      _desconto,
      _frete,
      _acrescimo,
      _numero,
      _primeiro,
      _entrada,
    ]) {
      c.dispose();
    }
    for (final i in _itens) {
      i.dispose();
    }
    for (final p in _parcelas) {
      p.dispose();
    }
    super.dispose();
  }

  List<ItemCompra> _lerItens() => _itens.map((i) => i.ler()).toList();
  TotaisCompra _totais(List<ItemCompra> itens) => TotaisCompra.calcular(
    itens,
    _tipo,
    decimalCompra(_desconto.text, vazioZero: true),
    decimalCompra(_frete.text, vazioZero: true),
    decimalCompra(_acrescimo.text, vazioZero: true),
  );

  void _mudou() => setState(() {
    _erro = null;
  });
  void _gerar() {
    try {
      final dt = dataCompra(_data.text);
      validarDataLancamentoCompra(dt);
      final p = gerarParcelasCompra(
        _totais(_lerItens()).total,
        inteiroCompra(_numero.text, max: 120),
        dt,
        dataCompra(_primeiro.text),
        entrada: decimalCompra(_entrada.text, vazioZero: true),
      );
      setState(() {
        for (final a in _parcelas) {
          a.dispose();
        }
        _parcelas.clear();
        _parcelas.addAll(p.map((x) => _ParcelaEntrada(x.data, x.centavos)));
        _erro = null;
      });
    } on FormatException catch (e) {
      setState(() => _erro = e.message);
    }
  }

  Future<void> _salvar() async {
    if (!_habilitado) return;
    late CompraRow dados;
    try {
      if (_fornecedor == null) {
        throw const FormatException('Selecione o fornecedor.');
      }
      final dt = dataCompra(_data.text);
      validarDataLancamentoCompra(dt);
      final itens = _lerItens();
      final t = _totais(itens);
      final parcelas = _parcelas.map((x) => x.ler()).toList();
      validarParcelasCompra(parcelas, t.total, dt);
      dados = {
        'p_fornecedor': _fornecedor,
        'p_data': isoCompra(dt),
        'p_itens': itens.map((i) => i.toJson()).toList(),
        'p_parcelas': parcelas.map((p) => p.toJson()).toList(),
        'p_operacao': _operacao,
        'p_tp_desconto': _tipo,
        'p_desconto': valorRpcCompra(
          decimalCompra(_desconto.text, vazioZero: true),
        ),
        'p_frete': valorRpcCompra(t.frete),
        'p_acrescimo': valorRpcCompra(t.acrescimo),
        'p_pedido': opcionalCompra(_pedido.text),
        'p_nota': opcionalCompra(_nota.text),
        'p_obs': opcionalCompra(_obs.text),
      };
    } on FormatException catch (e) {
      setState(() => _erro = e.message);
      return;
    }
    setState(() {
      _busy = true;
      _erro = null;
    });
    try {
      final id = await widget.repo.registrarCompra(dados);
      if (mounted) widget.onSalvo(id);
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
    TotaisCompra? t;
    try {
      t = _totais(_lerItens());
    } on FormatException {
      /* Formulário ainda incompleto. */
    }
    int? somaParcelas;
    try {
      final soma = _parcelas.fold(
        BigInt.zero,
        (s, p) => s + BigInt.from(p.ler().centavos),
      );
      if (soma <= BigInt.from(limiteCentavosCompra)) {
        somaParcelas = soma.toInt();
      }
    } on FormatException {
      /* Formulário ainda incompleto. */
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Nova compra', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 16),
        escolhaCompra(
          'fornecedor',
          'Fornecedor *',
          ativosCompra(widget.fornecedores, 'fornecedor'),
          _fornecedor,
          _habilitado ? (v) => setState(() => _fornecedor = v) : null,
        ),
        campoCompra(
          _data,
          'Data da compra *',
          dica: 'DD/MM/AAAA',
          habilitado: _habilitado,
        ),
        campoCompra(_pedido, 'Número do pedido', habilitado: _habilitado),
        campoCompra(_nota, 'Nota fiscal', habilitado: _habilitado),
        const SizedBox(height: 8),
        Text('Produtos', style: Theme.of(context).textTheme.titleLarge),
        for (var i = 0; i < _itens.length; i++)
          Card(
            key: ObjectKey(_itens[i]),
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
                          'Item ${i + 1}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (_itens.length > 1)
                        IconButton(
                          tooltip: 'Remover item',
                          icon: const Icon(Icons.close),
                          onPressed: !_habilitado
                              ? null
                              : () => setState(
                                  () => _itens.removeAt(i).dispose(),
                                ),
                        ),
                    ],
                  ),
                  escolhaCompra(
                    'produto',
                    'Produto *',
                    ativosCompra(widget.produtos, 'produto'),
                    _itens[i].produto,
                    !_habilitado
                        ? null
                        : (v) => setState(() => _itens[i].produto = v),
                  ),
                  campoCompra(
                    _itens[i].qt,
                    'Quantidade *',
                    numero: true,
                    habilitado: _habilitado,
                    mudou: _mudou,
                  ),
                  campoCompra(
                    _itens[i].valor,
                    'Custo unitário (R\$) *',
                    numero: true,
                    habilitado: _habilitado,
                    dica: 'Até quatro casas decimais. Zero para bonificação.',
                    mudou: _mudou,
                  ),
                ],
              ),
            ),
          ),
        OutlinedButton.icon(
          onPressed: !_habilitado || _itens.length >= 500
              ? null
              : () => setState(() => _itens.add(_ItemEntrada())),
          icon: const Icon(Icons.add),
          label: const Text('Adicionar item'),
        ),
        const SizedBox(height: 20),
        Text(
          'Valores da compra',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: _tipo,
          decoration: const InputDecoration(labelText: 'Desconto'),
          items: const [
            DropdownMenuItem(value: 'REAIS', child: Text('Em reais')),
            DropdownMenuItem(value: 'PERCENTUAL', child: Text('Percentual')),
          ],
          onChanged: !_habilitado
              ? null
              : (v) => setState(() => _tipo = v ?? 'REAIS'),
        ),
        const SizedBox(height: 10),
        campoCompra(
          _desconto,
          _tipo == 'REAIS' ? 'Desconto (R\$)' : 'Desconto (%)',
          numero: true,
          habilitado: _habilitado,
          mudou: _mudou,
        ),
        campoCompra(
          _frete,
          'Frete (R\$)',
          numero: true,
          habilitado: _habilitado,
          mudou: _mudou,
        ),
        campoCompra(
          _acrescimo,
          'Acréscimo financeiro (R\$)',
          numero: true,
          habilitado: _habilitado,
          mudou: _mudou,
          dica: 'Integra a obrigação, não o custo de estoque.',
        ),
        Card(
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bruto: ${t == null ? '—' : brlCompra(valorRpcCompra(t.bruto))}',
                ),
                if (t != null)
                  Text(
                    'Desconto efetivo: ${brlCompra(valorRpcCompra(t.desconto))}',
                  ),
                Text(
                  'Total: ${t == null ? '—' : brlCompra(valorRpcCompra(t.total))}',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('Parcelas a pagar', style: Theme.of(context).textTheme.titleLarge),
        const Text(
          'À vista: uma parcela com vencimento no dia da compra. A entrada também é uma parcela; nenhum valor é baixado automaticamente.',
        ),
        const SizedBox(height: 12),
        campoCompra(
          _numero,
          'Quantidade de parcelas (sem entrada)',
          numero: true,
          habilitado: _habilitado,
        ),
        campoCompra(
          _primeiro,
          'Primeiro vencimento',
          dica: 'DD/MM/AAAA',
          habilitado: _habilitado,
        ),
        campoCompra(
          _entrada,
          'Entrada opcional (R\$)',
          numero: true,
          habilitado: _habilitado,
          dica: 'Quando informada, vence na data da compra.',
        ),
        OutlinedButton.icon(
          onPressed: !_habilitado ? null : _gerar,
          icon: const Icon(Icons.calculate_outlined),
          label: const Text('Gerar / recalcular parcelas'),
        ),
        for (var i = 0; i < _parcelas.length; i++)
          Card(
            key: ObjectKey(_parcelas[i]),
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Parcela ${i + 1}')),
                      IconButton(
                        tooltip: 'Remover parcela',
                        icon: const Icon(Icons.close),
                        onPressed: !_habilitado
                            ? null
                            : () => setState(
                                () => _parcelas.removeAt(i).dispose(),
                              ),
                      ),
                    ],
                  ),
                  campoCompra(
                    _parcelas[i].data,
                    'Vencimento',
                    habilitado: _habilitado,
                    mudou: _mudou,
                  ),
                  campoCompra(
                    _parcelas[i].valor,
                    'Valor (R\$)',
                    numero: true,
                    habilitado: _habilitado,
                    mudou: _mudou,
                  ),
                ],
              ),
            ),
          ),
        Text(
          'Total das parcelas: ${somaParcelas == null ? '—' : brlCompra(valorRpcCompra(somaParcelas))}',
        ),
        if (t != null && somaParcelas != null && t.total != somaParcelas)
          const MessageBox(
            'A soma das parcelas ainda não fecha com o total. Recalcule ou ajuste os valores.',
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: !_habilitado || _parcelas.length >= 120
              ? null
              : () => setState(
                  () => _parcelas.add(_ParcelaEntrada(hojeCompra(), null)),
                ),
          icon: const Icon(Icons.add),
          label: const Text('Adicionar parcela manual'),
        ),
        const SizedBox(height: 16),
        campoCompra(_obs, 'Observações', habilitado: _habilitado, linhas: 2),
        const MessageBox(
          'O registro gera uma obrigação a pagar. A entrada no estoque exige recebimento, e a saída do caixa exige pagamento separado.',
        ),
        if (_erro != null) ...[
          const SizedBox(height: 10),
          MessageBox(_erro!, error: true),
        ],
        if (_bloqueado) Text('Identificador da operação: $_operacao'),
        const SizedBox(height: 16),
        if (_busy) const LinearProgressIndicator(),
        Wrap(
          spacing: 12,
          children: [
            FilledButton.icon(
              onPressed: !_habilitado ? null : _salvar,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Registrar compra'),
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

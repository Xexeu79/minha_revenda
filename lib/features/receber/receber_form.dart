import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../compras/compra_model.dart';
import '../vendas/venda_dialog.dart';
import '../vendas/venda_form.dart';
import '../vendas/venda_model.dart';
import '../vendas/venda_repository.dart';
import 'receber_model.dart';
import 'receber_repository.dart';

class _BaixaEdicao {
  _BaixaEdicao(this.titulo)
    : principal = decimalTextoCompra(centavosBancoCompra(titulo['vl_saldo']));
  final VendaRow titulo;
  String principal, acrescimo = '0', desconto = '0';
  BaixaReceber get valor => BaixaReceber(
    titulo: idVenda(titulo['cd_conta_receber']),
    saldo: centavosBancoCompra(titulo['vl_saldo']),
    principal: decimalCompra(principal),
    acrescimo: decimalCompra(acrescimo, vazioZero: true),
    desconto: decimalCompra(desconto, vazioZero: true),
  );
}

class _FormaEdicao {
  _FormaEdicao(this.valor);
  int? forma, conta;
  String valor;
  FormaReceber get dados =>
      FormaReceber(forma ?? 0, conta ?? 0, decimalCompra(valor));
}

Widget campoReceberTexto({
  required String label,
  required String valor,
  required ValueChanged<String>? onChanged,
  bool dinheiro = false,
  Key? key,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextFormField(
    key: key,
    initialValue: valor,
    enabled: onChanged != null,
    keyboardType: dinheiro
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    decoration: InputDecoration(labelText: label),
    onChanged: onChanged,
  ),
);

class ReceberForm extends StatefulWidget {
  const ReceberForm({
    super.key,
    required this.repo,
    required this.titulos,
    required this.nomeCliente,
    required this.formas,
    required this.contas,
    required this.onIncerto,
  });
  final ReceberRepository repo;
  final List<VendaRow> titulos, formas, contas;
  final String nomeCliente;
  final ValueChanged<String> onIncerto;
  @override
  State<ReceberForm> createState() => _ReceberFormState();
}

class _ReceberFormState extends State<ReceberForm> {
  late final List<_BaixaEdicao> _baixas;
  final _formas = <_FormaEdicao>[];
  final _op = operacaoCompra();
  String _data = textoDataCompra(hojeCompra()), _obs = '';
  String? _erro;
  bool _busy = false, _incerto = false;

  bool get _edit => !_busy && !_incerto;
  @override
  void initState() {
    super.initState();
    _baixas = widget.titulos.map(_BaixaEdicao.new).toList();
  }

  TotaisReceber _totais() =>
      TotaisReceber.calcular(_baixas.map((b) => b.valor).toList());

  void _adicionarForma() {
    try {
      final total = _totais().recebido;
      if (_formas.length >= 50) {
        throw const FormatException('Limite de 50 formas.');
      }
      var soma = BigInt.zero;
      for (final f in _formas) {
        soma += BigInt.from(decimalCompra(f.valor, vazioZero: true));
      }
      final restante = BigInt.from(total) - soma;
      setState(() {
        _formas.add(
          _FormaEdicao(
            decimalTextoCompra(restante > BigInt.zero ? restante.toInt() : 0),
          ),
        );
        _erro = null;
      });
    } catch (e) {
      setState(() => _erro = mensagemVenda(e));
    }
  }

  Future<void> _salvar() async {
    if (!_edit) {
      return;
    }
    setState(() {
      _busy = true;
      _erro = null;
    });
    var enviada = false;
    try {
      widget.repo.api.sessao(grava: true);
      final data = dataCompra(_data);
      validarTitulosReceber(widget.titulos, data);
      final baixas = _baixas.map((b) => b.valor).toList();
      final formas = _formas.map((f) => f.dados).toList();
      final totais = TotaisReceber.calcular(baixas);
      totais.validarFormas(formas);
      final args = <String, dynamic>{
        'p_cliente': idOpcionalReceber(widget.titulos.first['cd_cliente']),
        'p_data': isoCompra(data),
        'p_itens': baixas.map((b) => b.toJson()).toList(),
        'p_formas': formas.map((f) => f.toJson()).toList(),
        'p_operacao': _op,
        'p_obs': opcionalCompra(_obs),
      };
      final ok = await mostrarModalVenda<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Confirmar recebimento'),
          content: Text(
            '${widget.nomeCliente}\nPrincipal: ${brlCentavosReceber(totais.principal)}\nAcréscimo: ${brlCentavosReceber(totais.acrescimo)}\nDesconto: ${brlCentavosReceber(totais.desconto)}\nValor efetivamente pago: ${brlCentavosReceber(totais.recebido)}\nConfirme somente dinheiro realmente recebido ou pagamento realizado. Cartões podem ficar pendentes de liquidação.',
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
      if (ok != true || !mounted) {
        return;
      }
      enviada = true;
      final id = await widget.repo.registrar(args);
      if (mounted) {
        Navigator.pop(context, id);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = mensagemVenda(e);
          if (enviada && !rejeicaoReceber(e)) {
            _incerto = true;
            widget.onIncerto(_op);
            _erro = 'Resultado incerto. Consulte a chave no histórico antes de qualquer novo lançamento.';
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _consultar() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final id = await widget.repo.consultar(_op);
      if (!mounted) {
        return;
      }
      if (id != null) {
        Navigator.pop(context, id);
        return;
      }
      setState(
        () => _erro = 'Recebimento ainda não localizado. Aguarde e consulte novamente. Não repita a baixa sem verificar.',
      );
    } catch (e) {
      if (mounted) {
        setState(() => _erro = mensagemVenda(e));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    TotaisReceber? total;
    int? soma;
    try {
      total = _totais();
      var bruto = BigInt.zero;
      for (final f in _formas) {
        bruto += BigInt.from(decimalCompra(f.valor, vazioZero: true));
      }
      if (bruto <= BigInt.from(limiteCentavosCompra)) {
        soma = bruto.toInt();
      }
    } catch (_) {}
    final formas = [
      for (final f in widget.formas)
        (idVenda(f['cd_forma_pagamento']), f['nm_forma_pagamento'].toString()),
    ];
    final contas = [
      for (final c in widget.contas)
        (
          idVenda(c['cd_conta_financeira']),
          c['nm_conta_financeira'].toString(),
        ),
    ];
    return PopScope(
      canPop: !_busy && !_incerto,
      child: Scaffold(
        appBar: AppBar(title: const Text('Registrar recebimento')),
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
                      widget.nomeCliente,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    campoReceberTexto(
                      label: 'Data (DD/MM/AAAA)',
                      valor: _data,
                      onChanged: _edit ? (s) => _data = s : null,
                    ),
                    const Text(
                      'Títulos selecionados',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    for (final b in _baixas)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Título #${b.titulo['cd_conta_receber']} • ${origemReceber(b.titulo)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Vencimento: ${b.titulo['dt_vencimento'] == null ? 'Sem vencimento' : exibirDataCompra(b.titulo['dt_vencimento'])}\nSaldo: ${brlCompra(b.titulo['vl_saldo'])}\nJuros sugeridos: ${brlCompra(b.titulo['vl_juros_sugerido'])} • Multa sugerida: ${brlCompra(b.titulo['vl_multa_sugerida'])}',
                              ),
                              const SizedBox(height: 8),
                              campoReceberTexto(
                                label: 'Principal a baixar',
                                valor: b.principal,
                                dinheiro: true,
                                onChanged: _edit
                                    ? (s) => setState(() => b.principal = s)
                                    : null,
                              ),
                              campoReceberTexto(
                                label: 'Acréscimo (juros/multa)',
                                valor: b.acrescimo,
                                dinheiro: true,
                                onChanged: _edit
                                    ? (s) => setState(() => b.acrescimo = s)
                                    : null,
                              ),
                              campoReceberTexto(
                                label: 'Desconto concedido',
                                valor: b.desconto,
                                dinheiro: true,
                                onChanged: _edit
                                    ? (s) => setState(() => b.desconto = s)
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (total != null)
                      MessageBox(
                        'Principal: ${brlCentavosReceber(total.principal)}\nAcréscimo: ${brlCentavosReceber(total.acrescimo)} • Desconto: ${brlCentavosReceber(total.desconto)}\nValor pago: ${brlCentavosReceber(total.recebido)}',
                      )
                    else
                      const MessageBox(
                        'Revise os valores das baixas.',
                        error: true,
                      ),
                    const SizedBox(height: 16),
                    const Text(
                      'Formas de pagamento',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const Text(
                      'A taxa e o prazo seguem o cadastro da forma. Cartão fica pendente de liquidação por padrão.',
                    ),
                    for (final f in _formas)
                      Card(
                        key: ObjectKey(f),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              listaVenda<int>(
                                'Forma de pagamento',
                                f.forma,
                                formas,
                                _edit
                                    ? (v) => setState(() => f.forma = v)
                                    : null,
                              ),
                              listaVenda<int>(
                                'Conta de destino',
                                f.conta,
                                contas,
                                _edit
                                    ? (v) => setState(() => f.conta = v)
                                    : null,
                              ),
                              if (f.forma != null) ...[
                                for (final forma in widget.formas.where(
                                  (r) =>
                                      idVenda(r['cd_forma_pagamento']) ==
                                      f.forma,
                                ))
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Text(
                                      'Taxa prevista: ${forma['pc_taxa_referencia']}% • Prazo: ${forma['qt_dias_liquidacao']} dia(s)',
                                    ),
                                  ),
                              ],
                              campoReceberTexto(
                                label: 'Valor recebido nesta forma',
                                valor: f.valor,
                                dinheiro: true,
                                onChanged: _edit
                                    ? (s) => setState(() => f.valor = s)
                                    : null,
                              ),
                              TextButton(
                                onPressed: _edit
                                    ? () => setState(() => _formas.remove(f))
                                    : null,
                                child: const Text('Remover forma'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: _edit ? _adicionarForma : null,
                      icon: const Icon(Icons.add),
                      label: const Text('Adicionar forma'),
                    ),
                    if (total != null && soma != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'Total das formas: ${brlCentavosReceber(soma)}\nDiferença: ${brlCentavosReceber(total.recebido - soma)}',
                        ),
                      ),
                    campoReceberTexto(
                      label: 'Observação',
                      valor: _obs,
                      onChanged: _edit ? (s) => _obs = s : null,
                    ),
                    SelectableText(
                      'Chave: $_op',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (_erro != null) MessageBox(_erro!, error: true),
                    if (_busy) const LinearProgressIndicator(),
                    if (_incerto) ...[
                      OutlinedButton(
                        onPressed: _busy ? null : _consultar,
                        child: const Text('Consultar recebimento pela chave'),
                      ),
                      TextButton(
                        onPressed: _busy ? null : () => Navigator.pop(context),
                        child: const Text(
                          'Voltar para conferência sem reenviar',
                        ),
                      ),
                    ],
                    FilledButton.icon(
                      onPressed: _edit ? _salvar : null,
                      icon: const Icon(Icons.check),
                      label: const Text('Registrar recebimento'),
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

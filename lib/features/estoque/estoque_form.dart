import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../compras/compra_form.dart';
import '../compras/compra_model.dart';
import '../produtos/produto_model.dart';
import 'estoque_model.dart';
import 'estoque_repository.dart';

enum AcaoEstoque { movimento, reservar, liberar }

class EstoqueForm extends StatefulWidget {
  const EstoqueForm({
    super.key,
    required this.repo,
    required this.acao,
    required this.detalhe,
    required this.clientes,
    required this.onVoltar,
    required this.onSalvo,
    this.reserva,
  });

  final EstoqueRepository repo;
  final AcaoEstoque acao;
  final EstoqueDetalhe detalhe;
  final List<EstoqueRow> clientes;
  final EstoqueRow? reserva;
  final VoidCallback onVoltar, onSalvo;

  @override
  State<EstoqueForm> createState() => _EstoqueFormState();
}

class _EstoqueFormState extends State<EstoqueForm> {
  final _qt = TextEditingController(text: '1');
  final _data = TextEditingController(text: textoDataCompra(hojeCompra()));
  final _custo = TextEditingController();
  final _obs = TextEditingController();
  final _validade = TextEditingController();
  final _op = operacaoCompra();
  late TipoMovimentoEstoque _tipo;
  int? _cliente;
  String? _erro;
  bool _busy = false, _bloqueado = false, _confirmado = false;
  bool get _habilitado => !_busy && !_bloqueado;
  int get _fisico => quantidadeEstoque(widget.detalhe.posicao['qt_fisico']);
  int get _disponivel =>
      quantidadeEstoque(widget.detalhe.posicao['qt_disponivel']);
  int get _produto => widget.detalhe.posicao['cd_produto'] as int;

  @override
  void initState() {
    super.initState();
    _tipo = widget.detalhe.temMovimento
        ? TipoMovimentoEstoque.ajusteEntrada
        : TipoMovimentoEstoque.saldoInicial;
  }

  @override
  void dispose() {
    for (final c in [_qt, _data, _custo, _obs, _validade]) {
      c.dispose();
    }
    super.dispose();
  }

  void _mudou() => setState(() {
    _confirmado = false;
    _erro = null;
  });

  Future<void> _salvar() async {
    if (!_habilitado || !_confirmado) return;
    late Future<int> Function() acao;
    try {
      final obs = _obs.text.trim();
      switch (widget.acao) {
        case AcaoEstoque.movimento:
          if (obs.isEmpty) {
            throw const FormatException('Informe o motivo da movimentação.');
          }
          final qt = inteiroCompra(_qt.text);
          final data = dataCompra(_data.text);
          final ultimo = widget.detalhe.custo?['dt_ultimo_movimento'];
          validarDataLancamentoCompra(
            data,
            minima: ultimo == null
                ? null
                : DateTime.parse('${ultimo}T00:00:00Z'),
          );
          validarMovimentoEstoque(
            tipo: _tipo,
            quantidade: qt,
            fisico: _fisico,
            disponivel: _disponivel,
            teveMovimento: widget.detalhe.temMovimento,
          );
          final custo = custoEntradaEstoque(
            _custo.text,
            exige: _tipo.exigeCusto(_fisico),
          );
          acao = () async {
            final atual = await widget.repo.detalhe(_produto);
            if (atual.posicao['qt_fisico'] !=
                    widget.detalhe.posicao['qt_fisico'] ||
                atual.posicao['qt_reservada'] !=
                    widget.detalhe.posicao['qt_reservada'] ||
                atual.custo?['vl_custo_total'] !=
                    widget.detalhe.custo?['vl_custo_total'] ||
                atual.custo?['dt_ultimo_movimento'] !=
                    widget.detalhe.custo?['dt_ultimo_movimento']) {
              throw const FormatException(
                'O saldo mudou. Volte e atualize antes de movimentar.',
              );
            }
            return widget.repo.movimento(
              _produto,
              _tipo,
              qt,
              data,
              _op,
              obs,
              custo,
            );
          };
        case AcaoEstoque.reservar:
          final qt = inteiroCompra(_qt.text);
          if (qt > _disponivel) {
            throw const FormatException('Quantidade maior que o disponível.');
          }
          final validade = validadeReservaEstoque(
            _validade.text,
            DateTime.now().toUtc(),
          );
          acao = () => widget.repo.reservar(
            _produto,
            qt,
            _op,
            _cliente,
            validade,
            opcionalCompra(obs),
          );
        case AcaoEstoque.liberar:
          if (obs.isEmpty) {
            throw const FormatException('Informe o motivo da liberação.');
          }
          acao = () => widget.repo.liberar(
            widget.reserva!['cd_estoque_reserva'] as int,
            obs,
          );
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
      await acao();
      if (mounted) widget.onSalvo();
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = mensagemEstoque(e);
          _bloqueado = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final titulo = switch (widget.acao) {
      AcaoEstoque.movimento => 'Movimentação manual',
      AcaoEstoque.reservar => 'Reservar estoque',
      AcaoEstoque.liberar => 'Liberar reserva',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: Theme.of(context).textTheme.headlineSmall),
        Text(widget.detalhe.posicao['nm_produto'].toString()),
        const SizedBox(height: 6),
        Text(
          'Físico: $_fisico • Reservado: ${widget.detalhe.posicao['qt_reservada']} • Disponível: $_disponivel',
        ),
        const SizedBox(height: 16),
        if (widget.acao == AcaoEstoque.movimento) ...[
          DropdownButtonFormField<TipoMovimentoEstoque>(
            initialValue: _tipo,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Tipo de movimento'),
            items: [
              for (final t in TipoMovimentoEstoque.values)
                if (t != TipoMovimentoEstoque.saldoInicial ||
                    !widget.detalhe.temMovimento)
                  DropdownMenuItem(value: t, child: Text(t.rotulo)),
            ],
            onChanged: !_habilitado
                ? null
                : (v) => setState(() {
                    _tipo = v ?? _tipo;
                    _custo.clear();
                    _confirmado = false;
                    _erro = null;
                  }),
          ),
          const SizedBox(height: 12),
          campoCompra(
            _data,
            'Data do movimento *',
            habilitado: _habilitado,
            dica: 'DD/MM/AAAA',
            mudou: _mudou,
          ),
          campoCompra(
            _qt,
            'Quantidade *',
            numero: true,
            habilitado: _habilitado,
            mudou: _mudou,
          ),
          if (_tipo.exigeCusto(_fisico))
            campoCompra(
              _custo,
              'Custo total documentado (R\$) *',
              numero: true,
              habilitado: _habilitado,
              mudou: _mudou,
              dica: 'Não é custo unitário. Informe zero explicitamente se aplicável.',
            )
          else
            MessageBox(
              _tipo == TipoMovimentoEstoque.bonificacao
                  ? 'Bonificação entra com custo zero. O banco recalcula o custo médio.'
                  : 'O valor de custo será calculado pelo banco usando o custo médio existente.',
            ),
          const SizedBox(height: 12),
          const Text(
            'Compras, vendas e devoluções movimentam o estoque pelos seus próprios módulos.',
          ),
          const SizedBox(height: 10),
        ],
        if (widget.acao == AcaoEstoque.reservar) ...[
          campoCompra(
            _qt,
            'Quantidade a reservar *',
            numero: true,
            habilitado: _habilitado,
            mudou: _mudou,
          ),
          escolhaCompra(
            'cliente',
            'Cliente (opcional)',
            ativosCompra(widget.clientes, 'cliente'),
            _cliente,
            !_habilitado
                ? null
                : (v) => setState(() {
                    _cliente = v;
                    _confirmado = false;
                  }),
            vazio: 'Sem cliente vinculado',
          ),
          campoCompra(
            _validade,
            'Validade (opcional)',
            habilitado: _habilitado,
            mudou: _mudou,
            dica: 'DD/MM/AAAA HH:MM — horário de Brasília. Vazio: sem vencimento.',
          ),
          const MessageBox(
            'Reserva reduz apenas a disponibilidade. Não altera o físico nem o custo. Ao vencer, deixa de reduzir o disponível.',
          ),
          const SizedBox(height: 10),
        ],
        if (widget.acao == AcaoEstoque.liberar) ...[
          MessageBox(
            'Reserva nº ${widget.reserva!['cd_estoque_reserva']} • ${widget.reserva!['qt_reservada']} un. A reserva será preservada no histórico.',
          ),
          const SizedBox(height: 12),
          if (widget.reserva?['dt_validade'] != null)
            Text(
              'Validade: ${exibirDataProduto(widget.reserva?['dt_validade'])}',
            ),
        ],
        campoCompra(
          _obs,
          widget.acao == AcaoEstoque.reservar ? 'Observações' : 'Motivo *',
          linhas: 2,
          habilitado: _habilitado,
          mudou: _mudou,
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Conferi os dados e confirmo a operação'),
          value: _confirmado,
          onChanged: !_habilitado
              ? null
              : (v) => setState(() => _confirmado = v ?? false),
        ),
        if (_erro != null) MessageBox(_erro!, error: true),
        if (_bloqueado && widget.acao != AcaoEstoque.liberar)
          Text('Identificador da operação: $_op'),
        if (_busy) const LinearProgressIndicator(),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          children: [
            FilledButton(
              onPressed: !_habilitado || !_confirmado ? null : _salvar,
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

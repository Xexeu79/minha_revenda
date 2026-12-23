import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../compras/compra_form.dart';
import '../compras/compra_model.dart';
import 'estoque_model.dart';
import 'estoque_repository.dart';

class _LinhaContagem {
  int? produto;
  final quantidade = TextEditingController();
  final custo = TextEditingController();
  void dispose() {
    quantidade.dispose();
    custo.dispose();
  }
}

class InventarioForm extends StatefulWidget {
  const InventarioForm({
    super.key,
    required this.repo,
    required this.produtos,
    required this.onVoltar,
    required this.onSalvo,
  });
  final EstoqueRepository repo;
  final List<EstoqueRow> produtos;
  final VoidCallback onVoltar;
  final ValueChanged<int> onSalvo;
  @override
  State<InventarioForm> createState() => _InventarioFormState();
}

class _InventarioFormState extends State<InventarioForm> {
  final _data = TextEditingController(text: textoDataCompra(hojeCompra()));
  final _obs = TextEditingController();
  final _linhas = <_LinhaContagem>[_LinhaContagem()];
  final _op = operacaoCompra();
  String? _erro;
  bool _busy = false, _bloqueado = false, _confirmado = false;
  bool get _habilitado => !_busy && !_bloqueado;
  late final List<EstoqueRow> _ordenados;

  @override
  void initState() {
    super.initState();
    _ordenados = widget.produtos.toList()
      ..sort(
        (a, b) => a['nm_produto'].toString().toLowerCase().compareTo(
          b['nm_produto'].toString().toLowerCase(),
        ),
      );
  }

  @override
  void dispose() {
    _data.dispose();
    _obs.dispose();
    for (final l in _linhas) {
      l.dispose();
    }
    super.dispose();
  }

  EstoqueRow? _produto(int? id) {
    for (final p in _ordenados) {
      if (p['cd_produto'] == id) return p;
    }
    return null;
  }

  void _mudou() => setState(() {
    _confirmado = false;
    _erro = null;
  });

  Future<void> _salvar() async {
    if (!_habilitado || !_confirmado) return;
    late DateTime data;
    late List<ContagemEstoque> contagens;
    try {
      data = dataCompra(_data.text);
      validarDataLancamentoCompra(data);
      if (_obs.text.trim().isEmpty) {
        throw const FormatException('Informe a descrição da conferência.');
      }
      contagens = _linhas.map((l) {
        final p = _produto(l.produto);
        if (p == null) {
          throw const FormatException('Selecione todos os produtos.');
        }
        final fisico = quantidadeEstoque(p['qt_fisico']);
        final reservado = quantidadeEstoque(p['qt_reservada']);
        final contado = inteiroCompra(l.quantidade.text, zero: true);
        return ContagemEstoque(
          l.produto!,
          fisico,
          reservado,
          contado,
          custoEntradaEstoque(l.custo.text, exige: fisico == 0 && contado > 0),
        );
      }).toList();
      itensInventarioEstoque(contagens);
    } on FormatException catch (e) {
      setState(() => _erro = e.message);
      return;
    }
    setState(() {
      _busy = true;
      _erro = null;
    });
    try {
      final id = await widget.repo.inventariar(
        data,
        _op,
        _obs.text.trim(),
        contagens,
        widget.produtos,
      );
      if (mounted) widget.onSalvo(id);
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

  Widget _linha(_LinhaContagem l, int indice) {
    final p = _produto(l.produto);
    final fisico = p == null ? null : quantidadeEstoque(p['qt_fisico']);
    final contado = int.tryParse(l.quantidade.text.trim());
    final opcoes = _ordenados
        .where(
          (r) =>
              r['cd_produto'] == l.produto ||
              !_linhas.any((x) => x != l && x.produto == r['cd_produto']),
        )
        .toList();
    return Card(
      key: ObjectKey(l),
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
                    'Produto ${indice + 1}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (_linhas.length > 1)
                  IconButton(
                    tooltip: 'Remover da contagem',
                    onPressed: !_habilitado
                        ? null
                        : () => setState(() {
                            _linhas.remove(l);
                            l.dispose();
                            _confirmado = false;
                          }),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
            DropdownButtonFormField<int>(
              initialValue: l.produto,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Produto *'),
              items: [
                for (final r in opcoes)
                  DropdownMenuItem(
                    value: r['cd_produto'] as int,
                    child: Text(
                      '${r['nm_produto']}${r['sn_ativo'] == false ? ' (inativo)' : ''}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: !_habilitado
                  ? null
                  : (v) => setState(() {
                      l.produto = v;
                      l.quantidade.clear();
                      l.custo.clear();
                      _confirmado = false;
                    }),
            ),
            const SizedBox(height: 8),
            if (p != null)
              Text(
                'Físico no sistema: $fisico • Reservado: ${p['qt_reservada']}',
              ),
            const SizedBox(height: 10),
            campoCompra(
              l.quantidade,
              'Quantidade física contada *',
              numero: true,
              habilitado: _habilitado,
              mudou: _mudou,
              dica: 'Conte todas as unidades, incluindo as reservadas.',
            ),
            if (fisico != null && contado != null && contado >= 0)
              Text(
                'Divergência prevista: ${contado - fisico > 0 ? '+' : ''}${contado - fisico} un.',
              ),
            if (fisico == 0 && contado != null && contado > 0) ...[
              const SizedBox(height: 10),
              campoCompra(
                l.custo,
                'Custo total documentado do ganho (R\$) *',
                numero: true,
                habilitado: _habilitado,
                mudou: _mudou,
                dica: 'Informe zero explicitamente, se aplicável.',
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Novo inventário',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        const MessageBox(
          'Suspenda recebimentos, vendas, reservas e ajustes durante a contagem. A finalização ajusta automaticamente as divergências dos itens informados; os demais produtos não serão alterados.',
        ),
        const SizedBox(height: 12),
        campoCompra(
          _data,
          'Data da contagem *',
          habilitado: _habilitado,
          dica: 'DD/MM/AAAA',
          mudou: _mudou,
        ),
        campoCompra(
          _obs,
          'Descrição da conferência *',
          linhas: 2,
          habilitado: _habilitado,
          mudou: _mudou,
        ),
        for (var i = 0; i < _linhas.length; i++) _linha(_linhas[i], i),
        OutlinedButton.icon(
          onPressed:
              !_habilitado ||
                  _linhas.length >= 500 ||
                  _linhas.length >= _ordenados.length
              ? null
              : () => setState(() {
                  _linhas.add(_LinhaContagem());
                  _confirmado = false;
                }),
          icon: const Icon(Icons.add),
          label: const Text('Adicionar produto contado'),
        ),
        const SizedBox(height: 16),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Conferi fisicamente todos os itens e confirmo a aplicação das divergências',
          ),
          value: _confirmado,
          onChanged: !_habilitado
              ? null
              : (v) => setState(() => _confirmado = v ?? false),
        ),
        if (_erro != null) MessageBox(_erro!, error: true),
        if (_bloqueado) Text('Identificador da operação: $_op'),
        if (_busy) const LinearProgressIndicator(),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          children: [
            FilledButton(
              onPressed: !_habilitado || !_confirmado ? null : _salvar,
              child: const Text('Finalizar inventário'),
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

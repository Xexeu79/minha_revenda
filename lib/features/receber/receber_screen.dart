import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../auth/session_controller.dart';
import '../compras/compra_model.dart';
import '../empresa/empresa_acesso.dart';
import '../vendas/venda_dialog.dart';
import '../vendas/venda_form.dart';
import '../vendas/venda_model.dart';
import '../vendas/venda_repository.dart';
import 'receber_confirmacao.dart';
import 'receber_form.dart';
import 'receber_model.dart';
import 'receber_repository.dart';

typedef _ListaReceber = ({
  List<VendaRow> rows,
  List<VendaRow> clientes,
  VendaRow? credito,
});
typedef _DetalheReceber = ({
  VendaRow row,
  List<VendaRow> clientes,
  List<VendaRow> formas,
  List<VendaRow> contas,
});

class ReceberScreen extends StatefulWidget {
  const ReceberScreen({
    super.key,
    required this.controller,
    required this.empresa,
    required this.onBack,
    required this.historico,
  });
  final SessionController controller;
  final EmpresaAcesso empresa;
  final VoidCallback onBack;
  final bool historico;

  @override
  State<ReceberScreen> createState() => _ReceberScreenState();
}

class _ReceberScreenState extends State<ReceberScreen> {
  late final ReceberRepository _repo;
  late bool _historico;
  late String _status;
  late Future<_ListaReceber> _lista;
  Future<_DetalheReceber>? _detalhe;
  final _selecionados = <int, VendaRow>{};
  final _codigoCtrl = TextEditingController();
  int? _cliente, _codigo, _id;
  int _pagina = 0;
  String? _erro, _recebimentoIncerto;
  final _acoesIncertas = <int, AcaoReceberPendente>{};
  String? get _revisar => _acoesIncertas[_id]?.chave;
  bool _busy = false;
  bool get _admin => vendaAdmin(widget.empresa.perfil);
  bool get _grava => vendaGrava(widget.empresa.perfil);

  @override
  void initState() {
    super.initState();
    _repo = ReceberRepository(
      widget.controller.client,
      widget.empresa,
      widget.controller.session!.user.id,
    );
    _historico = widget.historico;
    _status = _historico ? 'TODAS' : 'ABERTOS';
    _lista = _carregar();
  }

  @override
  void dispose() {
    _codigoCtrl.dispose();
    super.dispose();
  }

  Future<_ListaReceber> _carregar() async {
    final cliente = _cliente;
    final rows = await _repo.listar(
      historico: _historico,
      pagina: _pagina,
      status: _status,
      cliente: cliente,
      codigo: _codigo,
    );
    final clientes = await _repo.clientes();
    final credito = cliente != null && cliente > 0 && !_historico
        ? await _repo.credito(cliente)
        : null;
    return (rows: rows, clientes: clientes, credito: credito);
  }

  Future<_DetalheReceber> _carregarDetalhe(int id) async {
    final row = await _repo.detalhe(id);
    final clientes = await _repo.clientes();
    final formas = await _repo.formas();
    final contas = await _repo.contas();
    final pendente = _acoesIncertas[id];
    // O detalhe pode ter sido carregado em uma consulta posterior à falha.
    // A chave exata, não apenas o status ESTORNADO, confirma essa operação.
    if (pendente != null && pendente.confirmadaNoDetalhe(row) && mounted) {
      setState(() {
        _acoesIncertas.remove(id);
        if (_id == id) {
          _erro = null;
        }
      });
    }
    return (row: row, clientes: clientes, formas: formas, contas: contas);
  }

  void _recarregarLista({bool limpar = true}) {
    if (limpar) {
      _selecionados.clear();
    }
    _lista = _carregar();
  }

  void _atualizar() {
    if (_busy) {
      return;
    }
    setState(() {
      _erro = null;
      if (_id != null) {
        _detalhe = _carregarDetalhe(_id!);
      } else {
        _recarregarLista();
      }
    });
  }

  void _trocar(bool historico) {
    if (_busy || _revisar != null) {
      return;
    }
    setState(() {
      _historico = historico;
      _status = historico ? 'TODAS' : 'ABERTOS';
      _id = null;
      _detalhe = null;
      _codigo = null;
      _pagina = 0;
      _codigoCtrl.clear();
      _erro = null;
      _recarregarLista();
    });
  }

  void _abrir(int id) {
    setState(() {
      _historico = true;
      _status = 'TODAS';
      _id = id;
      _erro = null;
      _detalhe = _carregarDetalhe(id);
    });
  }

  void _voltar() {
    if (_busy) {
      return;
    }
    if (_id != null) {
      setState(() {
        _id = null;
        _detalhe = null;
        _erro = null;
        _codigo = null;
        _codigoCtrl.clear();
        _pagina = 0;
        _recarregarLista();
      });
    } else {
      widget.onBack();
    }
  }

  String _nome(List<VendaRow> rows, String tipo, Object? id) {
    if (id == null) {
      return 'Sem cliente identificado';
    }
    for (final row in rows) {
      if (row['cd_$tipo'] == id) {
        return row['nm_$tipo'].toString();
      }
    }
    return '#$id';
  }

  void _selecionar(VendaRow row, bool marcado) {
    final id = idVenda(row['cd_conta_receber']);
    setState(() {
      _erro = null;
      if (!marcado) {
        _selecionados.remove(id);
      } else if (_selecionados.length >= 500) {
        _erro = 'Limite de 500 títulos.';
      } else if (_selecionados.isNotEmpty &&
          !mesmoGrupoReceber(_selecionados.values.first, row)) {
        _erro = 'Selecione títulos do mesmo cliente. Vendas sem cliente não podem ser misturadas.';
      } else {
        _selecionados[id] = row;
      }
    });
  }

  Future<void> _receber(List<VendaRow> clientes) async {
    if (_busy ||
        !_grava ||
        _selecionados.isEmpty ||
        _recebimentoIncerto != null) {
      return;
    }
    setState(() {
      _busy = true;
      _erro = null;
    });
    try {
      final titulos = _selecionados.values.toList();
      final formas = (await _repo.formas())
          .where((r) => r['sn_ativo'] == true)
          .toList();
      final contas = (await _repo.contas())
          .where((r) => r['sn_ativo'] == true)
          .toList();
      if (formas.isEmpty || contas.isEmpty) {
        throw const FormatException(
          'Cadastre forma de pagamento e conta financeira ativas.',
        );
      }
      if (!mounted) {
        return;
      }
      final id = await Navigator.push<int>(
        context,
        MaterialPageRoute(
          builder: (_) => ReceberForm(
            repo: _repo,
            titulos: titulos,
            formas: formas,
            contas: contas,
            nomeCliente: _nome(
              clientes,
              'cliente',
              titulos.first['cd_cliente'],
            ),
            onIncerto: (op) {
              if (mounted) setState(() => _recebimentoIncerto = op);
            },
          ),
        ),
      );
      if (!mounted) {
        return;
      }
      if (id != null) {
        _selecionados.clear();
        _recebimentoIncerto = null;
        _abrir(id);
      } else {
        setState(() => _recarregarLista());
      }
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

  Future<void> _consultarIncerto() async {
    final op = _recebimentoIncerto;
    if (_busy || op == null) {
      return;
    }
    setState(() => _busy = true);
    try {
      final id = await _repo.consultar(op);
      if (!mounted) {
        return;
      }
      if (id == null) {
        setState(
          () => _erro = 'Ainda não localizado. Aguarde, atualize e confira o histórico antes de liberar outro recebimento.',
        );
      } else {
        _recebimentoIncerto = null;
        _selecionados.clear();
        _abrir(id);
      }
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

  Future<void> _acao(VendaRow r, {VendaRow? forma}) async {
    if (_busy ||
        !_admin ||
        _revisar != null ||
        _recebimentoIncerto != null ||
        r['tp_status'] == 'ESTORNADO') {
      return;
    }
    setState(() {
      _busy = true;
      _erro = null;
    });
    final data = TextEditingController(text: textoDataCompra(hojeCompra()));
    final motivo = TextEditingController();
    final taxa = TextEditingController(
      text: forma == null
          ? ''
          : decimalTextoCompra(centavosBancoCompra(forma['vl_taxa_prevista'])),
    );
    final op = operacaoCompra();
    var enviada = false;
    try {
      final ok = await mostrarModalVenda<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            forma == null ? 'Estornar recebimento' : 'Confirmar liquidação',
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (forma == null)
                    const Text(
                      'Estorno técnico integral: reabre as baixas do recebimento e reverte as liquidações já lançadas. Não é devolução comercial ou reembolso de produto.',
                    )
                  else
                    Text(
                      'Confirme somente o crédito efetivamente recebido na conta de destino. Bruto: ${brlCompra(forma['vl_recebido'])}.',
                    ),
                  const SizedBox(height: 12),
                  campoVenda(data, 'Data (DD/MM/AAAA)'),
                  if (forma == null)
                    campoVenda(motivo, 'Motivo obrigatório')
                  else
                    campoVenda(taxa, 'Taxa efetiva (R\$)', numero: true),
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
      );
      if (ok != true || !mounted) {
        return;
      }
      final dt = dataCompra(data.text);
      final emissao = DateTime.parse('${r['dt_recebimento']}T00:00:00Z');
      if (dt.isAfter(hojeCompra()) || dt.isBefore(emissao)) {
        throw const FormatException(
          'A data não pode ser futura nem anterior ao recebimento.',
        );
      }
      if (forma == null) {
        final ds = motivo.text.trim();
        if (ds.isEmpty) {
          throw const FormatException('Informe o motivo do estorno.');
        }
        final args = <String, dynamic>{
          'p_recebimento': idVenda(r['cd_recebimento']),
          'p_operacao': op,
          'p_data': isoCompra(dt),
          'p_motivo': ds,
        };
        enviada = true;
        await _repo.estornar(args);
      } else {
        final t = taxaLiquidacaoReceber(
          taxa.text,
          centavosBancoCompra(forma['vl_recebido']),
        );
        final args = <String, dynamic>{
          'p_recebimento_forma': idVenda(forma['cd_recebimento_forma']),
          'p_operacao': op,
          'p_data': isoCompra(dt),
          'p_taxa': valorRpcCompra(t),
        };
        enviada = true;
        await _repo.liquidar(args);
      }
      if (mounted) {
        setState(() => _detalhe = _carregarDetalhe(_id!));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = mensagemVenda(e);
          if (enviada && !rejeicaoReceber(e)) {
            final recebimento = idVenda(r['cd_recebimento']);
            _acoesIncertas[recebimento] = AcaoReceberPendente(
              recebimento: recebimento,
              chave: op,
              forma: forma == null
                  ? null
                  : idVenda(forma['cd_recebimento_forma']),
            );
            _erro = 'Resultado incerto. Atualize o detalhe e confira o histórico e a chave antes de repetir.';
          }
          if (_id != null) {
            _detalhe = _carregarDetalhe(_id!);
          }
        });
      }
    } finally {
      data.dispose();
      motivo.dispose();
      taxa.dispose();
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Widget _credito(VendaRow c) => MessageBox(
    'Saldo devedor: ${brlCompra(c['vl_saldo_devedor'])} • Vencido: ${brlCompra(c['vl_vencido'])}\n'
    'Limite: ${c['vl_limite_credito'] == null ? 'Sem limite definido' : brlCompra(c['vl_limite_credito'])} • Crédito disponível: ${c['vl_credito_disponivel'] == null ? 'Sem limite definido' : brlCompra(c['vl_credito_disponivel'])}'
    '${c['sn_inadimplente'] == true ? '\nCliente com dívida vencida.' : ''}${c['sn_limite_excedido'] == true ? '\nLimite excedido.' : ''}',
  );

  Widget _listaWidget() => FutureBuilder<_ListaReceber>(
    future: _lista,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      if (s.hasError || !s.hasData) {
        return const MessageBox(
          'Não foi possível carregar. Confira a API e use Atualizar.',
          error: true,
        );
      }
      final d = s.data!;
      final status = _historico
          ? const ['TODAS', 'PENDENTE', 'PARCIAL', 'LIQUIDADO', 'ESTORNADO']
          : const [
              'ABERTOS',
              'TODAS',
              'ABERTA',
              'VENCIDA',
              'PARCIAL',
              'SEM_VENCIMENTO',
              'QUITADA',
              'CANCELADA',
              'RENEGOCIADA',
            ];
      final clientes = [
        (-1, 'Todos os clientes'),
        (0, 'Sem cliente identificado'),
        for (final c in d.clientes)
          (idVenda(c['cd_cliente']), c['nm_cliente'].toString()),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Contas a receber'),
                selected: !_historico,
                onSelected: _busy ? null : (_) => _trocar(false),
              ),
              ChoiceChip(
                label: const Text('Recebimentos'),
                selected: _historico,
                onSelected: _busy ? null : (_) => _trocar(true),
              ),
            ],
          ),
          const SizedBox(height: 12),
          listaVenda<int>(
            'Cliente',
            _cliente ?? -1,
            clientes,
            _busy
                ? null
                : (v) {
                    setState(() {
                      _cliente = v == -1 ? null : v;
                      _pagina = 0;
                      _recarregarLista();
                    });
                  },
          ),
          listaVenda<String>(
            'Situação',
            _status,
            [
              for (final v in status)
                (v, v == 'TODAS' ? 'Todas' : statusReceber(v)),
            ],
            _busy
                ? null
                : (v) {
                    if (v == null) {
                      return;
                    }
                    setState(() {
                      _status = v;
                      _pagina = 0;
                      _recarregarLista();
                    });
                  },
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codigoCtrl,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: _historico
                        ? 'Número do recebimento'
                        : 'Número do título',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Consultar número',
                onPressed: _busy
                    ? null
                    : () {
                        try {
                          final raw = _codigoCtrl.text.trim();
                          final codigo = raw.isEmpty
                              ? null
                              : inteiroCompra(raw, max: 9007199254740991);
                          setState(() {
                            _codigo = codigo;
                            _pagina = 0;
                            _erro = null;
                            _recarregarLista();
                          });
                        } catch (e) {
                          setState(() => _erro = mensagemVenda(e));
                        }
                      },
                icon: const Icon(Icons.search),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (d.credito != null) _credito(d.credito!),
          if (!_historico && _grava) ...[
            const SizedBox(height: 12),
            Text(
              '${_selecionados.length} título(s) selecionado(s) • mesma pessoa ou mesma venda sem cliente',
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed:
                      _busy ||
                          _selecionados.isEmpty ||
                          _recebimentoIncerto != null
                      ? null
                      : () => _receber(d.clientes),
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Receber selecionados'),
                ),
                if (_selecionados.isNotEmpty)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(_selecionados.clear),
                    child: const Text('Limpar seleção'),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          if (d.rows.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Nenhum registro encontrado.'),
            ),
          for (final r in d.rows.take(ReceberRepository.tamanhoPagina))
            if (_historico)
              Card(
                child: ListTile(
                  title: Text(
                    'Recebimento #${r['cd_recebimento']} • ${_nome(d.clientes, 'cliente', r['cd_cliente'])}',
                  ),
                  subtitle: Text(
                    '${exibirDataCompra(r['dt_recebimento'])} • ${statusReceber(r['tp_status'])}\nPrincipal: ${brlCompra(r['vl_baixa'])} • Pendente liquidação: ${brlCompra(r['vl_pendente_liquidacao'])}',
                  ),
                  trailing: Text(brlCompra(r['vl_recebido'])),
                  onTap: _busy
                      ? null
                      : () => _abrir(idVenda(r['cd_recebimento'])),
                ),
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_grava)
                        Checkbox(
                          value: _selecionados.containsKey(
                            idVenda(r['cd_conta_receber']),
                          ),
                          onChanged: _busy || !tituloRecebivel(r)
                              ? null
                              : (v) => _selecionar(r, v == true),
                        ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Título #${r['cd_conta_receber']} • ${_nome(d.clientes, 'cliente', r['cd_cliente'])}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(origemReceber(r)),
                            Text(
                              '${r['dt_vencimento'] == null ? 'Sem vencimento' : exibirDataCompra(r['dt_vencimento'])} • ${statusReceber(r['tp_status'])}',
                            ),
                            Text(
                              'Original: ${brlCompra(r['vl_parcela'])} • Principal baixado: ${brlCompra(r['vl_baixado'])}',
                            ),
                            Text(
                              'Valor pago: ${brlCompra(r['vl_recebido'])} • Saldo: ${brlCompra(r['vl_saldo'])}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (centavosBancoCompra(r['vl_abatido_devolucao']) >
                                    0 ||
                                centavosBancoCompra(r['vl_credito_utilizado']) >
                                    0)
                              Text(
                                'Abatimento de devolução: ${brlCompra(r['vl_abatido_devolucao'])} • Crédito aplicado: ${brlCompra(r['vl_credito_utilizado'])}',
                              ),
                            if (idVenda(r['qt_dias_atraso'] ?? 0) > 0)
                              Text(
                                '${r['qt_dias_atraso']} dia(s) de atraso • Juros: ${brlCompra(r['vl_juros_sugerido'])} • Multa: ${brlCompra(r['vl_multa_sugerida'])} (sugestão)',
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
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
                        _recarregarLista(limpar: false);
                      }),
                child: const Text('Anterior'),
              ),
              Text('Página ${_pagina + 1}'),
              TextButton(
                onPressed:
                    _busy || d.rows.length <= ReceberRepository.tamanhoPagina
                    ? null
                    : () => setState(() {
                        _pagina++;
                        _recarregarLista(limpar: false);
                      }),
                child: const Text('Próxima'),
              ),
            ],
          ),
        ],
      );
    },
  );

  Widget _detalheWidget() => FutureBuilder<_DetalheReceber>(
    future: _detalhe,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      if (s.hasError || !s.hasData) {
        return const MessageBox(
          'Não foi possível carregar o recebimento. Use Atualizar.',
          error: true,
        );
      }
      final d = s.data!, r = d.row;
      final estorno = r['estorno'] as VendaRow?;
      final titulos = r['titulos'] as Map<int, VendaRow>;
      final podeAlterar =
          _admin &&
          _revisar == null &&
          _recebimentoIncerto == null &&
          estorno == null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Recebimento #${r['cd_recebimento']}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Text(
            '${_nome(d.clientes, 'cliente', r['cd_cliente'])} • ${exibirDataCompra(r['dt_recebimento'])}',
          ),
          const SizedBox(height: 12),
          MessageBox(
            '${statusReceber(r['tp_status'])}\n${estorno == null ? 'Principal baixado' : 'Principal original estornado'}: ${brlCompra(r['vl_baixa'])} • Acréscimos: ${brlCompra(r['vl_acrescimo'])} • Descontos: ${brlCompra(r['vl_desconto'])}\n${estorno == null ? 'Valor pago pelo cliente' : 'Pagamento original estornado'}: ${brlCompra(r['vl_recebido'])}\nLíquido efetivamente creditado: ${brlCompra(r['vl_liquidado'])}\nTaxas efetivas: ${brlCompra(r['vl_taxas'])} • Pendente liquidação: ${brlCompra(r['vl_pendente_liquidacao'])}',
          ),
          if (estorno != null)
            MessageBox(
              'Estornado em ${exibirDataCompra(estorno['dt_estorno'])}. Motivo: ${estorno['ds_motivo']}',
            ),
          if (r['ds_observacao'] != null) Text(r['ds_observacao'].toString()),
          const SizedBox(height: 12),
          const Text(
            'Títulos originais',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          for (final item in r['itens'] as List<VendaRow>)
            Card(
              child: ListTile(
                title: Text('Título #${item['cd_conta_receber']}'),
                subtitle: Text(
                  '${titulos[idVenda(item['cd_conta_receber'])] == null ? '' : origemReceber(titulos[idVenda(item['cd_conta_receber'])]!)}\nPrincipal: ${brlCompra(item['vl_baixa'])} • Acréscimo: ${brlCompra(item['vl_acrescimo'])} • Desconto: ${brlCompra(item['vl_desconto'])}\nSaldo atual: ${brlCompra(titulos[idVenda(item['cd_conta_receber'])]?['vl_saldo'])}',
                ),
                trailing: Text(brlCompra(item['vl_recebido'])),
              ),
            ),
          const SizedBox(height: 12),
          const Text(
            'Formas e liquidações',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          for (final f in r['formas'] as List<VendaRow>)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${_nome(d.formas, 'forma_pagamento', f['cd_forma_pagamento'])} • ${statusReceber(f['tp_liquidacao'])}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Conta: ${_nome(d.contas, 'conta_financeira', f['cd_conta_financeira'])}\nBruto: ${brlCompra(f['vl_recebido'])} • Taxa prevista: ${brlCompra(f['vl_taxa_prevista'])}\nPrevisão: ${exibirDataCompra(f['dt_prevista'])}',
                    ),
                    if (f['cd_recebimento_liquidacao'] != null)
                      Text(
                        'Liquidação original #${f['cd_recebimento_liquidacao']} • ${exibirDataCompra(f['dt_liquidacao'])}\nTaxa efetiva: ${brlCompra(f['vl_taxa'])} • Líquido: ${brlCompra(f['vl_liquido'])}',
                      ),
                    if (f['cd_operacao_liquidacao'] != null)
                      SelectableText(
                        'Chave da liquidação: ${f['cd_operacao_liquidacao']}',
                      ),
                    if (podeAlterar && f['tp_liquidacao'] == 'PENDENTE')
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton(
                          onPressed: _busy ? null : () => _acao(r, forma: f),
                          child: const Text('Confirmar liquidação'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (_revisar != null) ...[
            MessageBox(
              'Resultado incerto. Chave: $_revisar. Confira o detalhe atualizado e os registros financeiros antes de liberar.',
              error: true,
            ),
            OutlinedButton(
              onPressed: _busy ? null : _atualizar,
              child: const Text('Consultar chave no histórico'),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _acoesIncertas.remove(_id);
                      _erro = null;
                      if (_id != null) {
                        _detalhe = _carregarDetalhe(_id!);
                      }
                    }),
              child: const Text('Conferi histórico e saldos'),
            ),
          ],
          if (podeAlterar)
            OutlinedButton(
              onPressed: _busy ? null : () => _acao(r),
              child: const Text('Estornar recebimento'),
            ),
          SelectableText('Chave do recebimento: ${r['cd_operacao']}'),
          if (estorno != null)
            SelectableText('Chave do estorno: ${estorno['cd_operacao']}'),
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
      title: Text(
        _id != null
            ? 'Detalhe do recebimento'
            : _historico
            ? 'Recebimentos'
            : 'Contas a receber',
      ),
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
                if (_recebimentoIncerto != null) ...[
                  MessageBox(
                    'Recebimento não confirmado. Chave: $_recebimentoIncerto. Não repita a baixa antes de consultar.',
                    error: true,
                  ),
                  OutlinedButton(
                    onPressed: _busy ? null : _consultarIncerto,
                    child: const Text('Consultar chave do recebimento'),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _recebimentoIncerto = null;
                            _erro = null;
                            _recarregarLista();
                          }),
                    child: const Text('Conferi o histórico e não houve baixa'),
                  ),
                ],
                if (_id == null) _listaWidget() else _detalheWidget(),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

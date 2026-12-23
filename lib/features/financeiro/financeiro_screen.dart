import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_theme.dart';
import '../auth/session_controller.dart';
import '../empresa/empresa_acesso.dart';
import '../compras/compra_model.dart';
import '../vendas/venda_repository.dart';
import 'financeiro_model.dart';

class FinanceiroScreen extends StatefulWidget {
  const FinanceiroScreen({
    super.key,
    required this.controller,
    required this.empresa,
    required this.onBack,
  });
  final SessionController controller;
  final EmpresaAcesso empresa;
  final VoidCallback onBack;
  @override
  State<FinanceiroScreen> createState() => _FinanceiroScreenState();
}

class _FinanceiroScreenState extends State<FinanceiroScreen> {
  late final VendaRepository api;
  late Future<List<Map<String, dynamic>>> dados;
  final inicio = TextEditingController(
    text: textoDataCompra(DateTime.utc(hojeCompra().year, hojeCompra().month)),
  );
  final fim = TextEditingController(text: textoDataCompra(hojeCompra()));
  int aba = 0;
  int? conta;
  String? erro;
  List<Map<String, dynamic>> contas = [];
  List<Map<String, dynamic>> categorias = [];
  int consulta = 0;
  int aberturaCentavos = 0;
  bool carregando = true;
  bool get admin => widget.empresa.perfil == Perfil.admin;
  @override
  void initState() {
    super.initState();
    api = VendaRepository(
      widget.controller.client,
      widget.empresa,
      widget.controller.session!.user.id,
    );
    dados = carregar();
  }

  @override
  void dispose() {
    inicio.dispose();
    fim.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> carregar() async {
    final numero = ++consulta;
    final tab = aba;
    final filtroConta = conta;
    final a = tab == 1 || tab == 2 ? dataCompra(inicio.text) : null;
    final b = tab == 1 || tab == 2 ? dataCompra(fim.text) : null;
    api.sessao();
    final lista = await api.todos(
      'vw_conta_financeira_saldo',
      '*',
      'cd_conta_financeira',
    );
    final cats = admin
        ? await api.todos(
            'categoria_despesa',
            'cd_categoria_despesa,nm_categoria_despesa,sn_ativo',
            'cd_categoria_despesa',
          )
        : <Map<String, dynamic>>[];
    if (mounted && numero == consulta) {
      setState(() {
        contas = lista;
        categorias = cats;
        carregando = false;
      });
    }
    if (tab == 0) return lista;
    if (a != null &&
        b != null &&
        (a.isAfter(b) ||
            b.isAfter(hojeCompra()) ||
            b.difference(a).inDays > 365)) {
      throw const FormatException(
        'Período inválido (máximo de 366 dias, sem datas futuras).',
      );
    }
    final tabela = [
      '',
      'vw_caixa_movimento_classificado',
      'vw_fluxo_caixa_diario',
      'vw_agenda_financeira',
    ][tab];
    final campo = tab == 3 ? 'dt_prevista' : 'dt_movimento';
    final abertura = a != null && b != null
        ? centavosFinanceiro(
            await api.client.rpc(
              'fn_saldo_abertura_financeiro',
              params: {
                'p_empresa': widget.empresa.codigo,
                'p_inicio': isoCompra(a),
                'p_fim': isoCompra(b),
                'p_conta': filtroConta,
              },
            ),
          )
        : 0;
    final rows = <Map<String, dynamic>>[];
    for (var offset = 0; ; offset += 100) {
      api.sessao();
      var q = api.client
          .from(tabela)
          .select()
          .eq('cd_empresa', widget.empresa.codigo);
      if (a != null && b != null) {
        q = q.gte(campo, isoCompra(a)).lte(campo, isoCompra(b));
      }
      if (filtroConta != null && tab != 3) {
        q = q.eq('cd_conta_financeira', filtroConta);
      }
      final ordem = q.order(campo, ascending: tab == 3);
      final page =
          await (tab == 1
                  ? ordem.order('cd_caixa_movimento')
                  : tab == 2
                  ? ordem.order('cd_conta_financeira')
                  : ordem.order('tp_origem').order('cd_origem'))
              .range(offset, offset + 99);
      rows.addAll(page);
      if (page.length < 100) break;
    }
    api.sessao();
    if (mounted && numero == consulta) {
      setState(() => aberturaCentavos = abertura);
    }
    return rows;
  }

  void atualizar() => setState(() {
    erro = null;
    carregando = true;
    dados = carregar();
  });
  String nomeConta(Object? id) {
    for (final c in contas) {
      if (c['cd_conta_financeira'].toString() == id.toString()) {
        return c['nm_conta_financeira'].toString();
      }
    }
    return id == null ? 'Conta não definida' : 'Conta $id';
  }

  Future<void> movimento({Map<String, dynamic>? original}) async {
    if (!admin || carregando) {
      return;
    }
    if (original != null && !podeEstornarFinanceiro(original)) {
      return;
    }
    final salvo = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _MovimentoDialog(
        api: api,
        contas: contas,
        categorias: categorias,
        original: original,
        nomeConta: nomeConta,
      ),
    );
    if (mounted && salvo == true) {
      atualizar();
    }
  }

  Future<void> editarConta([Map<String, dynamic>? registro]) async {
    if (!admin || carregando) {
      return;
    }
    final salvo = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ContaDialog(api: api, registro: registro),
    );
    if (mounted && salvo == true) {
      atualizar();
    }
  }

  Widget valorColorido(Object? valor) {
    final n = num.tryParse(valor.toString()) ?? 0;
    final esquema = Theme.of(context).colorScheme;
    return Text(
      brlCompra(valor),
      style: TextStyle(
        fontWeight: FontWeight.w700,
        color: n < 0
            ? esquema.error
            : n > 0
            ? Colors.green.shade700
            : null,
      ),
    );
  }

  Widget resumo(String titulo, List<(String, num)> valores, {String? nota}) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              Wrap(
                spacing: 24,
                runSpacing: 12,
                children: [
                  for (final item in valores)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Text(item.$1), valorColorido(item.$2)],
                    ),
                ],
              ),
              if (nota != null) ...[const SizedBox(height: 8), Text(nota)],
            ],
          ),
        ),
      );

  Widget resumoTotais(String titulo, TotaisFinanceiros t, {String? nota}) =>
      resumo(titulo, [
        ('Entradas', t.entradas / 100),
        ('Saídas', -t.saidas / 100),
        ('Variação líquida', t.liquido / 100),
      ], nota: nota);

  String partePrevista(Map<String, dynamic> row) =>
      (row['nm_cliente'] ??
              row['nm_fornecedor'] ??
              (row['cd_cliente'] != null
                  ? 'Cliente #${row['cd_cliente']}'
                  : row['cd_fornecedor'] != null
                  ? 'Fornecedor #${row['cd_fornecedor']}'
                  : 'Sem identificação'))
          .toString();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: widget.onBack,
      ),
      title: const Text('Gestão financeira'),
      actions: [
        IconButton(onPressed: atualizar, icon: const Icon(Icons.refresh)),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < 4; i++)
                  ChoiceChip(
                    label: Text(
                      ['Contas', 'Extrato', 'Realizado', 'Previsto'][i],
                    ),
                    selected: aba == i,
                    onSelected: (_) {
                      aba = i;
                      atualizar();
                    },
                  ),
                if (admin)
                  FilledButton(
                    onPressed:
                        carregando || !contas.any((c) => c['sn_ativo'] == true)
                        ? null
                        : () => movimento(),
                    child: const Text('Novo movimento'),
                  ),
                if (admin && aba == 0)
                  OutlinedButton(
                    onPressed: carregando ? null : () => editarConta(),
                    child: const Text('Nova conta'),
                  ),
              ],
            ),
          ),
          if (aba == 1 || aba == 2)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: 130,
                    child: TextField(
                      controller: inicio,
                      decoration: const InputDecoration(labelText: 'Início'),
                    ),
                  ),
                  SizedBox(
                    width: 130,
                    child: TextField(
                      controller: fim,
                      decoration: const InputDecoration(labelText: 'Fim'),
                    ),
                  ),
                  SizedBox(
                    width: 240,
                    child: DropdownButton<int>(
                      isExpanded: true,
                      value: conta ?? 0,
                      items: [
                        const DropdownMenuItem(
                          value: 0,
                          child: Text('Todas as contas'),
                        ),
                        for (final c in contas)
                          DropdownMenuItem(
                            value: int.parse(
                              c['cd_conta_financeira'].toString(),
                            ),
                            child: Text(
                              c['nm_conta_financeira'].toString(),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) =>
                          setState(() => conta = v == 0 ? null : v),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: atualizar,
                    child: const Text('Filtrar'),
                  ),
                ],
              ),
            ),
          if (aba == 3)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Posição atual de pendências, incluindo atrasados e créditos sem data. Não representa saldo disponível.',
              ),
            ),
          if (erro != null) MessageBox(erro!, error: true),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: dados,
              builder: (context, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (s.hasError) {
                  return MessageBox(
                    s.error is FormatException
                        ? (s.error as FormatException).message
                        : 'Não foi possível consultar o financeiro.',
                    error: true,
                  );
                }
                final rows = s.data ?? [];
                final grupos = <String, List<Map<String, dynamic>>>{};
                if (aba == 3) {
                  for (final r in rows) {
                    grupos
                        .putIfAbsent(mesFinanceiro(r['dt_prevista']), () => [])
                        .add(r);
                  }
                }
                final itens = <Widget>[];
                if (aba == 0) {
                  final saldo = rows.fold<int>(
                    0,
                    (v, r) => v + centavosFinanceiro(r['vl_saldo']),
                  );
                  final ativo = rows
                      .where((r) => r['sn_ativo'] == true)
                      .fold<int>(
                        0,
                        (v, r) => v + centavosFinanceiro(r['vl_saldo']),
                      );
                  itens.add(
                    resumo('Posição atual', [
                      ('Saldo consolidado', saldo / 100),
                      ('Contas ativas', ativo / 100),
                    ], nota: 'O consolidado inclui contas inativas com saldo.'),
                  );
                } else if (aba == 1 || aba == 2) {
                  final t = aba == 1
                      ? TotaisFinanceiros.deMovimentos(rows, 'vl_movimento')
                      : TotaisFinanceiros.deFluxo(rows);
                  itens.add(
                    resumo(
                      'Resumo do período',
                      [
                        ('Saldo de abertura', aberturaCentavos / 100),
                        ('Entradas', t.entradas / 100),
                        ('Saídas', -t.saidas / 100),
                        ('Variação líquida', t.liquido / 100),
                        (
                          'Saldo de fechamento',
                          (aberturaCentavos + t.liquido) / 100,
                        ),
                      ],
                      nota: 'Inclui estornos, saldo inicial e transferências.',
                    ),
                  );
                } else {
                  itens.add(
                    resumoTotais(
                      'Pendências atuais',
                      TotaisFinanceiros.deMovimentos(rows, 'vl_previsto'),
                      nota: 'Valores previstos, não representam saldo disponível.',
                    ),
                  );
                }
                if (rows.isEmpty) {
                  itens.add(
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Nenhum registro encontrado.'),
                    ),
                  );
                }
                final meses = <String>{};
                for (final r in rows) {
                  final tipo = r['tp_movimento'];
                  final estornado = r['sn_estornado'] == true;
                  final podeEstornar =
                      aba == 1 && admin && podeEstornarFinanceiro(r);
                  if (aba == 3) {
                    final mes = mesFinanceiro(r['dt_prevista']);
                    if (meses.add(mes)) {
                      itens.add(
                        resumoTotais(
                          mes,
                          TotaisFinanceiros.deMovimentos(
                            grupos[mes]!,
                            'vl_previsto',
                          ),
                        ),
                      );
                    }
                  }
                  itens.add(
                    Card(
                      child: ListTile(
                        title: Text(
                          aba == 0
                              ? r['nm_conta_financeira'].toString()
                              : aba == 1
                              ? '${rotuloFinanceiro(tipo)}${estornado ? ' — ESTORNADO' : ''}'
                              : aba == 2
                              ? exibirDataCompra(r['dt_movimento'])
                              : partePrevista(r),
                        ),
                        subtitle: Text(
                          aba == 0
                              ? '${r['tp_conta']} • ${r['sn_ativo'] == true ? 'Ativa' : 'Inativa'}'
                              : aba == 1
                              ? '#${r['cd_caixa_movimento']} • ${exibirDataCompra(r['dt_movimento'])} • ${nomeConta(r['cd_conta_financeira'])}\n${r['ds_movimento'] ?? ''}${podeEstornar ? '\nToque para estornar' : ''}'
                              : aba == 2
                              ? '${nomeConta(r['cd_conta_financeira'])}\nEntradas: ${brlCompra(r['vl_entradas_brutas'])} • Saídas: ${brlCompra(r['vl_saidas_brutas'])}'
                              : '${rotuloFinanceiro(r['tp_origem'])} • ${exibirDataCompra(r['dt_prevista'])} • ${rotuloFinanceiro(r['tp_prazo'])} • Origem #${r['cd_origem']}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            valorColorido(
                              r[[
                                'vl_saldo',
                                'vl_movimento',
                                'vl_variacao_caixa',
                                'vl_previsto',
                              ][aba]],
                            ),
                            if (aba == 0 && admin)
                              const Padding(
                                padding: EdgeInsets.only(left: 8),
                                child: Icon(Icons.edit_outlined),
                              ),
                          ],
                        ),
                        onTap: aba == 0 && admin
                            ? () => editarConta(r)
                            : podeEstornar
                            ? () => movimento(original: r)
                            : null,
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: itens.length,
                  itemBuilder: (_, i) => itens[i],
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class _MovimentoDialog extends StatefulWidget {
  const _MovimentoDialog({
    required this.api,
    required this.contas,
    this.original,
    required this.categorias,
    required this.nomeConta,
  });
  final VendaRepository api;
  final List<Map<String, dynamic>> contas;
  final Map<String, dynamic>? original;
  final List<Map<String, dynamic>> categorias;
  final String Function(Object?) nomeConta;
  String? get origem => original?['cd_operacao']?.toString();
  @override
  State<_MovimentoDialog> createState() => _MovimentoDialogState();
}

class _MovimentoDialogState extends State<_MovimentoDialog> {
  final valor = TextEditingController(),
      descricao = TextEditingController(),
      data = TextEditingController(text: textoDataCompra(hojeCompra()));
  final operacao = operacaoCompra();
  String tipo = 'RECEITA_AVULSA';
  int? conta, destino, categoria;
  bool busy = false, bloqueado = false;
  String? erro;
  @override
  void initState() {
    super.initState();
    final ativas = widget.contas.where((c) => c['sn_ativo'] == true).toList();
    if (ativas.length == 1) {
      conta = int.parse(ativas.single['cd_conta_financeira'].toString());
    }
  }

  @override
  void dispose() {
    valor.dispose();
    descricao.dispose();
    data.dispose();
    super.dispose();
  }

  Future<void> salvar() async {
    if (busy || bloqueado) return;
    Map<String, dynamic> params;
    try {
      widget.api.sessao(grava: true, admin: true);
      final dt = dataCompra(data.text);
      if (dt.isAfter(hojeCompra())) {
        throw const FormatException('A data não pode ser futura.');
      }
      if (descricao.text.trim().isEmpty) {
        throw const FormatException('Informe a descrição ou motivo.');
      }
      params = {
        'p_empresa': widget.api.empresa.codigo,
        'p_operacao': operacao,
        'p_data': isoCompra(dt),
      };
      if (widget.origem != null) {
        params.addAll({
          'p_operacao_origem': widget.origem,
          'p_motivo': descricao.text.trim(),
        });
      } else {
        if (conta == null) {
          throw const FormatException('Selecione a conta financeira.');
        }
        if (tipo == 'TRANSFERENCIA' && (destino == null || destino == conta)) {
          throw const FormatException(
            'Selecione uma conta de destino diferente da origem.',
          );
        }
        params.addAll({
          'p_conta': conta,
          'p_tipo': tipo,
          'p_valor': valorFinanceiro(valor.text, tipo) / 100,
          'p_descricao': descricao.text.trim(),
          'p_conta_destino': tipo == 'TRANSFERENCIA' ? destino : null,
          'p_categoria': tipo == 'DESPESA_AVULSA' ? categoria : null,
        });
      }
    } catch (e) {
      setState(
        () => erro = e is FormatException
            ? e.message
            : 'Não foi possível validar o movimento.',
      );
      return;
    }
    setState(() {
      busy = true;
      erro = null;
    });
    try {
      await widget.api.client.rpc(
        widget.origem == null
            ? 'fn_registrar_movimento_caixa'
            : 'fn_estornar_operacao_caixa',
        params: params,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on PostgrestException catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          if (e.code == '23514' &&
              e.message.toLowerCase().contains('ja estornado')) {
            bloqueado = true;
            erro =
                'Este lançamento já foi estornado. Feche e atualize o extrato.';
          } else if (e.code == '42501') {
            bloqueado = true;
            erro = 'Acesso negado para esta operação.';
          } else if (e.code == '23514' ||
              e.code == '23503' ||
              e.code == '22003') {
            erro = e.message;
          } else if (e.code == '23505') {
            bloqueado = true;
            erro = 'Operação duplicada ou saldo inicial já registrado. Confira o extrato.';
          } else {
            bloqueado = true;
            erro =
                'Resultado não confirmado. Confira o extrato. Operação: $operacao';
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          bloqueado = true;
          erro =
              'Resultado não confirmado. Confira o extrato antes de tentar novamente. Operação: $operacao';
        });
      }
    }
  }

  Widget seletor(String label, int? value, void Function(int?) change) =>
      InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            isExpanded: true,
            hint: const Text('Selecione a conta'),
            value: value,
            items: [
              for (final c in widget.contas.where((c) => c['sn_ativo'] == true))
                DropdownMenuItem(
                  value: int.parse(c['cd_conta_financeira'].toString()),
                  child: Text(c['nm_conta_financeira'].toString()),
                ),
            ],
            onChanged: busy || bloqueado ? null : change,
          ),
        ),
      );
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy && !bloqueado,
    child: AlertDialog(
      title: Text(
        widget.origem == null ? 'Novo movimento' : 'Confirmar estorno integral',
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.origem == null) ...[
                DropdownButton<String>(
                  isExpanded: true,
                  value: tipo,
                  items: [
                    for (final t in [
                      'RECEITA_AVULSA',
                      'DESPESA_AVULSA',
                      'TRANSFERENCIA',
                      'SALDO_INICIAL',
                    ])
                      DropdownMenuItem(
                        value: t,
                        child: Text(rotuloFinanceiro(t)),
                      ),
                  ],
                  onChanged: busy || bloqueado
                      ? null
                      : (v) => setState(() {
                          tipo = v!;
                          destino = null;
                          categoria = null;
                          erro = null;
                        }),
                ),
                const SizedBox(height: 16),
                seletor(
                  tipo == 'RECEITA_AVULSA' || tipo == 'SALDO_INICIAL'
                      ? 'Conta de destino'
                      : 'Conta de origem',
                  conta,
                  (v) => setState(() {
                    conta = v;
                    erro = null;
                  }),
                ),
                if (tipo == 'TRANSFERENCIA') ...[
                  const SizedBox(height: 16),
                  seletor(
                    'Conta de destino',
                    destino,
                    (v) => setState(() {
                      destino = v;
                      erro = null;
                    }),
                  ),
                ],
                if (tipo == 'DESPESA_AVULSA') ...[
                  const SizedBox(height: 16),
                  InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Categoria (opcional)',
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        isExpanded: true,
                        value: categoria ?? 0,
                        items: [
                          const DropdownMenuItem(
                            value: 0,
                            child: Text('Sem categoria'),
                          ),
                          for (final c in widget.categorias.where(
                            (c) => c['sn_ativo'] == true,
                          ))
                            DropdownMenuItem(
                              value: int.parse(
                                c['cd_categoria_despesa'].toString(),
                              ),
                              child: Text(c['nm_categoria_despesa'].toString()),
                            ),
                        ],
                        onChanged: busy || bloqueado
                            ? null
                            : (v) =>
                                  setState(() => categoria = v == 0 ? null : v),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: valor,
                  enabled: !busy && !bloqueado,
                  decoration: const InputDecoration(labelText: 'Valor (R\$)'),
                ),
              ] else
                Text(
                  'Movimento #${widget.original!['cd_caixa_movimento']} — ${rotuloFinanceiro(widget.original!['tp_movimento'])}\n'
                  '${widget.nomeConta(widget.original!['cd_conta_financeira'])} • ${brlCompra(widget.original!['vl_movimento'])}\n'
                  '${widget.original!['tp_movimento'] == 'TRANSFERENCIA' ? 'O estorno abrange origem e destino.' : 'O lançamento original será preservado.'}',
                ),
              const SizedBox(height: 16),
              TextField(
                controller: data,
                enabled: !busy && !bloqueado,
                decoration: const InputDecoration(
                  labelText: 'Data (DD/MM/AAAA)',
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descricao,
                enabled: !busy && !bloqueado,
                decoration: const InputDecoration(
                  labelText: 'Descrição / motivo',
                ),
              ),
              if (erro != null) ...[
                const SizedBox(height: 16),
                MessageBox(erro!, error: true),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(bloqueado),
          child: const Text('Fechar'),
        ),
        FilledButton(
          onPressed: busy || bloqueado ? null : salvar,
          child: Text(busy ? 'Aguarde...' : 'Confirmar'),
        ),
      ],
    ),
  );
}

class _ContaDialog extends StatefulWidget {
  const _ContaDialog({required this.api, this.registro});
  final VendaRepository api;
  final Map<String, dynamic>? registro;
  @override
  State<_ContaDialog> createState() => _ContaDialogState();
}

class _ContaDialogState extends State<_ContaDialog> {
  late final TextEditingController nome;
  late String tipo;
  late bool ativa;
  bool busy = false;
  bool incerto = false;
  String? erro;

  @override
  void initState() {
    super.initState();
    nome = TextEditingController(
      text: widget.registro?['nm_conta_financeira']?.toString() ?? '',
    );
    tipo = widget.registro?['tp_conta']?.toString() ?? 'BANCO';
    ativa = widget.registro?['sn_ativo'] != false;
  }

  @override
  void dispose() {
    nome.dispose();
    super.dispose();
  }

  Future<void> salvar() async {
    if (busy || incerto) {
      return;
    }
    if (nome.text.trim().isEmpty) {
      setState(() => erro = 'Informe o nome da conta.');
      return;
    }
    setState(() {
      busy = true;
      erro = null;
    });
    try {
      widget.api.sessao(grava: true, admin: true);
      final valores = <String, dynamic>{
        'nm_conta_financeira': nome.text.trim(),
        'tp_conta': tipo,
        'sn_ativo': ativa,
      };
      final tabela = widget.api.client.from('conta_financeira');
      if (widget.registro == null) {
        await tabela
            .insert({...valores, 'cd_empresa': widget.api.empresa.codigo})
            .select('cd_conta_financeira')
            .single();
      } else {
        await tabela
            .update(valores)
            .eq('cd_empresa', widget.api.empresa.codigo)
            .eq('cd_conta_financeira', widget.registro!['cd_conta_financeira'])
            .select('cd_conta_financeira')
            .single();
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        erro = switch (e.code) {
          '23505' => 'Já existe uma conta com esse nome.',
          '42501' => 'Acesso negado.',
          '23514' => 'Dados da conta inválidos.',
          _ => 'Não foi possível confirmar o cadastro. Feche e atualize antes de tentar novamente.',
        };
        incerto = !['23505', '42501', '23514'].contains(e.code);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        busy = false;
        incerto = true;
        erro = 'Não foi possível confirmar o cadastro. Feche e atualize antes de tentar novamente.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy && !incerto,
    child: AlertDialog(
      title: Text(
        widget.registro == null
            ? 'Nova conta financeira'
            : 'Editar conta financeira',
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nome,
                enabled: !busy && !incerto,
                decoration: const InputDecoration(labelText: 'Nome da conta'),
              ),
              const SizedBox(height: 16),
              InputDecorator(
                decoration: const InputDecoration(labelText: 'Tipo'),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: tipo,
                    items: const [
                      DropdownMenuItem(value: 'BANCO', child: Text('Banco')),
                      DropdownMenuItem(
                        value: 'DINHEIRO',
                        child: Text('Dinheiro'),
                      ),
                      DropdownMenuItem(
                        value: 'CARTEIRA',
                        child: Text('Carteira'),
                      ),
                      DropdownMenuItem(value: 'OUTRA', child: Text('Outra')),
                    ],
                    onChanged: busy || incerto
                        ? null
                        : (v) => setState(() => tipo = v!),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                title: const Text('Conta ativa'),
                value: ativa,
                onChanged: busy || incerto
                    ? null
                    : (v) => setState(() => ativa = v),
              ),
              if (!ativa)
                const Text(
                  'Inativar impede novos lançamentos e pode impedir liquidações pendentes. Confira as pendências. O saldo e o histórico permanecem.',
                ),
              if (erro != null) ...[
                const SizedBox(height: 12),
                MessageBox(erro!, error: true),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(incerto),
          child: const Text('Fechar'),
        ),
        FilledButton(
          onPressed: busy || incerto ? null : salvar,
          child: Text(busy ? 'Aguarde...' : 'Salvar'),
        ),
      ],
    ),
  );
}

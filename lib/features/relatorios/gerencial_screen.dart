import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_theme.dart';
import '../auth/session_controller.dart';
import '../compras/compra_model.dart';
import '../empresa/empresa_acesso.dart';
import 'gerencial_model.dart';
import 'gerencial_repository.dart';

class GerencialScreen extends StatefulWidget {
  const GerencialScreen({
    super.key,
    required this.controller,
    required this.empresa,
    required this.onBack,
  });

  final SessionController controller;
  final EmpresaAcesso empresa;
  final VoidCallback onBack;

  @override
  State<GerencialScreen> createState() => _GerencialScreenState();
}

class _GerencialScreenState extends State<GerencialScreen> {
  final _inicio = TextEditingController();
  final _fim = TextEditingController();
  late final GerencialRepository _api;
  late PeriodoGerencial _periodo;
  Future<DashboardGerencial>? _consulta;
  String? _erroFiltro;

  @override
  void initState() {
    super.initState();
    _api = GerencialRepository(
      widget.controller,
      widget.empresa,
      widget.controller.session?.user.id ?? '',
    );
    _periodo = PeriodoGerencial.mesAtual(hojeCompra());
    _preencher(_periodo);
    if (podeConsultarGerencial(widget.empresa.perfil)) {
      _consulta = _api.consultar(_periodo);
    }
  }

  @override
  void dispose() {
    _inicio.dispose();
    _fim.dispose();
    super.dispose();
  }

  void _preencher(PeriodoGerencial periodo) {
    _inicio.text = textoDataCompra(periodo.inicio);
    _fim.text = textoDataCompra(periodo.fim);
  }

  void _consultar(PeriodoGerencial periodo) {
    setState(() {
      _erroFiltro = null;
      _periodo = periodo;
      _consulta = _api.consultar(periodo);
    });
  }

  void _aplicar() {
    try {
      _consultar(PeriodoGerencial.validar(_inicio.text, _fim.text));
    } on FormatException catch (e) {
      setState(() => _erroFiltro = e.message);
    }
  }

  void _atalho(PeriodoGerencial periodo) {
    _preencher(periodo);
    _consultar(periodo);
  }

  Widget _campoData(String rotulo, TextEditingController controller) =>
      SizedBox(
        width: 148,
        child: TextField(
          controller: controller,
          keyboardType: TextInputType.datetime,
          decoration: InputDecoration(
            labelText: rotulo,
            hintText: 'DD/MM/AAAA',
          ),
          onSubmitted: (_) => _aplicar(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final permitido = podeConsultarGerencial(widget.empresa.perfil);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Voltar',
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
        ),
        title: const Text('Relatórios gerenciais'),
        actions: [
          if (permitido)
            IconButton(
              tooltip: 'Atualizar período consultado',
              onPressed: () => _consultar(_periodo),
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: SafeArea(
        child: !permitido
            ? const Center(
                child: Text('Perfil sem acesso aos relatórios gerenciais.'),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          widget.empresa.nome,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 12),
                        _Painel(
                          titulo: 'Período do relatório',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  OutlinedButton(
                                    onPressed: () => _atalho(
                                      PeriodoGerencial.mesAtual(hojeCompra()),
                                    ),
                                    child: const Text('Este mês'),
                                  ),
                                  OutlinedButton(
                                    onPressed: () => _atalho(
                                      PeriodoGerencial.mesAnterior(
                                        hojeCompra(),
                                      ),
                                    ),
                                    child: const Text('Mês anterior'),
                                  ),
                                  OutlinedButton(
                                    onPressed: () => _atalho(
                                      PeriodoGerencial.anoAtual(hojeCompra()),
                                    ),
                                    child: const Text('Este ano'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _campoData('Início', _inicio),
                                  _campoData('Fim', _fim),
                                  FilledButton.icon(
                                    onPressed: _aplicar,
                                    icon: const Icon(Icons.filter_alt_outlined),
                                    label: const Text('Aplicar'),
                                  ),
                                ],
                              ),
                              if (_erroFiltro != null) ...[
                                const SizedBox(height: 12),
                                MessageBox(_erroFiltro!, error: true),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        FutureBuilder<DashboardGerencial>(
                          future: _consulta,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState !=
                                ConnectionState.done) {
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 24),
                                child: LinearProgressIndicator(),
                              );
                            }
                            if (snapshot.hasError || !snapshot.hasData) {
                              final erro = snapshot.error;
                              final mensagem =
                                  erro is PostgrestException &&
                                      erro.code == '42501'
                                  ? 'Acesso ao relatório negado. Confira seu perfil.'
                                  : 'Não foi possível carregar o relatório. Confira a conexão e tente atualizar.';
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  MessageBox(mensagem, error: true),
                                  TextButton.icon(
                                    onPressed: () => _consultar(_periodo),
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Tentar novamente'),
                                  ),
                                ],
                              );
                            }
                            return PainelGerencial(dados: snapshot.data!);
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

String _brl(num? valor) => brlCompra(valor == 0 ? 0 : valor);

String _percentual(num? valor) =>
    valor == null ? '—' : '${valor.toStringAsFixed(2).replaceAll('.', ',')}%';

String _quantidade(num valor) => valor == valor.truncateToDouble()
    ? valor.toStringAsFixed(0)
    : valor.toString();

class _Painel extends StatelessWidget {
  const _Painel({required this.titulo, required this.child, this.nota});
  final String titulo;
  final Widget child;
  final String? nota;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(titulo, style: Theme.of(context).textTheme.titleLarge),
          if (nota != null) ...[
            const SizedBox(height: 4),
            Text(nota!, style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 16),
          child,
        ],
      ),
    ),
  );
}

class _Indicador extends StatelessWidget {
  const _Indicador(
    this.rotulo,
    this.valor, {
    this.nota,
    this.destaque = false,
    this.alerta = false,
  });
  final String rotulo, valor;
  final String? nota;
  final bool destaque, alerta;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      key: ValueKey('indicador-$rotulo'),
      color: destaque
          ? (alerta ? cores.errorContainer : cores.primaryContainer)
          : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rotulo, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 8),
            Text(
              valor,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: destaque
                    ? (alerta
                          ? cores.onErrorContainer
                          : cores.onPrimaryContainer)
                    : (alerta ? cores.error : null),
              ),
            ),
            if (nota != null) ...[
              const SizedBox(height: 4),
              Text(nota!, style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

class _Grade extends StatelessWidget {
  const _Grade({
    required this.children,
    this.colunas = 2,
    this.larguraMinima = 260,
  });
  final List<Widget> children;
  final int colunas;
  final double larguraMinima;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final n = ((constraints.maxWidth + 12) / (larguraMinima + 12))
          .floor()
          .clamp(1, colunas)
          .toInt();
      final largura = (constraints.maxWidth - (n - 1) * 12) / n;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final child in children) SizedBox(width: largura, child: child),
        ],
      );
    },
  );
}

Widget _linha(String rotulo, String valor, {bool destaque = false}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 7),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: Text(rotulo)),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          valor,
          textAlign: TextAlign.end,
          style: TextStyle(
            fontWeight: destaque ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    ],
  ),
);

Widget _linhas(List<(String, num)> linhas) => Column(
  children: [for (final item in linhas) _linha(item.$1, _brl(item.$2))],
);

// Gráfico de barras divergentes (zero central), com valores textuais.
// Usa a mesma escala para todos os valores e preserva devoluções/estornos.
class _Barras extends StatelessWidget {
  const _Barras(this.valores);
  final List<(String, num)> valores;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final maximo = valores.fold<num>(
      0,
      (maior, item) => item.$2.abs() > maior ? item.$2.abs() : maior,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in valores) ...[
          _linha(item.$1, _brl(item.$2), destaque: true),
          ExcludeSemantics(
            child: SizedBox(
              height: 12,
              child: Row(
                children: [
                  Expanded(
                    child: ColoredBox(
                      color: cores.surfaceContainerHighest,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FractionallySizedBox(
                          widthFactor: item.$2 < 0 && maximo > 0
                              ? item.$2.abs() / maximo
                              : 0,
                          heightFactor: 1,
                          child: ColoredBox(color: cores.error),
                        ),
                      ),
                    ),
                  ),
                  Container(width: 1, color: cores.outline),
                  Expanded(
                    child: ColoredBox(
                      color: cores.surfaceContainerHighest,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: item.$2 > 0 && maximo > 0
                              ? item.$2 / maximo
                              : 0,
                          heightFactor: 1,
                          child: const ColoredBox(color: brandColor),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        const SizedBox(height: 6),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text('Negativo'), Text('0'), Text('Positivo')],
        ),
      ],
    );
  }
}

class _Ranking extends StatelessWidget {
  const _Ranking(this.itens);
  final List<RankingGerencial> itens;

  @override
  Widget build(BuildContext context) {
    if (itens.isEmpty) {
      return const Text('Sem registros no período.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < itens.length; i++) ...[
          _linha(
            '${i + 1}. ${itens[i].nome}',
            _brl(itens[i].receita),
            destaque: true,
          ),
          if (itens[i].quantidade != null)
            Text(
              '${_quantidade(itens[i].quantidade!)} un. líquidas',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (i < itens.length - 1) const Divider(),
        ],
      ],
    );
  }
}

class PainelGerencial extends StatelessWidget {
  const PainelGerencial({super.key, required this.dados});
  final DashboardGerencial dados;

  @override
  Widget build(BuildContext context) {
    final r = dados.resultado;
    final c = dados.caixa;
    final f = dados.financeiro;
    final v = dados.vendas;
    final d = dados.desempenho;
    final p = dados.posicao;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Resultado do período',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Text(dados.periodo.rotulo),
        const SizedBox(height: 12),
        _Grade(
          colunas: 4,
          larguraMinima: 220,
          children: [
            _Indicador(
              'Receita líquida de produtos',
              _brl(r['vl_receita_produtos']),
            ),
            _Indicador('Custo dos produtos', _brl(r['vl_custo_produtos'])),
            _Indicador(
              'Lucro bruto',
              _brl(r['vl_lucro_bruto']),
              nota: 'Margem bruta: ${_percentual(dados.margem)}',
              alerta: r['vl_lucro_bruto']! < 0,
            ),
            _Indicador(
              'Resultado gerencial',
              _brl(r['vl_resultado_gerencial']),
              destaque: r['vl_resultado_gerencial']! != 0,
              alerta: r['vl_resultado_gerencial']! < 0,
            ),
          ],
        ),
        const SizedBox(height: 12),
        _Grade(
          larguraMinima: 340,
          children: [
            _Painel(
              titulo: 'Composição do resultado',
              nota: 'Mercadorias por entrega e devolução; demais ajustes na data do evento. Não é DRE contábil nem saldo de caixa.',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Barras(dados.composicaoResultado),
                  const Divider(),
                  _linha(
                    'Receitas avulsas não classificadas',
                    _brl(r['vl_receitas_avulsas_nao_classificadas']),
                  ),
                  const Text(
                    'Receitas avulsas ficam fora do resultado gerencial.',
                  ),
                ],
              ),
            ),
            _Painel(
              titulo: 'Movimentação de caixa',
              nota: 'No período selecionado, para todas as contas. Inclui transferências, saldos iniciais e estornos.',
              child: Column(
                children: [
                  _linha('Saldo de abertura', _brl(c['vl_saldo_abertura'])),
                  _linha('Entradas brutas', _brl(c['vl_entradas_brutas'])),
                  _linha('Saídas brutas', _brl(c['vl_saidas_brutas'])),
                  _linha(
                    'Variação líquida',
                    _brl(c['vl_variacao_caixa']),
                    destaque: true,
                  ),
                  _linha(
                    'Saldo de fechamento',
                    _brl(c['vl_saldo_fechamento']),
                    destaque: true,
                  ),
                  const Divider(),
                  _linhas([
                    ('Saldo inicial lançado', c['vl_saldo_inicial_lancado']!),
                    (
                      'Recebimentos líquidos de clientes',
                      c['vl_recebimentos_liquidos']!,
                    ),
                    (
                      'Pagamentos a fornecedores',
                      -c['vl_pagamentos_fornecedor']!,
                    ),
                    ('Reembolsos a clientes', -c['vl_reembolsos']!),
                    ('Receitas avulsas', c['vl_receitas_avulsas']!),
                    ('Despesas avulsas', -c['vl_despesas_avulsas']!),
                    (
                      'Transferências líquidas',
                      c['vl_transferencias_liquidas']!,
                    ),
                  ]),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _Painel(
          titulo: 'Vendas e entregas no período',
          nota: 'Vendas registradas não equivalem a receita entregue. Cancelamentos e devoluções são eventos do período.',
          child: _Grade(
            larguraMinima: 260,
            children: [
              Column(
                children: [
                  _linha(
                    'Vendas registradas',
                    _quantidade(v['qt_vendas_registradas']!),
                  ),
                  _linha('Valor registrado', _brl(v['vl_vendas_registradas'])),
                  _linha(
                    'Vendas canceladas',
                    _quantidade(v['qt_vendas_canceladas']!),
                  ),
                  _linha('Valor cancelado', _brl(v['vl_vendas_canceladas'])),
                ],
              ),
              Column(
                children: [
                  _linha('Unidades entregues', _quantidade(d['qt_entregue']!)),
                  _linha(
                    'Unidades devolvidas',
                    _quantidade(d['qt_devolvida']!),
                  ),
                  _linha('Unidades líquidas', _quantidade(d['qt_liquida']!)),
                  _linha(
                    'Mercadorias entregues',
                    _brl(d['vl_mercadorias_entregues']),
                  ),
                  _linha(
                    'Mercadorias devolvidas',
                    _brl(d['vl_mercadorias_devolvidas']),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Grade(
          larguraMinima: 340,
          children: [
            _Painel(
              titulo: 'Top 5 produtos',
              nota: 'Por receita líquida das entregas, descontadas as devoluções.',
              child: _Ranking(dados.produtos),
            ),
            _Painel(
              titulo: 'Top 5 clientes',
              nota: 'Por receita líquida das entregas. Vendas sem cliente não entram neste ranking.',
              child: _Ranking(dados.clientes),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _Painel(
          titulo: 'Despesas avulsas por categoria',
          nota: 'Despesas e estornos no período. Valor líquido negativo indica estornos superiores às despesas.',
          child: dados.categorias.isEmpty
              ? const Text('Nenhuma despesa avulsa no período.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Barras([
                      for (final item in dados.categorias)
                        (item.nome, item.liquida),
                    ]),
                    const Divider(),
                    for (final item in dados.categorias) ...[
                      Text(
                        item.nome,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      _linhas([
                        ('Despesas', item.despesas),
                        ('Estornos', item.estornos),
                        ('Despesa líquida', item.liquida),
                      ]),
                      const Divider(),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: 24),
        Text('Posição atual', style: Theme.of(context).textTheme.titleLarge),
        Text(
          'Em ${textoDataCompra(dados.dataPosicao)} • Independente do período selecionado.',
        ),
        const SizedBox(height: 12),
        _Grade(
          colunas: 4,
          larguraMinima: 220,
          children: [
            _Indicador(
              'Saldo atual em caixa',
              _brl(f['vl_saldo_caixa_atual']),
              alerta: f['vl_saldo_caixa_atual']! < 0,
            ),
            _Indicador('A receber', _brl(f['vl_a_receber'])),
            _Indicador('A pagar', _brl(f['vl_a_pagar'])),
            _Indicador(
              'Custo do estoque atual',
              _brl(f['vl_custo_estoque_atual']),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _Grade(
          larguraMinima: 340,
          children: [
            _Painel(
              titulo: 'Pendências financeiras atuais',
              nota: 'Cartões a liquidar e créditos de clientes são exibidos separadamente. Não são saldo disponível.',
              child: Column(
                children: [
                  _linha(
                    'A receber vencido',
                    _brl(f['vl_receber_vencido']),
                    destaque: true,
                  ),
                  _linha(
                    'Percentual do saldo a receber vencido',
                    _percentual(dados.percentualVencido),
                  ),
                  _linha(
                    'A receber sem vencimento',
                    _brl(f['vl_receber_sem_vencimento']),
                  ),
                  _linha(
                    'A pagar vencido',
                    _brl(f['vl_pagar_vencido']),
                    destaque: true,
                  ),
                  _linha(
                    'Liquidações de cartão pendentes (líquido previsto)',
                    _brl(f['vl_liquidacoes_pendentes_liquido_previsto']),
                  ),
                  _linha(
                    'Créditos a favor de clientes',
                    _brl(f['vl_creditos_clientes']),
                  ),
                ],
              ),
            ),
            _Painel(
              titulo: 'Posição operacional atual',
              child: Column(
                children: [
                  _linha(
                    'Vendas pendentes',
                    _quantidade(p['qt_vendas_pendentes']!),
                  ),
                  _linha(
                    'Unidades pendentes',
                    _quantidade(p['qt_unidades_pendentes']!),
                  ),
                  _linha(
                    'Produtos para repor',
                    _quantidade(p['qt_produtos_reposicao']!),
                  ),
                  _linha(
                    'Clientes ativos',
                    _quantidade(p['qt_clientes_ativos']!),
                  ),
                  _linha(
                    'Produtos ativos',
                    _quantidade(p['qt_produtos_ativos']!),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

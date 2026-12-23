import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_theme.dart';
import '../auth/session_controller.dart';
import '../empresa/empresa_acesso.dart';
import '../cadastros/cadastros_screen.dart';
import '../produtos/produtos_screen.dart';
import '../compras/compras_screen.dart';
import '../estoque/estoque_screen.dart';
import '../vendas/vendas_screen.dart';
import '../receber/receber_screen.dart';
import '../posvenda/pos_venda_screen.dart';
import '../financeiro/financeiro_screen.dart';
import '../relatorios/gerencial_model.dart';
import '../relatorios/gerencial_screen.dart';
import '../usuarios/usuario_screen.dart';
import '../auditoria/auditoria_screen.dart';

class DashboardOperacional {
  const DashboardOperacional({
    required this.vendas,
    required this.valor,
    required this.pendentes,
    required this.reposicao,
  });

  final num vendas;
  final num valor;
  final num pendentes;
  final num reposicao;

  static num _num(Object? value) {
    if (value is num) return value;
    final parsed = num.tryParse(value.toString());
    if (parsed == null) throw const FormatException('Indicador inválido');
    return parsed;
  }

  factory DashboardOperacional.fromJson(Map<String, dynamic> json) {
    final vendas = json['vendas'] as Map;
    final posicao = json['posicao_atual'] as Map;
    return DashboardOperacional(
      vendas: _num(vendas['qt_vendas_registradas']),
      valor: _num(vendas['vl_vendas_registradas']),
      pendentes: _num(posicao['qt_vendas_pendentes']),
      reposicao: _num(posicao['qt_produtos_reposicao']),
    );
  }
}

String _date(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

String _brl(num value) {
  final raw = value.toStringAsFixed(2).split('.');
  final integer = raw[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return 'R\$ $integer,${raw[1]}';
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.empresa,
  });
  final SessionController controller;
  final EmpresaAcesso empresa;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<DashboardOperacional> _dashboard;
  bool _busy = false;
  bool _showCadastros = false;
  bool _showFinanceiro = false;
  bool _showGerencial = false;
  bool _showUsuarios = false;
  bool _showAuditoria = false;
  bool _showProdutos = false;
  String? _comprasModulo;
  bool _showEstoque = false;
  bool _showVendas = false;
  String? _receberModulo;
  String? _posVendaModulo;
  String? _error;

  @override
  void initState() {
    super.initState();
    _dashboard = _fetch();
  }

  Future<DashboardOperacional> _fetch() async {
    final now = DateTime.now().toUtc().subtract(const Duration(hours: 3));
    final result = await widget.controller.client.rpc(
      'fn_dashboard_operacional',
      params: {
        'p_empresa': widget.empresa.codigo,
        'p_inicio': _date(DateTime(now.year, now.month)),
        'p_fim': _date(now),
      },
    );
    return DashboardOperacional.fromJson(
      Map<String, dynamic>.from(result as Map),
    );
  }

  Future<void> _logout() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.controller.signOut();
    } on AuthException {
      if (mounted) {
        setState(() => _error = 'Não foi possível sair. Tente novamente.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Não foi possível sair. Tente novamente.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final empresa = widget.empresa;
    if (_showAuditoria && empresa.perfil == Perfil.admin) {
      return AuditoriaScreen(
        controller: widget.controller,
        empresa: empresa,
        onBack: () => setState(() => _showAuditoria = false),
      );
    }
    if (_showUsuarios && empresa.perfil == Perfil.admin) {
      return UsuarioScreen(
        controller: widget.controller,
        empresa: empresa,
        onBack: () => setState(() => _showUsuarios = false),
      );
    }
    if (_showGerencial && podeConsultarGerencial(empresa.perfil)) {
      return GerencialScreen(
        controller: widget.controller,
        empresa: empresa,
        onBack: () => setState(() {
          _showGerencial = false;
          _dashboard = _fetch();
        }),
      );
    }
    if (_showFinanceiro) {
      return FinanceiroScreen(
        controller: widget.controller,
        empresa: empresa,
        onBack: () => setState(() {
          _showFinanceiro = false;
          _dashboard = _fetch();
        }),
      );
    }
    if (_showCadastros) {
      return CadastrosScreen(
        controller: widget.controller,
        empresa: empresa,
        onBack: () => setState(() => _showCadastros = false),
      );
    }
    if (_showProdutos) {
      return ProdutosScreen(
        controller: widget.controller,
        empresa: empresa,
        onBack: () => setState(() => _showProdutos = false),
      );
    }
    if (_comprasModulo != null) {
      return ComprasScreen(
        controller: widget.controller,
        empresa: empresa,
        contasAPagar: _comprasModulo == 'Contas a pagar',
        onBack: () => setState(() {
          _comprasModulo = null;
          _dashboard = _fetch();
        }),
      );
    }
    if (_showEstoque) {
      return EstoqueScreen(
        controller: widget.controller,
        empresa: empresa,
        onBack: () => setState(() {
          _showEstoque = false;
          _dashboard = _fetch();
        }),
      );
    }
    if (_showVendas) {
      return VendasScreen(
        controller: widget.controller,
        empresa: empresa,
        onBack: () => setState(() {
          _showVendas = false;
          _dashboard = _fetch();
        }),
      );
    }
    if (_receberModulo != null) {
      return ReceberScreen(
        controller: widget.controller,
        empresa: empresa,
        historico: _receberModulo == 'Recebimentos',
        onBack: () => setState(() {
          _receberModulo = null;
          _dashboard = _fetch();
        }),
      );
    }
    if (_posVendaModulo != null) {
      return PosVendaScreen(
        controller: widget.controller,
        empresa: empresa,
        renegociacoes: _posVendaModulo == 'Renegociações',
        onBack: () => setState(() {
          _posVendaModulo = null;
          _dashboard = _fetch();
        }),
      );
    }
    final modules = <(String, IconData)>[
      ('Cadastros comerciais', Icons.people_outline),
      ('Produtos e preços', Icons.inventory_2_outlined),
      ('Compras', Icons.shopping_cart_outlined),
      ('Estoque', Icons.warehouse_outlined),
      ('Vendas e encomendas', Icons.point_of_sale),
      ('Contas a receber', Icons.receipt_long_outlined),
      ('Recebimentos', Icons.payments_outlined),
      ('Devoluções', Icons.assignment_return_outlined),
      ('Renegociações', Icons.receipt_long_outlined),
      if (empresa.perfil != Perfil.operador) ...[
        ('Contas a pagar', Icons.request_quote_outlined),
        ('Gestão financeira', Icons.account_balance_wallet_outlined),
      ],
      if (podeConsultarGerencial(empresa.perfil))
        ('Relatórios gerenciais', Icons.bar_chart),
      if (empresa.perfil == Perfil.admin) ...[
        ('Usuários e permissões', Icons.manage_accounts_outlined),
        ('Auditoria', Icons.history),
      ],
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Brand(compact: true),
        actions: [
          IconButton(
            tooltip: 'Trocar empresa',
            icon: const Icon(Icons.business_outlined),
            onPressed: _busy ? null : widget.controller.loadEmpresas,
          ),
          IconButton(
            tooltip: 'Sair',
            icon: const Icon(Icons.logout),
            onPressed: _busy ? null : _logout,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    empresa.nome,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${empresa.perfil.rotulo} • ${widget.controller.session?.user.email ?? ''}',
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    MessageBox(_error!, error: true),
                  ],
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Visão operacional',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Atualizar indicadores',
                        onPressed: () => setState(() => _dashboard = _fetch()),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const Text(
                    'Vendas no mês atual e posição atual de estoque e encomendas.',
                  ),
                  const SizedBox(height: 12),
                  FutureBuilder<DashboardOperacional>(
                    future: _dashboard,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Padding(
                          padding: EdgeInsets.all(24),
                          child: LinearProgressIndicator(),
                        );
                      }
                      if (snapshot.hasError || !snapshot.hasData) {
                        return const MessageBox(
                          'Não foi possível carregar os indicadores. Use o botão de atualizar.',
                          error: true,
                        );
                      }
                      final d = snapshot.data!;
                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth >= 850
                              ? 4
                              : constraints.maxWidth >= 440
                              ? 2
                              : 1;
                          final width =
                              (constraints.maxWidth - (columns - 1) * 12) /
                              columns;
                          final cards = [
                            (
                              'Vendas registradas',
                              d.vendas.toString(),
                              Icons.shopping_bag_outlined,
                            ),
                            (
                              'Valor registrado',
                              _brl(d.valor),
                              Icons.attach_money,
                            ),
                            (
                              'Vendas pendentes',
                              d.pendentes.toString(),
                              Icons.local_shipping_outlined,
                            ),
                            (
                              'Produtos para repor',
                              d.reposicao.toString(),
                              Icons.inventory_2_outlined,
                            ),
                          ];
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              for (final item in cards)
                                SizedBox(
                                  width: width,
                                  child: Card(
                                    margin: EdgeInsets.zero,
                                    elevation: 0,
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Icon(item.$3, color: brandColor),
                                          const SizedBox(height: 12),
                                          Text(item.$1),
                                          const SizedBox(height: 6),
                                          Text(
                                            item.$2,
                                            style: const TextStyle(
                                              fontSize: 23,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Módulos',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text('Selecione um módulo disponível.'),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 850
                          ? 3
                          : constraints.maxWidth >= 580
                          ? 2
                          : 1;
                      final width =
                          (constraints.maxWidth - (columns - 1) * 12) / columns;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final module in modules)
                            SizedBox(
                              width: width,
                              child: Card(
                                margin: EdgeInsets.zero,
                                elevation: 0,
                                child: ListTile(
                                  leading: Icon(module.$2, color: brandColor),
                                  title: Text(module.$1),
                                  subtitle: Text(
                                    module.$1 == 'Cadastros comerciais'
                                        ? 'Clientes, fornecedores, marcas e categorias'
                                        : module.$1 == 'Produtos e preços'
                                        ? 'Produtos, fornecedores e promoções'
                                        : module.$1 == 'Compras'
                                        ? 'Pedidos e recebimento de mercadorias'
                                        : module.$1 == 'Contas a pagar'
                                        ? 'Parcelas, pagamentos e estornos'
                                        : module.$1 == 'Estoque'
                                        ? 'Saldos, reservas e inventários'
                                        : module.$1 == 'Vendas e encomendas'
                                        ? 'Vendas, entregas e condições de pagamento'
                                        : module.$1 == 'Contas a receber'
                                        ? 'Títulos, saldos e baixas'
                                        : module.$1 == 'Recebimentos'
                                        ? 'Pagamentos, liquidações e estornos'
                                        : module.$1 == 'Devoluções'
                                        ? 'Mercadorias, créditos e reembolsos'
                                        : module.$1 == 'Renegociações'
                                        ? 'Acordos e novas parcelas'
                                        : module.$1 == 'Gestão financeira'
                                        ? 'Contas, extrato e fluxo de caixa'
                                        : module.$1 == 'Relatórios gerenciais'
                                        ? 'Resultado, desempenho e posição atual'
                                        : module.$1 == 'Usuários e permissões'
                                        ? 'Vínculos, perfis e acesso à empresa'
                                        : module.$1 == 'Auditoria'
                                        ? 'Histórico, alterações e rastreabilidade'
                                        : 'Em desenvolvimento',
                                  ),
                                  trailing:
                                      [
                                        'Cadastros comerciais',
                                        'Produtos e preços',
                                        'Compras',
                                        'Contas a pagar',
                                        'Estoque',
                                        'Vendas e encomendas',
                                        'Contas a receber',
                                        'Recebimentos',
                                        'Devoluções',
                                        'Renegociações',
                                        'Gestão financeira',
                                        'Relatórios gerenciais',
                                        'Usuários e permissões',
                                        'Auditoria',
                                      ].contains(module.$1)
                                      ? const Icon(Icons.chevron_right)
                                      : null,
                                  onTap: module.$1 == 'Cadastros comerciais'
                                      ? () => setState(
                                          () => _showCadastros = true,
                                        )
                                      : module.$1 == 'Produtos e preços'
                                      ? () =>
                                            setState(() => _showProdutos = true)
                                      : [
                                          'Compras',
                                          'Contas a pagar',
                                        ].contains(module.$1)
                                      ? () => setState(
                                          () => _comprasModulo = module.$1,
                                        )
                                      : module.$1 == 'Estoque'
                                      ? () =>
                                            setState(() => _showEstoque = true)
                                      : module.$1 == 'Vendas e encomendas'
                                      ? () => setState(() => _showVendas = true)
                                      : [
                                          'Contas a receber',
                                          'Recebimentos',
                                        ].contains(module.$1)
                                      ? () => setState(
                                          () => _receberModulo = module.$1,
                                        )
                                      : [
                                          'Devoluções',
                                          'Renegociações',
                                        ].contains(module.$1)
                                      ? () => setState(
                                          () => _posVendaModulo = module.$1,
                                        )
                                      : module.$1 == 'Gestão financeira'
                                      ? () => setState(
                                          () => _showFinanceiro = true,
                                        )
                                      : module.$1 == 'Relatórios gerenciais'
                                      ? () => setState(
                                          () => _showGerencial = true,
                                        )
                                      : module.$1 == 'Usuários e permissões'
                                      ? () =>
                                            setState(() => _showUsuarios = true)
                                      : module.$1 == 'Auditoria'
                                      ? () => setState(
                                          () => _showAuditoria = true,
                                        )
                                      : null,
                                ),
                              ),
                            ),
                        ],
                      );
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

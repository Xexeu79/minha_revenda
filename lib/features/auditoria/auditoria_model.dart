import 'dart:convert';

import '../empresa/empresa_acesso.dart';
import '../usuarios/usuario_model.dart';

bool podeConsultarAuditoria(Perfil perfil) => perfil == Perfil.admin;

const tabelasAuditoria = <String, String>{
  'caixa_movimento': 'Movimentos de caixa',
  'categoria': 'Categorias de produtos',
  'categoria_despesa': 'Categorias de despesas',
  'cliente': 'Clientes',
  'compra': 'Compras',
  'compra_item': 'Itens da compra',
  'compra_parcela': 'Parcelas a pagar',
  'compra_recebimento': 'Recebimentos de compras',
  'compra_recebimento_item': 'Itens recebidos da compra',
  'configuracao': 'Configurações',
  'conta_financeira': 'Contas financeiras',
  'conta_receber': 'Contas a receber',
  'credito_autorizacao': 'Autorizações de crédito',
  'devolucao_abatimento': 'Abatimentos de devoluções',
  'devolucao_credito_movimento': 'Movimentos de crédito de devoluções',
  'devolucao_venda': 'Devoluções de vendas',
  'devolucao_venda_custo': 'Custos de devoluções',
  'devolucao_venda_item': 'Itens devolvidos',
  'empresa': 'Empresa',
  'estoque_movimento': 'Movimentos de estoque',
  'estoque_reserva': 'Reservas de estoque',
  'estoque_saldo': 'Saldos de estoque',
  'forma_pagamento': 'Formas de pagamento',
  'fornecedor': 'Fornecedores',
  'inventario': 'Inventários',
  'inventario_item': 'Itens de inventário',
  'marca': 'Marcas',
  'pagamento': 'Pagamentos a fornecedores',
  'pagamento_item': 'Itens de pagamentos',
  'produto': 'Produtos',
  'produto_fornecedor': 'Fornecedores de produtos',
  'produto_foto': 'Fotos de produtos',
  'produto_preco': 'Preços de produtos',
  'recebimento_cliente': 'Recebimentos de clientes',
  'recebimento_cliente_item': 'Itens de recebimentos',
  'recebimento_correcao': 'Correções de recebimentos',
  'recebimento_estorno': 'Estornos de recebimentos',
  'recebimento_estorno_item': 'Itens de estornos',
  'recebimento_forma': 'Formas de recebimento',
  'recebimento_liquidacao': 'Liquidações de recebimentos',
  'renegociacao_cliente': 'Renegociações',
  'renegociacao_cliente_item': 'Itens de renegociações',
  'usuario_empresa': 'Usuários e permissões',
  'venda': 'Vendas',
  'venda_autorizacao': 'Autorizações de vendas',
  'venda_entrega': 'Entregas',
  'venda_entrega_item': 'Itens entregues',
  'venda_item': 'Itens da venda',
  'venda_plano': 'Planos de pagamento da venda',
};

String rotuloTabela(String tabela) => tabelasAuditoria[tabela] ?? tabela;

enum AcaoAuditoria {
  inclusao('INSERT', 'Inclusão'),
  alteracao('UPDATE', 'Alteração'),
  exclusao('DELETE', 'Exclusão');

  const AcaoAuditoria(this.codigo, this.rotulo);
  final String codigo, rotulo;

  static AcaoAuditoria ler(Object? codigo) {
    for (final acao in values) {
      if (acao.codigo == codigo) {
        return acao;
      }
    }
    throw const FormatException('Ação de auditoria inválida.');
  }
}

String codigoAuditoria(Object? valor) {
  if (valor is! String ||
      !RegExp(r'^[1-9][0-9]{0,18}$').hasMatch(valor) ||
      BigInt.parse(valor) > BigInt.parse('9223372036854775807')) {
    throw const FormatException('Identificador de auditoria inválido.');
  }
  return valor;
}

// Mesma data comercial de Brasília utilizada nas etapas anteriores.
// As fronteiras do filtro são calculadas novamente no banco com America/Sao_Paulo.
DateTime hojeAuditoria([DateTime? agora]) {
  final data = (agora ?? DateTime.now()).toUtc().subtract(
    const Duration(hours: 3),
  );
  return DateTime.utc(data.year, data.month, data.day);
}

DateTime lerDataAuditoria(String texto) {
  final m = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(texto.trim());
  if (m == null) {
    throw const FormatException('Informe a data no formato DD/MM/AAAA.');
  }
  final dia = int.parse(m[1]!);
  final mes = int.parse(m[2]!);
  final ano = int.parse(m[3]!);
  final data = DateTime.utc(ano, mes, dia);
  if (ano < 1 || data.year != ano || data.month != mes || data.day != dia) {
    throw const FormatException('Data inválida.');
  }
  return data;
}

String _dois(int valor) => valor.toString().padLeft(2, '0');
String dataAuditoria(DateTime d) =>
    '${_dois(d.day)}/${_dois(d.month)}/${d.year.toString().padLeft(4, '0')}';
String dataSqlAuditoria(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${_dois(d.month)}-${_dois(d.day)}';

class FiltroAuditoria {
  const FiltroAuditoria._({
    this.inicio,
    this.fim,
    this.tabela,
    this.acao,
    this.origem,
    this.usuario,
    this.operacao,
    this.transacao,
  });
  final DateTime? inicio, fim;
  final String? tabela, origem, usuario, operacao, transacao;
  final AcaoAuditoria? acao;

  bool get relacionado => operacao != null || transacao != null;

  factory FiltroAuditoria.periodo({
    required String inicio,
    required String fim,
    String? tabela,
    AcaoAuditoria? acao,
    String? origem,
    String? usuario,
    DateTime? hoje,
  }) {
    final i = lerDataAuditoria(inicio);
    final f = lerDataAuditoria(fim);
    if (i.isAfter(f)) {
      throw const FormatException(
        'A data inicial deve ser anterior ou igual à final.',
      );
    }
    if (f.isAfter(hoje ?? hojeAuditoria())) {
      throw const FormatException('O período não pode incluir datas futuras.');
    }
    if (f.difference(i).inDays > 365) {
      throw const FormatException('Selecione no máximo 366 dias.');
    }
    if (tabela != null && !RegExp(r'^[a-z][a-z0-9_]{0,62}$').hasMatch(tabela)) {
      throw const FormatException('Tabela inválida.');
    }
    if (origem != null && origem != 'BANCO' && origem != 'AUTENTICADO') {
      throw const FormatException('Origem inválida.');
    }
    if (origem == 'BANCO' && usuario != null) {
      throw const FormatException(
        'O evento de banco não possui usuário autenticado.',
      );
    }
    return FiltroAuditoria._(
      inicio: i,
      fim: f,
      tabela: tabela,
      acao: acao,
      origem: origem,
      usuario: usuario == null ? null : uuidUsuario(usuario),
    );
  }

  factory FiltroAuditoria.porOperacao(String id) =>
      FiltroAuditoria._(operacao: uuidUsuario(id));

  factory FiltroAuditoria.porTransacao(String id) =>
      FiltroAuditoria._(transacao: codigoAuditoria(id));

  Map<String, dynamic> parametros(
    int empresa, {
    String? antes,
    int limite = 50,
  }) {
    if (empresa <= 0 || limite < 1 || limite > 100) {
      throw const FormatException('Parâmetros de paginação inválidos.');
    }
    return {
      'p_empresa': empresa,
      'p_inicio': inicio == null ? null : dataSqlAuditoria(inicio!),
      'p_fim': fim == null ? null : dataSqlAuditoria(fim!),
      'p_tabela': tabela,
      'p_acao': acao?.codigo,
      'p_origem': origem,
      'p_usuario': usuario,
      'p_operacao': operacao,
      'p_transacao': transacao,
      'p_antes': antes == null ? null : codigoAuditoria(antes),
      'p_limite': limite,
    };
  }
}

String _texto(Object? valor) {
  if (valor is! String || valor.trim().isEmpty) {
    throw const FormatException('Texto de auditoria inválido.');
  }
  return valor;
}

Map<String, Object?>? _mapa(Object? valor) {
  if (valor == null) {
    return null;
  }
  if (valor is! Map || valor.keys.any((k) => k is! String)) {
    throw const FormatException('Valores de auditoria inválidos.');
  }
  // A API entrega objetos JSON com escalares. Não aceitar estruturas arbitrárias.
  final mapa = Map<String, Object?>.from(valor);
  if (mapa.values.any(
    (v) => v != null && v is! String && v is! num && v is! bool,
  )) {
    throw const FormatException('Valor de auditoria não escalar.');
  }
  return Map.unmodifiable(mapa);
}

class EventoAuditoria {
  const EventoAuditoria._({
    required this.codigo,
    required this.usuario,
    required this.origem,
    required this.role,
    required this.tabela,
    required this.acao,
    required this.chave,
    required this.chaveAnterior,
    required this.campos,
    required this.antes,
    required this.depois,
    required this.operacao,
    required this.transacao,
    required this.dataLocal,
  });

  final String codigo, origem, role, tabela, transacao, dataLocal;
  final String? usuario, operacao;
  final AcaoAuditoria acao;
  final Map<String, Object?> chave;
  final Map<String, Object?>? chaveAnterior, antes, depois;
  final List<String> campos;

  String get agrupamento => operacao == null ? 'tx:$transacao' : 'op:$operacao';

  List<String> get camposVisiveis {
    final nomes = {...campos, ...?antes?.keys, ...?depois?.keys}.toList()
      ..sort();
    return List.unmodifiable(nomes);
  }

  String get resumoChave {
    final pares = chave.entries.where((e) => e.key != 'cd_empresa');
    if (pares.isEmpty) {
      return 'cd_empresa: ${chave['cd_empresa']}';
    }
    return pares.map((e) => '${e.key}: ${e.value}').join(' • ');
  }

  String responsavel(Map<String, String> nomes) {
    if (usuario == null) {
      return 'Banco • $role';
    }
    return nomes[usuario] ?? 'Usuário $usuario';
  }

  factory EventoAuditoria.fromJson(Map<String, dynamic> j, int empresa) {
    final chave = _mapa(j['js_chave']);
    if (j['cd_empresa'] != empresa.toString() ||
        chave == null ||
        chave['cd_empresa'] != empresa.toString()) {
      throw const FormatException('Empresa do evento divergente.');
    }
    final chaveAnterior = _mapa(j['js_chave_anterior']);
    if (chaveAnterior != null &&
        chaveAnterior['cd_empresa'] != empresa.toString()) {
      throw const FormatException('Empresa da chave anterior divergente.');
    }
    final acao = AcaoAuditoria.ler(j['tp_acao']);
    final origem = _texto(j['tp_origem']);
    final usuario = j['cd_usuario'] == null
        ? null
        : uuidUsuario(_texto(j['cd_usuario']));
    if ((origem != 'AUTENTICADO' && origem != 'BANCO') ||
        (origem == 'AUTENTICADO') != (usuario != null)) {
      throw const FormatException('Origem de auditoria inválida.');
    }
    final camposJson = j['ar_campos_alterados'];
    if (camposJson is! List || camposJson.any((c) => c is! String)) {
      throw const FormatException('Campos alterados inválidos.');
    }
    final antes = _mapa(j['js_antes']);
    final depois = _mapa(j['js_depois']);
    if ((acao == AcaoAuditoria.inclusao && (antes != null || depois == null)) ||
        (acao == AcaoAuditoria.exclusao && (antes == null || depois != null)) ||
        (acao == AcaoAuditoria.alteracao &&
            (antes == null || depois == null || camposJson.isEmpty))) {
      throw const FormatException('Valores incompatíveis com a ação.');
    }
    final data = _texto(j['dt_evento_local']);
    if (!RegExp(r'^\d{2}/\d{2}/\d{4} \d{2}:\d{2}:\d{2}\.\d{3}$')
        .hasMatch(data)) {
      throw const FormatException('Data de auditoria inválida.');
    }
    return EventoAuditoria._(
      codigo: codigoAuditoria(j['cd_auditoria_evento']),
      usuario: usuario,
      origem: origem,
      role: _texto(j['nm_role_bd']),
      tabela: _texto(j['nm_tabela']),
      acao: acao,
      chave: chave,
      chaveAnterior: chaveAnterior,
      campos: List<String>.unmodifiable(camposJson.cast<String>()),
      antes: antes,
      depois: depois,
      operacao: j['cd_operacao'] == null
          ? null
          : uuidUsuario(_texto(j['cd_operacao'])),
      transacao: codigoAuditoria(j['nr_transacao']),
      dataLocal: data,
    );
  }
}

// Ausência da chave não é nulo; objeto nulo é o lado não aplicável
// (antes da inclusão / depois da exclusão).
String valorAuditoria(Map<String, Object?>? mapa, String campo) {
  if (mapa == null) {
    return 'Não se aplica';
  }
  if (!mapa.containsKey(campo)) {
    return 'Não registrado';
  }
  final valor = mapa[campo];
  if (valor == null) {
    return 'Nulo';
  }
  if (valor is bool) {
    return valor ? 'Sim' : 'Não';
  }
  if (valor is String) {
    return valor.isEmpty ? 'Texto vazio' : valor;
  }
  return jsonEncode(valor);
}

class PaginaAuditoria {
  const PaginaAuditoria._(this.eventos, this.temMais);
  final List<EventoAuditoria> eventos;
  final bool temMais;
  String? get proximo => temMais ? eventos.last.codigo : null;

  factory PaginaAuditoria.ler(
    Object? resposta,
    int empresa, {
    String? antes,
    int limite = 50,
  }) {
    if (resposta is! Map || resposta['cd_empresa'] != empresa.toString()) {
      throw const FormatException('Empresa da resposta divergente.');
    }
    final linhas = resposta['eventos'];
    final mais = resposta['tem_mais'];
    if (linhas is! List ||
        mais is! bool ||
        linhas.length > limite ||
        (mais && linhas.length != limite)) {
      throw const FormatException('Página de auditoria inválida.');
    }
    final eventos = <EventoAuditoria>[];
    BigInt? cursor = antes == null
        ? null
        : BigInt.parse(codigoAuditoria(antes));
    for (final linha in linhas) {
      if (linha is! Map) {
        throw const FormatException('Evento inválido.');
      }
      final evento = EventoAuditoria.fromJson(
        Map<String, dynamic>.from(linha),
        empresa,
      );
      final id = BigInt.parse(evento.codigo);
      if (cursor != null && id >= cursor) {
        throw const FormatException('Ordem de auditoria inválida.');
      }
      cursor = id;
      eventos.add(evento);
    }
    return PaginaAuditoria._(List.unmodifiable(eventos), mais);
  }

  Map<String, List<EventoAuditoria>> get grupos {
    final acumulados = <String, List<EventoAuditoria>>{};
    for (final evento in eventos) {
      acumulados.putIfAbsent(evento.agrupamento, () => []).add(evento);
    }
    return Map.unmodifiable(
      acumulados.map(
        (k, v) => MapEntry(k, List<EventoAuditoria>.unmodifiable(v)),
      ),
    );
  }
}

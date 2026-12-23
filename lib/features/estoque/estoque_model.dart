import '../compras/compra_model.dart';
import '../empresa/empresa_acesso.dart';
import '../produtos/produto_model.dart';

typedef EstoqueRow = Map<String, dynamic>;

bool estoqueVeCusto(Perfil perfil) => perfil != Perfil.operador;
bool estoqueAdmin(Perfil perfil) => perfil == Perfil.admin;
bool estoquePodeReservar(Perfil perfil) => perfil != Perfil.consulta;

enum TipoMovimentoEstoque {
  saldoInicial('SALDO_INICIAL', 'Saldo inicial', true),
  bonificacao('BONIFICACAO', 'Bonificação', true),
  ajusteEntrada('AJUSTE_ENTRADA', 'Ajuste de entrada', true),
  ajusteSaida('AJUSTE_SAIDA', 'Ajuste de saída', false),
  perda('PERDA', 'Perda', false),
  avaria('AVARIA', 'Avaria', false),
  extravio('EXTRAVIO', 'Extravio', false),
  brinde('BRINDE', 'Brinde', false);

  const TipoMovimentoEstoque(this.codigo, this.rotulo, this.entrada);
  final String codigo, rotulo;
  final bool entrada;

  bool exigeCusto(int fisico) =>
      this == saldoInicial || (this == ajusteEntrada && fisico == 0);
}

String rotuloMovimentoEstoque(Object? codigo) {
  for (final tipo in TipoMovimentoEstoque.values) {
    if (tipo.codigo == codigo) return tipo.rotulo;
  }
  return switch (codigo) {
    'ENTRADA_COMPRA' => 'Recebimento de compra',
    'INVENTARIO_ENTRADA' => 'Ganho de inventário',
    'INVENTARIO_SAIDA' => 'Perda de inventário',
    'SAIDA_VENDA' => 'Entrega de venda',
    'ENTRADA_DEVOLUCAO' => 'Devolução de venda',
    _ => codigo.toString().replaceAll('_', ' '),
  };
}

int quantidadeEstoque(Object? value) =>
    int.parse(value.toString().split('.').first);

String custoMedioEstoque(Object? valor) {
  if (valor == null) return '—';
  final n = num.tryParse(valor.toString());
  if (n == null || !n.isFinite) return '—';
  final partes = n.toStringAsFixed(8).split('.');
  var dec = partes[1];
  while (dec.length > 2 && dec.endsWith('0')) {
    dec = dec.substring(0, dec.length - 1);
  }
  final inteiro = partes[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return 'R\$ $inteiro,$dec';
}

num? custoEntradaEstoque(String texto, {required bool exige}) {
  if (!exige) return null;
  if (texto.trim().isEmpty) {
    throw const FormatException(
      'Informe explicitamente o custo total documentado da entrada, inclusive quando for zero.',
    );
  }
  return valorRpcCompra(decimalCompra(texto));
}

void validarMovimentoEstoque({
  required TipoMovimentoEstoque tipo,
  required int quantidade,
  required int fisico,
  required int disponivel,
  required bool teveMovimento,
}) {
  if (quantidade <= 0 || quantidade > 2147483647) {
    throw const FormatException('Quantidade deve ser inteira e positiva.');
  }
  if (tipo == TipoMovimentoEstoque.saldoInicial && teveMovimento) {
    throw const FormatException(
      'Saldo inicial somente antes do primeiro movimento.',
    );
  }
  if (tipo.entrada && fisico + quantidade > 2147483647) {
    throw const FormatException('Quantidade física acima do limite.');
  }
  if (!tipo.entrada && quantidade > disponivel) {
    throw const FormatException(
      'Saída superior ao estoque disponível; confira as reservas.',
    );
  }
}

String situacaoReservaEstoque(EstoqueRow r, DateTime agora) {
  if (r['dt_liberacao'] != null) return 'Liberada';
  final validade = DateTime.tryParse(r['dt_validade'].toString());
  if (validade != null && !validade.isAfter(agora)) return 'Vencida';
  return 'Ativa';
}

bool podeLiberarReservaEstoque(
  Perfil perfil,
  String usuario,
  EstoqueRow r, {
  DateTime? agora,
}) =>
    estoquePodeReservar(perfil) &&
    situacaoReservaEstoque(r, agora ?? DateTime.now().toUtc()) == 'Ativa' &&
    r['cd_venda_item'] == null &&
    (perfil == Perfil.admin || r['cd_usuario_cadastro'] == usuario);

DateTime? validadeReservaEstoque(String texto, DateTime agora) {
  if (texto.trim().isEmpty) return null;
  final data = dataHoraProduto(texto);
  if (!data.isAfter(agora)) {
    throw const FormatException(
      'Validade deve ser posterior ao horário atual.',
    );
  }
  return data;
}

class ContagemEstoque {
  const ContagemEstoque(
    this.produto,
    this.fisico,
    this.reservado,
    this.contado,
    this.custo,
  );
  final int produto, fisico, reservado, contado;
  final num? custo;
  int get diferenca => contado - fisico;
  EstoqueRow toJson() {
    if (contado < 0 || contado > 2147483647 || contado < reservado) {
      throw const FormatException(
        'Contagem inválida ou inferior à quantidade reservada.',
      );
    }
    if (fisico == 0 && contado > 0 && custo == null) {
      throw const FormatException(
        'Ganho sem estoque anterior exige custo total documentado.',
      );
    }
    if (!(fisico == 0 && contado > 0) && custo != null) {
      throw const FormatException(
        'Custo informado somente para ganho sem saldo anterior.',
      );
    }
    return {
      'cd_produto': produto,
      'qt_contada': contado,
      if (custo != null) 'vl_custo_entrada_informado': custo,
    };
  }
}

List<EstoqueRow> itensInventarioEstoque(List<ContagemEstoque> itens) {
  if (itens.isEmpty || itens.length > 500) {
    throw const FormatException('Informe de 1 a 500 produtos contados.');
  }
  if (itens.map((i) => i.produto).toSet().length != itens.length) {
    throw const FormatException(
      'O mesmo produto não pode aparecer duas vezes.',
    );
  }
  return itens.map((i) => i.toJson()).toList();
}

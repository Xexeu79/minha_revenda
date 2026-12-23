import '../compras/compra_model.dart';
import '../receber/receber_model.dart';
import '../vendas/venda_model.dart';

class ItemDevolucao {
  const ItemDevolucao(this.entrega, this.quantidade, this.condicao);
  final VendaRow entrega;
  final int quantidade;
  final String condicao;

  int get id => idVenda(entrega['cd_venda_entrega_item']);
  int get entregue => idVenda(entrega['qt_entregue']);
  int get anterior => idVenda(entrega['qt_devolvida'] ?? 0);
  int get restante => entregue - anterior;

  int get produtos {
    if (quantidade <= 0 ||
        quantidade > restante ||
        anterior < 0 ||
        entregue <= 0 ||
        !['REVENDA', 'AVARIA'].contains(condicao)) {
      throw const FormatException(
        'Quantidade ou condição de devolução inválida.',
      );
    }
    final receita = BigInt.from(
      centavosBancoCompra(entrega['vl_receita_liquida']),
    );
    final divisor = BigInt.from(entregue);
    BigInt arredondar(int q) =>
        (receita * BigInt.from(q) * BigInt.two + divisor) ~/
        (divisor * BigInt.two);
    return (arredondar(anterior + quantidade) - arredondar(anterior)).toInt();
  }

  VendaRow toJson() {
    // Também valida os limites antes de montar o payload.
    final valor = produtos;
    if (valor < 0) {
      throw const FormatException('Receita da entrega inválida.');
    }
    return {
      'cd_venda_entrega_item': id,
      'qt_devolvida': quantidade,
      'tp_condicao': condicao,
    };
  }
}

String motivoPosVenda(String motivo) {
  if (motivo.trim().isEmpty) {
    throw const FormatException('Informe o motivo.');
  }
  return motivo.trim();
}

DateTime dataPosVenda(String raw, {DateTime? minima}) {
  final d = dataCompra(raw);
  if (d.isAfter(hojeCompra()) || (minima != null && d.isBefore(minima))) {
    throw const FormatException(
      'Data anterior à origem da operação ou posterior a hoje.',
    );
  }
  return d;
}

bool tituloCreditoElegivel(VendaRow titulo, VendaRow devolucao) =>
    devolucao['cd_cliente'] != null &&
    idOpcionalReceber(titulo['cd_cliente']) ==
        idOpcionalReceber(devolucao['cd_cliente']) &&
    idOpcionalReceber(titulo['cd_venda']) !=
        idOpcionalReceber(devolucao['cd_venda']) &&
    tituloRecebivel(titulo);

void validarCredito(int valor, int saldo, {int? saldoTitulo}) {
  if (valor <= 0 ||
      valor > saldo ||
      (saldoTitulo != null && valor > saldoTitulo)) {
    throw const FormatException(
      'Valor deve ser positivo e não pode exceder os saldos.',
    );
  }
}

class PlanoRenegociacao {
  PlanoRenegociacao({
    required this.cliente,
    required List<VendaRow> titulos,
    required this.data,
    required this.desconto,
    required this.acrescimo,
    required this.quantidade,
    required this.periodicidade,
    required this.primeiro,
    this.juros = 0,
    this.multa = 0,
  }) : titulos = List.unmodifiable(
         titulos.map((t) => Map<String, dynamic>.unmodifiable(t)),
       ) {
    final ids = <int>{};
    if (cliente <= 0 ||
        titulos.isEmpty ||
        titulos.length > 500 ||
        titulos.any(
          (t) =>
              idOpcionalReceber(t['cd_cliente']) != cliente ||
              !tituloRecebivel(t) ||
              !ids.add(idVenda(t['cd_conta_receber'])) ||
              (t['dt_emissao'] == null ||
                  t['dt_emissao'].toString().compareTo(isoCompra(data)) > 0),
        )) {
      throw const FormatException(
        'Selecione títulos válidos, com saldo e do mesmo cliente.',
      );
    }
    if (original > limiteCentavosCompra ||
        desconto < 0 ||
        desconto > original ||
        acrescimo < 0 ||
        total <= 0 ||
        total > limiteCentavosCompra ||
        juros < 0 ||
        juros > 1000000 ||
        multa < 0 ||
        multa > 1000000) {
      throw const FormatException(
        'Valores ou taxas da renegociação inválidos.',
      );
    }
    parcelas = parcelasVenda(
      total: total,
      data: data,
      condicao: 'PARCELADO',
      entrada: 0,
      quantidade: quantidade,
      periodicidade: periodicidade,
      primeiro: primeiro,
    );
  }

  final int cliente, desconto, acrescimo, quantidade, juros, multa;
  final DateTime data, primeiro;
  final String periodicidade;
  final List<VendaRow> titulos;
  late final List<ParcelaVenda> parcelas;
  int get original {
    final soma = titulos.fold(
      BigInt.zero,
      (s, t) => s + BigInt.from(centavosBancoCompra(t['vl_saldo'])),
    );
    if (soma > BigInt.from(limiteCentavosCompra)) {
      throw const FormatException('Saldo total acima do limite monetário.');
    }
    return soma.toInt();
  }

  int get total => original - desconto + acrescimo;

  VendaRow parametros(String op, String motivo) => {
    'p_cliente': cliente,
    'p_data': isoCompra(data),
    'p_saldos': [
      for (final t in titulos)
        {
          'cd_conta_receber': idVenda(t['cd_conta_receber']),
          'vl_saldo': valorRpcCompra(centavosBancoCompra(t['vl_saldo'])),
        },
    ],
    'p_operacao': op,
    'p_motivo': motivoPosVenda(motivo),
    'p_qt_parcelas': quantidade,
    'p_periodicidade': periodicidade,
    'p_primeiro': isoCompra(primeiro),
    'p_desconto': valorRpcCompra(desconto),
    'p_acrescimo': valorRpcCompra(acrescimo),
    'p_pc_juros': valorRpcCompra(juros, casas: 4),
    'p_pc_multa': valorRpcCompra(multa, casas: 4),
  };
}

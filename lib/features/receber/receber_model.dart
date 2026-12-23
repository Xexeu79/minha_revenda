import '../compras/compra_model.dart';
import '../vendas/venda_model.dart';

int? idOpcionalReceber(Object? valor) => valor == null ? null : idVenda(valor);

String statusReceber(Object? status) => switch (status) {
  'ABERTOS' => 'Com saldo',
  'ABERTA' => 'Aberta',
  'VENCIDA' => 'Vencida',
  'SEM_VENCIMENTO' => 'Sem vencimento',
  'QUITADA' => 'Quitada',
  'PARCIAL' => 'Parcial',
  'RENEGOCIADA' => 'Renegociada',
  'CANCELADA' => 'Cancelada',
  'PENDENTE' => 'Pendente de liquidação',
  'LIQUIDADA' || 'LIQUIDADO' => 'Liquidado',
  'ESTORNADA' || 'ESTORNADO' => 'Estornado',
  _ => status?.toString() ?? '—',
};

String origemReceber(VendaRow t) {
  final venda = t['cd_venda'];
  final origem = venda != null
      ? 'Venda #$venda'
      : 'Renegociação #${t['cd_renegociacao']}';
  final parcela = t['tp_parcela'] == 'ENTRADA'
      ? 'Entrada'
      : 'Parcela ${t['nr_parcela']}';
  return '$origem • $parcela';
}

bool tituloRecebivel(VendaRow row) =>
    !['QUITADA', 'CANCELADA', 'RENEGOCIADA'].contains(row['tp_status']) &&
    centavosBancoCompra(row['vl_saldo']) > 0;

bool mesmoGrupoReceber(VendaRow a, VendaRow b) {
  final cliente = idOpcionalReceber(a['cd_cliente']);
  if (cliente != idOpcionalReceber(b['cd_cliente'])) {
    return false;
  }
  if (cliente != null) {
    return true;
  }
  final venda = idOpcionalReceber(a['cd_venda']);
  return venda != null && venda == idOpcionalReceber(b['cd_venda']);
}

void validarTitulosReceber(List<VendaRow> rows, DateTime data) {
  if (rows.isEmpty || rows.length > 500) {
    throw const FormatException('Selecione de 1 a 500 títulos.');
  }
  final ids = <int>{};
  for (final row in rows) {
    final id = idVenda(row['cd_conta_receber']);
    final emissao = DateTime.tryParse(row['dt_emissao'].toString());
    if (id <= 0 ||
        !ids.add(id) ||
        !tituloRecebivel(row) ||
        !mesmoGrupoReceber(rows.first, row) ||
        emissao == null ||
        data.isBefore(DateTime.utc(emissao.year, emissao.month, emissao.day))) {
      throw const FormatException(
        'Título encerrado, repetido, de outro cliente/venda ou com data inválida.',
      );
    }
  }
  if (data.isAfter(hojeCompra())) {
    throw const FormatException('A data do recebimento não pode ser futura.');
  }
}

class BaixaReceber {
  const BaixaReceber({
    required this.titulo,
    required this.saldo,
    required this.principal,
    this.acrescimo = 0,
    this.desconto = 0,
  });
  final int titulo, saldo, principal, acrescimo, desconto;

  int get recebido {
    if (titulo <= 0 ||
        saldo <= 0 ||
        principal <= 0 ||
        principal > saldo ||
        [
          saldo,
          principal,
          acrescimo,
          desconto,
        ].any((v) => v < 0 || v > limiteCentavosCompra)) {
      throw const FormatException(
        'Principal deve ser positivo e não pode exceder o saldo.',
      );
    }
    final total = principal + acrescimo - desconto;
    if (total <= 0 || total > limiteCentavosCompra) {
      throw const FormatException(
        'O valor pago por título precisa ser positivo e válido.',
      );
    }
    return total;
  }

  VendaRow toJson() {
    recebido;
    return {
      'cd_conta_receber': titulo,
      'vl_baixa': valorRpcCompra(principal),
      'vl_acrescimo': valorRpcCompra(acrescimo),
      'vl_desconto': valorRpcCompra(desconto),
    };
  }
}

class FormaReceber {
  const FormaReceber(this.forma, this.conta, this.valor);
  final int forma, conta, valor;
  VendaRow toJson() {
    if (forma <= 0 ||
        conta <= 0 ||
        valor <= 0 ||
        valor > limiteCentavosCompra) {
      throw const FormatException('Informe forma, conta e valor positivo.');
    }
    return {
      'cd_forma_pagamento': forma,
      'cd_conta_financeira': conta,
      'vl_recebido': valorRpcCompra(valor),
    };
  }
}

class TotaisReceber {
  const TotaisReceber(
    this.principal,
    this.acrescimo,
    this.desconto,
    this.recebido,
  );
  final int principal, acrescimo, desconto, recebido;

  factory TotaisReceber.calcular(List<BaixaReceber> baixas) {
    if (baixas.isEmpty || baixas.length > 500) {
      throw const FormatException('Informe de 1 a 500 baixas.');
    }
    var b = BigInt.zero, a = BigInt.zero, d = BigInt.zero, r = BigInt.zero;
    final ids = <int>{};
    final limite = BigInt.from(limiteCentavosCompra);
    for (final linha in baixas) {
      if (!ids.add(linha.titulo)) {
        throw const FormatException('Título repetido.');
      }
      r += BigInt.from(linha.recebido);
      b += BigInt.from(linha.principal);
      a += BigInt.from(linha.acrescimo);
      d += BigInt.from(linha.desconto);
    }
    if ([b, a, d, r].any((v) => v > limite)) {
      throw const FormatException('Total acima do limite monetário.');
    }
    return TotaisReceber(b.toInt(), a.toInt(), d.toInt(), r.toInt());
  }

  void validarFormas(List<FormaReceber> formas) {
    if (formas.isEmpty || formas.length > 50) {
      throw const FormatException('Informe de 1 a 50 formas de pagamento.');
    }
    var soma = BigInt.zero;
    for (final forma in formas) {
      forma.toJson();
      soma += BigInt.from(forma.valor);
    }
    if (soma != BigInt.from(recebido)) {
      throw const FormatException(
        'A soma das formas deve ser igual ao valor pago pelo cliente.',
      );
    }
  }
}

String brlCentavosReceber(int valor) =>
    brlCompra(valorRpcCompra(valor.abs()) * (valor < 0 ? -1 : 1));

int taxaLiquidacaoReceber(String valor, int bruto) {
  final taxa = decimalCompra(valor);
  if (bruto <= 0 || taxa >= bruto) {
    throw const FormatException(
      'A taxa deve ser menor que o valor bruto da forma.',
    );
  }
  return taxa;
}

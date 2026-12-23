import '../compras/compra_model.dart';
import '../empresa/empresa_acesso.dart';

typedef VendaRow = Map<String, dynamic>;

bool vendaGrava(Perfil p) => p != Perfil.consulta;
bool vendaAdmin(Perfil p) => p == Perfil.admin;
bool vendaVeCusto(Perfil p) => p != Perfil.operador;

int idVenda(Object? v) {
  if (v is num && v.isFinite && v == v.truncate()) return v.toInt();
  return int.parse(v.toString());
}

int descontoVenda(int base, String tipo, int valor) {
  if (base < 0 ||
      valor < 0 ||
      !['REAIS', 'PERCENTUAL'].contains(tipo) ||
      (tipo == 'PERCENTUAL' && valor > 10000)) {
    throw const FormatException('Desconto inválido.');
  }
  final d = tipo == 'REAIS'
      ? valor
      : ((BigInt.from(base) * BigInt.from(valor) + BigInt.from(5000)) ~/
                BigInt.from(10000))
            .toInt();
  if (d > base) {
    throw const FormatException('Desconto superior ao valor bruto.');
  }
  return d;
}

class ItemVenda {
  const ItemVenda({
    required this.produto,
    required this.quantidade,
    required this.preco,
    required this.atendimento,
    this.tipoDesconto = 'REAIS',
    this.desconto = 0,
  });
  final int produto, quantidade, preco, desconto;
  final String atendimento, tipoDesconto;

  int get bruto {
    if (produto <= 0 ||
        quantidade < 1 ||
        quantidade > 2147483647 ||
        preco <= 0 ||
        !['ESTOQUE', 'ENCOMENDA'].contains(atendimento)) {
      throw const FormatException(
        'Produto, preço, quantidade ou atendimento inválido.',
      );
    }
    final n = BigInt.from(preco) * BigInt.from(quantidade);
    if (n > BigInt.from(limiteCentavosCompra)) {
      throw const FormatException('Valor do item acima do limite.');
    }
    return n.toInt();
  }

  int get descontoCalculado => descontoVenda(bruto, tipoDesconto, desconto);

  // O preço informado é o preço explicitamente confirmado pelo vendedor.
  // A RPC registra sn_preco_manual; evita alteração do total entre tela e gravação.
  VendaRow toJson() => {
    'cd_produto': produto,
    'qt_produto': quantidade,
    'tp_atendimento': atendimento,
    'vl_preco_unitario': valorRpcCompra(preco),
    'tp_desconto': tipoDesconto,
    'vl_desconto': valorRpcCompra(desconto),
  };
}

class TotaisVenda {
  const TotaisVenda(
    this.bruto,
    this.descontoItens,
    this.desconto,
    this.acrescimo,
    this.total,
  );
  final int bruto, descontoItens, desconto, acrescimo, total;
  factory TotaisVenda.calcular(
    List<ItemVenda> itens,
    String tipo,
    int desconto,
    int acrescimo,
  ) {
    if (itens.isEmpty || itens.length > 500 || acrescimo < 0) {
      throw const FormatException(
        'Informe de 1 a 500 itens e acréscimo válido.',
      );
    }
    var bruto = BigInt.zero;
    var di = BigInt.zero;
    final limite = BigInt.from(limiteCentavosCompra);
    for (final i in itens) {
      bruto += BigInt.from(i.bruto);
      di += BigInt.from(i.descontoCalculado);
    }
    if (bruto > limite) {
      throw const FormatException('Total bruto acima do limite.');
    }
    final base = (bruto - di).toInt();
    final d = descontoVenda(base, tipo, desconto);
    final liquido = base - d;
    final total = BigInt.from(liquido) + BigInt.from(acrescimo);
    if (liquido <= 0 || total > limite) {
      throw const FormatException(
        'A venda deve ter valor líquido positivo e dentro do limite.',
      );
    }
    return TotaisVenda(bruto.toInt(), di.toInt(), d, acrescimo, total.toInt());
  }
}

class ParcelaVenda {
  const ParcelaVenda(this.numero, this.data, this.centavos);
  final int numero, centavos;
  final DateTime? data;
}

// Replica apenas a prévia da fn_cronograma_008. O banco recalcula o plano.
List<ParcelaVenda> parcelasVenda({
  required int total,
  required DateTime data,
  required String condicao,
  required int entrada,
  required int quantidade,
  required String periodicidade,
  DateTime? primeiro,
  List<DateTime>? datas,
}) {
  if (total <= 0 ||
      entrada < 0 ||
      entrada >= total ||
      quantidade < 1 ||
      quantidade > 360) {
    throw const FormatException('Entrada ou quantidade de parcelas inválida.');
  }
  if (condicao == 'AVISTA') {
    if (entrada != 0 ||
        quantidade != 1 ||
        periodicidade != 'AVISTA' ||
        primeiro != null ||
        datas != null) {
      throw const FormatException(
        'À vista exige uma parcela na data da venda.',
      );
    }
    return [ParcelaVenda(1, data, total)];
  }
  final r = <ParcelaVenda>[if (entrada > 0) ParcelaVenda(0, data, entrada)];
  if (condicao == 'FIADO') {
    if (quantidade != 1 ||
        periodicidade != 'SEM_VENCIMENTO' ||
        primeiro != null ||
        datas != null) {
      throw const FormatException('Fiado exige saldo único sem vencimento.');
    }
    return [...r, ParcelaVenda(1, null, total - entrada)];
  }
  if (condicao != 'PARCELADO' ||
      ![
        'SEMANAL',
        'QUINZENAL',
        'MENSAL',
        'PERSONALIZADA',
      ].contains(periodicidade)) {
    throw const FormatException('Condição ou periodicidade inválida.');
  }
  final personalizada = periodicidade == 'PERSONALIZADA';
  if (personalizada
      ? (datas?.length != quantidade || primeiro != null)
      : (primeiro == null || datas != null)) {
    throw const FormatException('Informe os vencimentos do parcelamento.');
  }
  final restante = total - entrada;
  final base = restante ~/ quantidade;
  if (base < 1) {
    throw const FormatException(
      'Quantidade de parcelas superior ao saldo em centavos.',
    );
  }
  DateTime? anterior;
  for (var i = 0; i < quantidade; i++) {
    final venc = personalizada
        ? datas![i]
        : switch (periodicidade) {
            'SEMANAL' => primeiro!.add(Duration(days: 7 * i)),
            'QUINZENAL' => primeiro!.add(Duration(days: 15 * i)),
            _ => mesCompra(primeiro!, i),
          };
    if (venc.isBefore(data) || (anterior != null && !venc.isAfter(anterior))) {
      throw const FormatException(
        'Vencimentos devem ser crescentes e não anteriores à venda.',
      );
    }
    r.add(
      ParcelaVenda(
        i + 1,
        venc,
        i == quantidade - 1 ? restante - base * i : base,
      ),
    );
    anterior = venc;
  }
  return r;
}

String situacaoVenda(String? valor) => switch (valor) {
  'ABERTA' => 'Aberta',
  'ENTREGA_PARCIAL' => 'Entrega parcial',
  'ENTREGUE' => 'Entregue',
  'CANCELADA' => 'Cancelada',
  'PARCIAL' => 'Parcial',
  'QUITADA' => 'Quitada',
  'RENEGOCIADA' => 'Renegociada',
  _ => valor ?? '—',
};

import 'dart:math';

import '../empresa/empresa_acesso.dart';

typedef CompraRow = Map<String, dynamic>;

bool compraPodeGravar(Perfil perfil) => perfil != Perfil.consulta;
bool compraPodeEstornar(Perfil perfil) => perfil == Perfil.admin;

const limiteCentavosCompra = 99999999999999;

int inteiroCompra(String raw, {bool zero = false, int max = 2147483647}) {
  final t = raw.trim();
  final n = int.tryParse(t);
  if (!RegExp(r'^\d+$').hasMatch(t) ||
      n == null ||
      n < (zero ? 0 : 1) ||
      n > max) {
    throw const FormatException(
      'Informe um número inteiro dentro do limite permitido.',
    );
  }
  return n;
}

// Conversão decimal exata para unidades inteiras; nunca arredonda entradas.
int decimalCompra(
  String raw, {
  int casas = 2,
  int inteiros = 12,
  bool vazioZero = false,
}) {
  final t = raw.trim();
  if (vazioZero && t.isEmpty) return 0;
  final r = RegExp('^([0-9]{1,$inteiros})(?:[,.]([0-9]{1,$casas}))?\$')
      .firstMatch(t);
  if (r == null) {
    throw FormatException(
      'Informe um valor não negativo com até $casas casas decimais, sem separador de milhar.',
    );
  }
  return int.parse(r[1]! + (r[2] ?? '').padRight(casas, '0'));
}

String decimalTextoCompra(int unidades, {int casas = 2}) {
  final s = unidades.toString().padLeft(casas + 1, '0');
  return '${s.substring(0, s.length - casas)},${s.substring(s.length - casas)}';
}

num valorRpcCompra(int unidades, {int casas = 2}) =>
    num.parse(decimalTextoCompra(unidades, casas: casas).replaceAll(',', '.'));

int centavosBancoCompra(Object? valor) {
  if (valor == null) return 0;
  final n = num.tryParse(valor.toString());
  if (n == null || !n.isFinite) {
    throw const FormatException('Valor retornado inválido.');
  }
  return decimalCompra(n.toStringAsFixed(2).replaceAll('.', ','));
}

String brlCompra(Object? valor) {
  final n = num.tryParse(valor.toString());
  if (n == null) return '—';
  final p = n.toStringAsFixed(2).split('.');
  return 'R\$ ${p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')},${p[1]}';
}

String? opcionalCompra(String s) => s.trim().isEmpty ? null : s.trim();
String _dois(int n) => n.toString().padLeft(2, '0');

DateTime hojeCompra() {
  final n = DateTime.now().toUtc().subtract(const Duration(hours: 3));
  return DateTime.utc(n.year, n.month, n.day);
}

DateTime dataCompra(String raw) {
  final m = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(raw.trim());
  if (m == null) throw const FormatException('Use DD/MM/AAAA.');
  final d = int.parse(m[1]!), mes = int.parse(m[2]!), a = int.parse(m[3]!);
  final dt = DateTime.utc(a, mes, d);
  if (a < 1900 || dt.year != a || dt.month != mes || dt.day != d) {
    throw const FormatException('Data inválida.');
  }
  return dt;
}

String isoCompra(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${_dois(d.month)}-${_dois(d.day)}';
String textoDataCompra(DateTime d) =>
    '${_dois(d.day)}/${_dois(d.month)}/${d.year.toString().padLeft(4, '0')}';
String exibirDataCompra(Object? s) {
  final d = DateTime.tryParse(s.toString());
  return d == null ? '—' : textoDataCompra(d);
}

DateTime mesCompra(DateTime base, int deslocamento) {
  final m = DateTime.utc(base.year, base.month + deslocamento);
  final ultimo = DateTime.utc(m.year, m.month + 1, 0).day;
  return DateTime.utc(m.year, m.month, min(base.day, ultimo));
}

void validarDataLancamentoCompra(DateTime d, {DateTime? minima}) {
  if (d.isAfter(hojeCompra()) || (minima != null && d.isBefore(minima))) {
    throw const FormatException(
      'Data deve respeitar a data da compra e não pode ser futura.',
    );
  }
}

// UUID v4 gerado localmente com aleatoriedade segura. Uma chave por ação.
String operacaoCompra() {
  final rng = Random.secure();
  final b = List<int>.generate(16, (_) => rng.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

class ItemCompra {
  const ItemCompra(this.produto, this.quantidade, this.custo4);
  final int produto, quantidade, custo4;
  BigInt get brutoExato =>
      (BigInt.from(quantidade) * BigInt.from(custo4) + BigInt.from(50)) ~/
      BigInt.from(100);
  int get bruto {
    if (brutoExato > BigInt.from(limiteCentavosCompra)) {
      throw const FormatException('Total do item acima do limite.');
    }
    return brutoExato.toInt();
  }

  CompraRow toJson() => {
    'cd_produto': produto,
    'qt_produto': quantidade,
    'vl_unitario': valorRpcCompra(custo4, casas: 4),
  };
}

class TotaisCompra {
  const TotaisCompra(
    this.bruto,
    this.desconto,
    this.frete,
    this.acrescimo,
    this.total,
  );
  final int bruto, desconto, frete, acrescimo, total;
  factory TotaisCompra.calcular(
    List<ItemCompra> itens,
    String tipo,
    int informado,
    int frete,
    int acrescimo,
  ) {
    if (itens.isEmpty || itens.length > 500) {
      throw const FormatException('Informe de 1 a 500 itens.');
    }
    if (!['REAIS', 'PERCENTUAL'].contains(tipo) ||
        informado < 0 ||
        frete < 0 ||
        acrescimo < 0) {
      throw const FormatException('Desconto, frete ou acréscimo inválido.');
    }
    final bruto = itens.fold(BigInt.zero, (s, i) => s + i.brutoExato);
    final limite = BigInt.from(limiteCentavosCompra);
    if (bruto <= BigInt.zero || bruto > limite) {
      throw const FormatException('Total bruto inválido.');
    }
    if (tipo == 'PERCENTUAL' && informado > 10000) {
      throw const FormatException('Desconto percentual máximo: 100%.');
    }
    final desc = tipo == 'PERCENTUAL'
        ? (bruto * BigInt.from(informado) + BigInt.from(5000)) ~/
              BigInt.from(10000)
        : BigInt.from(informado);
    final total = bruto - desc + BigInt.from(frete) + BigInt.from(acrescimo);
    if (desc > bruto || total <= BigInt.zero || total > limite) {
      throw const FormatException('Desconto ou total líquido inválido.');
    }
    return TotaisCompra(
      bruto.toInt(),
      desc.toInt(),
      frete,
      acrescimo,
      total.toInt(),
    );
  }
}

class ParcelaCompra {
  const ParcelaCompra(this.data, this.centavos);
  final DateTime data;
  final int centavos;
  CompraRow toJson() => {
    'dt_vencimento': isoCompra(data),
    'vl_parcela': valorRpcCompra(centavos),
  };
}

List<ParcelaCompra> gerarParcelasCompra(
  int total,
  int numero,
  DateTime compra,
  DateTime primeiro, {
  int entrada = 0,
}) {
  if (numero < 1 ||
      numero + (entrada > 0 ? 1 : 0) > 120 ||
      entrada < 0 ||
      entrada >= total ||
      primeiro.isBefore(compra) ||
      total - entrada < numero) {
    throw const FormatException(
      'Confira entrada, vencimento e quantidade de parcelas.',
    );
  }
  final restante = total - entrada;
  final base = restante ~/ numero;
  final sobra = restante % numero;
  return [
    if (entrada > 0) ParcelaCompra(compra, entrada),
    for (var i = 0; i < numero; i++)
      ParcelaCompra(
        mesCompra(primeiro, i),
        base + (i == numero - 1 ? sobra : 0),
      ),
  ];
}

void validarParcelasCompra(
  List<ParcelaCompra> parcelas,
  int total,
  DateTime compra,
) {
  if (parcelas.isEmpty ||
      parcelas.length > 120 ||
      parcelas.any((p) => p.centavos <= 0 || p.data.isBefore(compra))) {
    throw const FormatException(
      'Parcelas devem ser positivas e vencer a partir da data da compra.',
    );
  }
  if (parcelas.fold(BigInt.zero, (s, p) => s + BigInt.from(p.centavos)) !=
      BigInt.from(total)) {
    throw const FormatException(
      'A soma das parcelas deve ser igual ao total da compra.',
    );
  }
}

int totalBaixaCompra(int principal, int acrescimo, int desconto, int saldo) {
  final pago = principal + acrescimo - desconto;
  if (principal <= 0 ||
      principal > saldo ||
      acrescimo < 0 ||
      desconto < 0 ||
      pago <= 0 ||
      pago > limiteCentavosCompra) {
    throw const FormatException(
      'Baixa, acréscimo ou desconto incompatível com o saldo.',
    );
  }
  return pago;
}

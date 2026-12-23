import '../empresa/empresa_acesso.dart';

typedef ProdutoRow = Map<String, dynamic>;

bool produtoPodeEditar(Perfil perfil) => perfil != Perfil.consulta;
bool produtoPodeAdministrar(Perfil perfil) => perfil == Perfil.admin;

String? textoOpcional(String texto) =>
    texto.trim().isEmpty ? null : texto.trim();

num? valorProduto(
  String texto, {
  bool obrigatorio = false,
  bool aceitaZero = false,
}) {
  final t = texto.trim();
  if (t.isEmpty && !obrigatorio) return null;
  if (!RegExp(r'^\d{1,12}([,.]\d{1,2})?$').hasMatch(t)) {
    throw const FormatException(
      'Informe um valor com até duas casas decimais, sem separador de milhar.',
    );
  }
  final n = num.parse(t.replaceAll(',', '.'));
  if ((!aceitaZero && n <= 0) || n < 0 || n > 999999999999.99) {
    throw const FormatException('Valor fora do intervalo permitido.');
  }
  return n;
}

int estoqueMinimoProduto(String texto) {
  final t = texto.trim();
  final n = int.tryParse(t);
  if (n == null || !RegExp(r'^\d+$').hasMatch(t) || n > 2147483647) {
    throw const FormatException('Informe um número inteiro não negativo.');
  }
  return n;
}

String dinheiroProduto(Object? valor) {
  if (valor == null) return '—';
  final n = num.tryParse(valor.toString());
  if (n == null) return '—';
  final p = n.toStringAsFixed(2).split('.');
  return 'R\$ ${p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')},${p[1]}';
}

// A aplicação utiliza o horário de Brasília (UTC-3), independentemente do
// fuso configurado no dispositivo. O banco recebe instantes UTC.
DateTime dataHoraProduto(String texto) {
  final m = RegExp(r'^(\d{2})/(\d{2})/(\d{4}) (\d{2}):(\d{2})$')
      .firstMatch(texto.trim());
  if (m == null) throw const FormatException('Use DD/MM/AAAA HH:MM.');
  final a = int.parse(m[3]!);
  final mes = int.parse(m[2]!);
  final d = int.parse(m[1]!);
  final h = int.parse(m[4]!);
  final min = int.parse(m[5]!);
  final dt = DateTime.utc(a, mes, d, h, min);
  if (a < 1900 ||
      dt.year != a ||
      dt.month != mes ||
      dt.day != d ||
      dt.hour != h ||
      dt.minute != min) {
    throw const FormatException('Data ou horário inválido.');
  }
  return dt.add(const Duration(hours: 3));
}

String exibirDataProduto(Object? valor) {
  if (valor == null) return '—';
  final data = DateTime.tryParse(valor.toString());
  if (data == null) return '—';
  final d = data.toUtc().subtract(const Duration(hours: 3));
  String dois(int n) => n.toString().padLeft(2, '0');
  return '${dois(d.day)}/${dois(d.month)}/${d.year} ${dois(d.hour)}:${dois(d.minute)}';
}

Map<String, dynamic> dadosPrecoProduto({
  required String tipo,
  required String valor,
  required String inicio,
  required String fim,
  required String observacao,
}) {
  if (tipo != 'NORMAL' && tipo != 'PROMOCIONAL') {
    throw const FormatException('Tipo de preço inválido.');
  }
  final dtInicio = inicio.trim().isEmpty ? null : dataHoraProduto(inicio);
  final dtFim = fim.trim().isEmpty ? null : dataHoraProduto(fim);
  if (tipo == 'PROMOCIONAL' &&
      (dtInicio == null || dtFim == null || !dtFim.isAfter(dtInicio))) {
    throw const FormatException(
      'Informe início e fim da promoção; o fim deve ser posterior ao início.',
    );
  }
  if (tipo == 'NORMAL' && dtFim != null) {
    throw const FormatException('Preço normal não possui data final.');
  }
  return {
    'tp_preco': tipo,
    'vl_preco': valorProduto(valor, obrigatorio: true),
    if (dtInicio != null) 'dt_inicio': dtInicio.toIso8601String(),
    'dt_fim': dtFim?.toIso8601String(),
    'ds_observacao': textoOpcional(observacao),
  };
}

bool podeCancelarPreco(ProdutoRow row, DateTime agora) {
  if (row['dt_cancelamento'] != null) return false;
  final campo = row['tp_preco'] == 'NORMAL' ? 'dt_inicio' : 'dt_fim';
  final limite = DateTime.tryParse(row[campo].toString());
  return limite != null && limite.isAfter(agora);
}

String situacaoPreco(ProdutoRow row, Object? vigente, DateTime agora) {
  if (row['dt_cancelamento'] != null) return 'Cancelado';
  if (vigente != null &&
      row['cd_produto_preco'].toString() == vigente.toString()) {
    return 'Em vigor';
  }
  final inicio = DateTime.tryParse(row['dt_inicio'].toString());
  final fim = DateTime.tryParse(row['dt_fim'].toString());
  if (inicio != null && inicio.isAfter(agora)) return 'Agendado';
  if (fim != null && !fim.isAfter(agora)) return 'Encerrado';
  return 'Histórico / sem prioridade';
}

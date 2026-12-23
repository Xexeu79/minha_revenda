import '../compras/compra_model.dart';

int valorFinanceiro(String texto, String tipo) {
  final t = texto.trim();
  final negativo = t.startsWith('-');
  if (negativo && tipo != 'SALDO_INICIAL') {
    throw const FormatException('Informe um valor positivo.');
  }
  final valor = decimalCompra(negativo ? t.substring(1) : t);
  if (valor == 0) {
    throw const FormatException('Valor deve ser diferente de zero.');
  }
  return negativo ? -valor : valor;
}

String rotuloFinanceiro(Object? tipo) => switch (tipo) {
  'CLIENTE' => 'Cliente',
  'FORNECEDOR' => 'Fornecedor',
  'LIQUIDACAO' => 'Liquidação de cartão',
  'CREDITO_DEVOLUCAO' => 'Crédito de devolução',
  'SALDO_INICIAL' => 'Saldo inicial',
  'RECEITA_AVULSA' => 'Receita avulsa',
  'DESPESA_AVULSA' => 'Despesa avulsa',
  'TRANSFERENCIA' => 'Transferência',
  'ESTORNO' => 'Estorno',
  'ATRASADO' => 'Atrasado',
  'SEM_DATA' => 'Sem data',
  'HOJE' => 'Hoje',
  'A_VENCER' => 'A vencer',
  _ => tipo.toString().replaceAll('_', ' '),
};

// Valores monetários de consultas podem ser positivos ou negativos.
int centavosFinanceiro(Object? valor) {
  final n = num.tryParse(valor.toString());
  if (n == null || !n.isFinite) {
    throw const FormatException('Valor financeiro inválido.');
  }
  // A soma de várias operações pode ultrapassar o limite de uma operação.
  return int.parse(n.toStringAsFixed(2).replaceAll('.', ''));
}

class TotaisFinanceiros {
  const TotaisFinanceiros(this.entradas, this.saidas);
  final int entradas, saidas;
  int get liquido => entradas - saidas;

  factory TotaisFinanceiros.deMovimentos(
    Iterable<Map<String, dynamic>> itens,
    String campo,
  ) {
    var entrada = 0;
    var saida = 0;
    for (final item in itens) {
      final v = centavosFinanceiro(item[campo]);
      if (v < 0) {
        saida -= v;
      } else {
        entrada += v;
      }
    }
    return TotaisFinanceiros(entrada, saida);
  }

  factory TotaisFinanceiros.deFluxo(Iterable<Map<String, dynamic>> itens) {
    var entrada = 0;
    var saida = 0;
    for (final item in itens) {
      entrada += centavosFinanceiro(item['vl_entradas_brutas']);
      saida += centavosFinanceiro(item['vl_saidas_brutas']);
    }
    return TotaisFinanceiros(entrada, saida);
  }
}

String mesFinanceiro(Object? data) {
  final d = DateTime.tryParse(data.toString());
  if (d == null) return 'Sem data';
  return '${d.month.toString().padLeft(2, '0')}/${d.year}';
}

bool podeEstornarFinanceiro(Map<String, dynamic> movimento) =>
    movimento['sn_estornado'] == false &&
    [
      'SALDO_INICIAL',
      'RECEITA_AVULSA',
      'DESPESA_AVULSA',
      'TRANSFERENCIA',
    ].contains(movimento['tp_movimento']);

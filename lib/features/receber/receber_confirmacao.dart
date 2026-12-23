import '../vendas/venda_model.dart';

/// Executa a chamada apenas uma vez. Se a resposta falhar, consulta o
/// registro persistido pela mesma chave; jamais repete a RPC automaticamente.
/// Ausência de registro ou falha na consulta não provam que houve rollback.
Future<int> executarComConfirmacaoReceber({
  required Future<int> Function() executar,
  required Future<int?> Function() consultar,
}) async {
  try {
    final id = await executar();
    if (id <= 0) {
      throw StateError('Identificador de operação inválido.');
    }
    return id;
  } catch (erro, stack) {
    int? id;
    try {
      id = await consultar();
    } catch (_) {
      // Preserva a causa original e deixa o resultado incerto.
    }
    if (id != null && id > 0) {
      return id;
    }
    Error.throwWithStackTrace(erro, stack);
  }
}

/// Identifica exatamente a operação que precisa ser conferida no histórico.
class AcaoReceberPendente {
  const AcaoReceberPendente({
    required this.recebimento,
    required this.chave,
    this.forma,
  });

  final int recebimento;
  final String chave;
  final int? forma;

  bool confirmadaNoDetalhe(VendaRow detalhe) {
    if (detalhe['cd_recebimento'] != recebimento || chave.isEmpty) {
      return false;
    }
    if (forma == null) {
      final estorno = detalhe['estorno'];
      return estorno is Map &&
          estorno['cd_recebimento'] == recebimento &&
          estorno['cd_recebimento_estorno'] != null &&
          estorno['cd_operacao'] == chave;
    }
    final formas = detalhe['formas'];
    if (formas is! List) {
      return false;
    }
    return formas.any(
      (f) =>
          f is Map &&
          f['cd_recebimento'] == recebimento &&
          f['cd_recebimento_forma'] == forma &&
          f['cd_recebimento_liquidacao'] != null &&
          f['cd_operacao_liquidacao'] == chave,
    );
  }
}

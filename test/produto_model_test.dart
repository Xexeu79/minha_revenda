import 'package:flutter_test/flutter_test.dart';
import 'package:minha_revenda/features/empresa/empresa_acesso.dart';
import 'package:minha_revenda/features/produtos/produto_model.dart';

void main() {
  test('perfis comerciais e administração', () {
    expect(produtoPodeEditar(Perfil.admin), isTrue);
    expect(produtoPodeEditar(Perfil.operador), isTrue);
    expect(produtoPodeEditar(Perfil.consulta), isFalse);
    expect(produtoPodeAdministrar(Perfil.operador), isFalse);
    expect(produtoPodeAdministrar(Perfil.admin), isTrue);
  });

  test('valores monetários aceitam vírgula e centavos', () {
    expect(valorProduto('129,90'), 129.90);
    expect(valorProduto('0,01'), 0.01);
    expect(valorProduto(''), isNull);
    expect(valorProduto('0', aceitaZero: true), 0);
    expect(dinheiroProduto(1234.5), 'R\$ 1.234,50');
  });

  test('valores inválidos, milhar, negativos e frações de centavo', () {
    for (final valor in [
      '0',
      '-1',
      '1,999',
      '1.234,50',
      '1000000000000',
      'NaN',
      '1e3',
    ]) {
      expect(() => valorProduto(valor), throwsFormatException);
    }
    expect(() => valorProduto('', obrigatorio: true), throwsFormatException);
  });

  test('estoque mínimo corresponde a inteiro PostgreSQL', () {
    expect(estoqueMinimoProduto('0'), 0);
    expect(estoqueMinimoProduto('100'), 100);
    for (final v in ['-1', '1,2', '', '2147483648']) {
      expect(() => estoqueMinimoProduto(v), throwsFormatException);
    }
  });

  test('data local de Brasília é convertida em UTC', () {
    expect(
      dataHoraProduto('23/12/2026 23:30'),
      DateTime.utc(2026, 12, 24, 2, 30),
    );
    expect(exibirDataProduto('2026-12-24T02:30:00Z'), '23/12/2026 23:30');
    expect(() => dataHoraProduto('31/02/2026 12:00'), throwsFormatException);
    expect(() => dataHoraProduto('23/12/2026 24:00'), throwsFormatException);
  });

  test('normal imediato não envia data de início para o banco', () {
    final dados = dadosPrecoProduto(
      tipo: 'NORMAL',
      valor: '119,90',
      inicio: '',
      fim: '',
      observacao: '',
    );
    expect(dados.containsKey('dt_inicio'), isFalse);
    expect(dados['dt_fim'], isNull);
    expect(dados['vl_preco'], 119.90);
  });

  test('promoção exige início e fim exclusivo posterior', () {
    final dados = dadosPrecoProduto(
      tipo: 'PROMOCIONAL',
      valor: '89,90',
      inicio: '23/12/2026 12:00',
      fim: '24/12/2026 12:00',
      observacao: 'Natal',
    );
    expect(dados['dt_inicio'], '2026-12-23T15:00:00.000Z');
    expect(dados['dt_fim'], '2026-12-24T15:00:00.000Z');
    expect(
      () => dadosPrecoProduto(
        tipo: 'PROMOCIONAL',
        valor: '89,90',
        inicio: '23/12/2026 12:00',
        fim: '23/12/2026 12:00',
        observacao: '',
      ),
      throwsFormatException,
    );
    expect(
      () => dadosPrecoProduto(
        tipo: 'NORMAL',
        valor: '89,90',
        inicio: '',
        fim: '23/12/2026 12:00',
        observacao: '',
      ),
      throwsFormatException,
    );
  });

  test('cancelamento e situação respeitam vigência e histórico', () {
    final agora = DateTime.utc(2026, 12, 23, 15);
    final normal = <String, dynamic>{
      'tp_preco': 'NORMAL',
      'cd_produto_preco': 1,
      'dt_inicio': '2026-12-23T15:00:00Z',
    };
    final futuro = <String, dynamic>{
      ...normal,
      'dt_inicio': '2026-12-24T15:00:00Z',
    };
    final promocao = <String, dynamic>{
      ...normal,
      'tp_preco': 'PROMOCIONAL',
      'dt_fim': '2026-12-24T15:00:00Z',
    };
    expect(podeCancelarPreco(normal, agora), isFalse);
    expect(podeCancelarPreco(futuro, agora), isTrue);
    expect(podeCancelarPreco(promocao, agora), isTrue);
    expect(
      podeCancelarPreco({...promocao, 'dt_fim': '2026-12-23T15:00:00Z'}, agora),
      isFalse,
    );
    expect(
      podeCancelarPreco({
        ...promocao,
        'dt_cancelamento': agora.toIso8601String(),
      }, agora),
      isFalse,
    );
    expect(situacaoPreco(normal, 1, agora), 'Em vigor');
    expect(situacaoPreco(futuro, null, agora), 'Agendado');
  });
}

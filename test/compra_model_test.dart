import 'package:flutter_test/flutter_test.dart';
import 'package:minha_revenda/features/compras/compra_model.dart';
import 'package:minha_revenda/features/empresa/empresa_acesso.dart';

void main() {
  test('perfis de compras e estornos', () {
    expect(compraPodeGravar(Perfil.admin), isTrue);
    expect(compraPodeGravar(Perfil.operador), isTrue);
    expect(compraPodeGravar(Perfil.consulta), isFalse);
    expect(compraPodeEstornar(Perfil.admin), isTrue);
    expect(compraPodeEstornar(Perfil.operador), isFalse);
  });

  test('converte centavos e quatro casas sem arredondar entradas', () {
    expect(decimalCompra('149,90'), 14990);
    expect(decimalCompra('0,01'), 1);
    expect(decimalCompra('1.2345', casas: 4, inteiros: 10), 12345);
    expect(decimalTextoCompra(12345, casas: 4), '1,2345');
    expect(valorRpcCompra(14990), 149.90);
    expect(decimalCompra('', vazioZero: true), 0);
    for (final s in [
      '-1',
      '1,001',
      '1.234,50',
      '1e3',
      'NaN',
      '1000000000000',
    ]) {
      expect(() => decimalCompra(s), throwsFormatException);
    }
  });

  test('quantidade inteira positiva e limites', () {
    expect(inteiroCompra('2'), 2);
    expect(inteiroCompra('0', zero: true), 0);
    for (final s in ['0', '1,5', '-1', '2147483648', '']) {
      expect(() => inteiroCompra(s), throwsFormatException);
    }
  });

  test('bruto arredonda cada item como PostgreSQL', () {
    expect(const ItemCompra(1, 3, 12345).bruto, 370);
    expect(const ItemCompra(1, 1, 10050).bruto, 101);
    expect(const ItemCompra(1, 1, 10049).bruto, 100);
  });

  test('total em reais e percentual com frete e acréscimo', () {
    final itens = [const ItemCompra(1, 3, 800000), const ItemCompra(2, 1, 0)];
    final real = TotaisCompra.calcular(itens, 'REAIS', 1000, 500, 200);
    expect(real.bruto, 24000);
    expect(real.total, 23700);
    final pc = TotaisCompra.calcular(itens, 'PERCENTUAL', 1000, 500, 200);
    expect(pc.desconto, 2400);
    expect(pc.total, 22300);
    expect(
      () => TotaisCompra.calcular(itens, 'PERCENTUAL', 10001, 0, 0),
      throwsFormatException,
    );
    expect(
      () =>
          TotaisCompra.calcular([const ItemCompra(1, 1, 0)], 'REAIS', 0, 0, 0),
      throwsFormatException,
    );
  });

  test('protege o limite monetário com BigInt', () {
    expect(
      () => TotaisCompra.calcular(
        [const ItemCompra(1, 2147483647, 99999999999999)],
        'REAIS',
        0,
        0,
        0,
      ),
      throwsFormatException,
    );
  });

  test('datas estritas, vencimento mensal e ajuste fevereiro', () {
    final jan = dataCompra('31/01/2027');
    expect(isoCompra(jan), '2027-01-31');
    expect(textoDataCompra(mesCompra(jan, 1)), '28/02/2027');
    expect(textoDataCompra(mesCompra(jan, 2)), '31/03/2027');
    expect(() => dataCompra('31/02/2027'), throwsFormatException);
  });

  test('parcelamento com entrada e distribuição exata de centavos', () {
    final d = DateTime.utc(2026, 12, 23);
    final parcelas = gerarParcelasCompra(
      10000,
      3,
      d,
      DateTime.utc(2027, 1, 23),
      entrada: 1000,
    );
    expect(parcelas.map((p) => p.centavos).toList(), [1000, 3000, 3000, 3000]);
    final p2 = gerarParcelasCompra(10000, 3, d, d);
    expect(p2.map((p) => p.centavos).toList(), [3333, 3333, 3334]);
    validarParcelasCompra(p2, 10000, d);
    expect(() => validarParcelasCompra(p2, 10001, d), throwsFormatException);
    expect(() => gerarParcelasCompra(1, 2, d, d), throwsFormatException);
  });

  test('baixa parcial, juros e desconto não ultrapassam saldo', () {
    expect(totalBaixaCompra(5000, 200, 100, 10000), 5100);
    expect(() => totalBaixaCompra(10001, 0, 0, 10000), throwsFormatException);
    expect(() => totalBaixaCompra(100, 0, 100, 100), throwsFormatException);
  });

  test('UUID v4 de operação tem formato correto e chaves distintas', () {
    final a = operacaoCompra(), b = operacaoCompra();
    expect(
      a,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
    expect(a, isNot(b));
  });
}

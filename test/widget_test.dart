import 'package:flutter_test/flutter_test.dart';
import 'package:minha_revenda/main.dart';
import 'package:minha_revenda/core/app_config.dart';
import 'package:minha_revenda/features/empresa/empresa_acesso.dart';
import 'package:minha_revenda/features/home/home_screen.dart';

void main() {
  testWidgets('Sem credenciais, exibe configuração necessária', (tester) async {
    await tester.pumpWidget(const MinhaRevendaApp());
    expect(find.text('Minha Revenda'), findsOneWidget);
    expect(find.text('Configuração necessária'), findsOneWidget);
  });

  test('Chave secreta e URL HTTP nunca são aceitas', () {
    expect(
      const AppConfig(
        url: 'https://example.supabase.co',
        publishableKey: 'sb_secret_test',
      ).isValid,
      isFalse,
    );
    expect(
      const AppConfig(
        url: 'http://example.supabase.co',
        publishableKey: 'sb_publishable_test',
      ).isValid,
      isFalse,
    );
    expect(
      const AppConfig(
        url: 'https://example.supabase.co',
        publishableKey: 'sb_publishable_test',
      ).isValid,
      isTrue,
    );
  });

  test('Perfis desconhecidos não concedem acesso', () {
    expect(Perfil.fromCodigo('ADMIN'), Perfil.admin);
    expect(Perfil.fromCodigo('OPERADOR'), Perfil.operador);
    expect(Perfil.fromCodigo('CONSULTA'), Perfil.consulta);
    expect(Perfil.fromCodigo('OUTRO'), isNull);
  });

  test('Indicadores usam os valores reais da resposta JSON', () {
    final d = DashboardOperacional.fromJson({
      'vendas': {'qt_vendas_registradas': 5, 'vl_vendas_registradas': 150.25},
      'posicao_atual': {'qt_vendas_pendentes': 2, 'qt_produtos_reposicao': 1},
    });
    expect(d.vendas, 5);
    expect(d.valor, 150.25);
    expect(d.pendentes, 2);
    expect(d.reposicao, 1);
  });
}

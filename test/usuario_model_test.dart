import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_revenda/features/empresa/empresa_acesso.dart';
import 'package:minha_revenda/features/usuarios/usuario_model.dart';
import 'package:minha_revenda/features/usuarios/usuario_screen.dart';

const administrador = '00000000-0000-4000-8000-000000000001';
const outro = '00000000-0000-4000-8000-000000000002';

Map<String, dynamic> registro({
  String id = outro,
  bool vinculo = true,
  bool usuario = true,
}) => {
  'cd_usuario': id,
  'nm_usuario': 'Operador de teste',
  'ds_email': 'teste@example.invalid',
  'tp_perfil': 'OPERADOR',
  'sn_vinculo_ativo': vinculo,
  'sn_usuario_ativo': usuario,
};

void main() {
  test('Somente ADMIN administra usuarios', () {
    expect(podeAdministrarUsuarios(Perfil.admin), isTrue);
    expect(podeAdministrarUsuarios(Perfil.operador), isFalse);
    expect(podeAdministrarUsuarios(Perfil.consulta), isFalse);
  });

  test('UUID aceita espacos externos mas rejeita codigo invalido', () {
    expect(uuidUsuario(' $outro '), outro);
    expect(() => uuidUsuario('usuario'), throwsFormatException);
    expect(() => uuidUsuario(''), throwsFormatException);
  });

  test('Email e nome precisam ser validos e dentro dos limites', () {
    expect(emailUsuario(' teste@example.invalid '), 'teste@example.invalid');
    expect(nomeUsuario(' Teste '), 'Teste');
    expect(() => emailUsuario('invalido'), throwsFormatException);
    expect(() => emailUsuario('a b@example.invalid'), throwsFormatException);
    expect(() => nomeUsuario(' '), throwsFormatException);
    expect(
      () => nomeUsuario(List.filled(121, 'a').join()),
      throwsFormatException,
    );
  });

  test('Novo vinculo envia apenas empresa, UUID, email, nome e perfil', () {
    final novo = NovoVinculo.validar(
      codigo: outro,
      email: 'teste@example.invalid',
      nome: 'Teste',
      perfil: Perfil.consulta,
    );
    expect(novo.parametros(91), {
      'p_empresa': 91,
      'p_usuario': outro,
      'p_email': 'teste@example.invalid',
      'p_nome': 'Teste',
      'p_perfil': 'CONSULTA',
    });
  });

  test('Lista identifica o perfil, o usuario e o vinculo', () {
    final usuarios = lerVinculos({
      'cd_empresa': 91,
      'usuarios': [registro()],
    }, 91);
    expect(usuarios.single.codigo, outro);
    expect(usuarios.single.perfil, Perfil.operador);
    expect(usuarios.single.acessoAtivo, isTrue);
    expect(usuarios.single.proprio(administrador), isFalse);
  });

  test(
    'Lista rejeita empresa divergente, campos ausentes e perfil invalido',
    () {
      expect(
        () => lerVinculos({'cd_empresa': 92, 'usuarios': []}, 91),
        throwsFormatException,
      );
      expect(() => lerVinculos({'cd_empresa': 91}, 91), throwsFormatException);
      expect(
        () => VinculoUsuario.fromJson(registro()..['tp_perfil'] = 'ROOT'),
        throwsFormatException,
      );
      expect(
        () =>
            VinculoUsuario.fromJson(registro()..['sn_vinculo_ativo'] = 'true'),
        throwsFormatException,
      );
    },
  );

  test('Lista rejeita vinculo duplicado', () {
    expect(
      () => lerVinculos({
        'cd_empresa': 91,
        'usuarios': [registro(), registro()],
      }, 91),
      throwsFormatException,
    );
  });

  test('Vinculo inativo nao equivale a usuario global inativo', () {
    final local = VinculoUsuario.fromJson(registro(vinculo: false));
    final global = VinculoUsuario.fromJson(registro(usuario: false));
    expect(local.acessoAtivo, isFalse);
    expect(local.usuarioAtivo, isTrue);
    expect(global.acessoAtivo, isFalse);
    expect(global.vinculoAtivo, isTrue);
    expect(
      VinculoUsuario.fromJson(registro()..['ds_email'] = null).email,
      isNull,
    );
  });

  test('Alteracao envia perfil e estado anteriores contra edicao obsoleta', () {
    final usuario = VinculoUsuario.fromJson(registro());
    final alteracao = AlteracaoVinculo.validar(
      original: usuario,
      perfil: Perfil.consulta,
      ativo: false,
      administrador: administrador,
    );
    expect(alteracao.mudou, isTrue);
    expect(alteracao.parametros(91), {
      'p_empresa': 91,
      'p_usuario': outro,
      'p_perfil': 'CONSULTA',
      'p_ativo': false,
      'p_perfil_anterior': 'OPERADOR',
      'p_ativo_anterior': true,
    });
  });

  test(
    'Nao permite alterar proprio vinculo ou reativar usuario global inativo',
    () {
      final usuario = VinculoUsuario.fromJson(registro(id: administrador));
      expect(
        () => AlteracaoVinculo.validar(
          original: usuario,
          perfil: Perfil.consulta,
          ativo: false,
          administrador: administrador,
        ),
        throwsFormatException,
      );
      final inativo = VinculoUsuario.fromJson(registro(usuario: false));
      expect(
        () => AlteracaoVinculo.validar(
          original: inativo,
          perfil: Perfil.operador,
          ativo: true,
          administrador: administrador,
        ),
        throwsFormatException,
      );
    },
  );

  test('Alteracao sem mudanca nao necessita enviar RPC', () {
    final usuario = VinculoUsuario.fromJson(registro());
    final alteracao = AlteracaoVinculo.validar(
      original: usuario,
      perfil: Perfil.operador,
      ativo: true,
      administrador: administrador,
    );
    expect(alteracao.mudou, isFalse);
  });

  testWidgets('Cartao do proprio usuario nao oferece editar', (tester) async {
    final usuario = VinculoUsuario.fromJson(registro(id: administrador));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CartaoVinculoUsuario(
            usuario: usuario,
            administrador: administrador,
            onEditar: () {},
          ),
        ),
      ),
    );
    expect(find.text('Seu vínculo — não editável.'), findsOneWidget);
    expect(find.text('Editar vínculo'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cartao em 320px permite editar outro vinculo inativo', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var editou = false;
    final usuario = VinculoUsuario.fromJson(registro(vinculo: false));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: CartaoVinculoUsuario(
              usuario: usuario,
              administrador: administrador,
              onEditar: () => editou = true,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Vínculo inativo'), findsOneWidget);
    await tester.tap(find.text('Editar vínculo'));
    expect(editou, isTrue);
    expect(tester.takeException(), isNull);
  });
}

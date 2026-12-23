import 'package:flutter_test/flutter_test.dart';
import 'package:minha_revenda/features/cadastros/cadastro_model.dart';
import 'package:minha_revenda/features/empresa/empresa_acesso.dart';

CampoCadastro campo(CadastroTipo tipo, String coluna) =>
    tipo.campos.firstWhere((c) => c.coluna == coluna);

void main() {
  test('Modelo usa as quatro tabelas e as chaves da migration 002', () {
    expect(CadastroTipo.values.map((t) => t.tabela), [
      'cliente',
      'fornecedor',
      'marca',
      'categoria',
    ]);
    expect(CadastroTipo.cliente.selectColumns, contains('vl_limite_credito'));
    expect(CadastroTipo.categoria.selectColumns, contains('ds_categoria'));
    expect(CadastroTipo.fornecedor.selectColumns, contains('nr_cpf_cnpj'));
  });

  test('Normaliza documento, telefone, CEP e UF sem alterar o significado', () {
    final tipo = CadastroTipo.cliente;
    expect(
      normalizarCampo(campo(tipo, 'nr_cpf'), '123.456.789-00'),
      '12345678900',
    );
    expect(
      normalizarCampo(campo(tipo, 'nr_whatsapp'), '+55 (38) 99999-0000'),
      '5538999990000',
    );
    expect(normalizarCampo(campo(tipo, 'nr_cep'), '39400-000'), '39400000');
    expect(normalizarCampo(campo(tipo, 'sg_uf'), 'mg'), 'MG');
    expect(validarCampo(campo(tipo, 'nr_cpf'), 'abc12345678900'), isNotNull);
    expect(validarCampo(campo(tipo, 'sg_uf'), 'XX'), isNotNull);
    expect(validarCampo(campo(tipo, 'nr_whatsapp'), '038999990000'), isNotNull);
  });

  test('Data inválida é rejeitada e data válida é serializada ISO', () {
    final field = campo(CadastroTipo.cliente, 'dt_nascimento');
    expect(validarCampo(field, '31/02/2000'), isNotNull);
    expect(validarCampo(field, '29/02/2023'), isNotNull);
    expect(normalizarCampo(field, '29/02/2024'), '2024-02-29');
    expect(exibirCampo(field, '2024-02-29'), '29/02/2024');
  });

  test('Limite nulo é distinto de zero; valores negativos não são aceitos', () {
    final field = campo(CadastroTipo.cliente, 'vl_limite_credito');
    expect(normalizarCampo(field, ''), isNull);
    expect(normalizarCampo(field, '0,00'), 0);
    expect(normalizarCampo(field, '150,25'), 150.25);
    expect(validarCampo(field, '-1'), isNotNull);
    expect(validarCampo(field, '1,001'), isNotNull);
  });

  test(
    'Operador não envia campos administrativos mesmo se recebidos na tela',
    () {
      final data = montarAlteracoes(
        tipo: CadastroTipo.cliente,
        perfil: Perfil.operador,
        entradas: {'nm_cliente': 'Cliente teste', 'vl_limite_credito': '100'},
        original: {
          'nm_cliente': 'Nome antigo',
          'vl_limite_credito': 50,
          'sn_ativo': true,
        },
        ativo: false,
      );
      expect(data, {'nm_cliente': 'Cliente teste'});
    },
  );

  test(
    'Administrador pode retirar limite e inativar sem reenviar campos intactos',
    () {
      final data = montarAlteracoes(
        tipo: CadastroTipo.cliente,
        perfil: Perfil.admin,
        entradas: {'nm_cliente': 'Cliente', 'vl_limite_credito': ''},
        original: {
          'nm_cliente': 'Cliente',
          'vl_limite_credito': 50,
          'sn_ativo': true,
        },
        ativo: false,
      );
      expect(data, {'vl_limite_credito': null, 'sn_ativo': false});
    },
  );

  test('Consulta não grava e chaves não podem entrar no payload', () {
    expect(
      () => montarAlteracoes(
        tipo: CadastroTipo.marca,
        perfil: Perfil.consulta,
        entradas: {'nm_marca': 'Teste'},
      ),
      throwsStateError,
    );
    final data = montarAlteracoes(
      tipo: CadastroTipo.marca,
      perfil: Perfil.admin,
      entradas: {
        'nm_marca': 'Teste',
        'cd_empresa': '999',
        'cd_marca': '10',
        'sn_ativo': 'false',
      },
    );
    expect(data, {'nm_marca': 'Teste'});
  });
}

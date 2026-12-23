import '../empresa/empresa_acesso.dart';

enum CampoTipo {
  texto,
  cpf,
  documento,
  telefone,
  whatsapp,
  email,
  nascimento,
  cep,
  uf,
  numeroEndereco,
  dinheiro,
  observacao,
}

class CampoCadastro {
  const CampoCadastro(
    this.coluna,
    this.rotulo, {
    this.tipo = CampoTipo.texto,
    this.obrigatorio = false,
  });
  final String coluna;
  final String rotulo;
  final CampoTipo tipo;
  final bool obrigatorio;
}

const camposEndereco = [
  CampoCadastro('nr_cep', 'CEP', tipo: CampoTipo.cep),
  CampoCadastro('ds_endereco', 'Endereço'),
  CampoCadastro('nr_endereco', 'Número', tipo: CampoTipo.numeroEndereco),
  CampoCadastro('ds_complemento', 'Complemento'),
  CampoCadastro('nm_bairro', 'Bairro'),
  CampoCadastro('nm_cidade', 'Cidade'),
  CampoCadastro('sg_uf', 'UF', tipo: CampoTipo.uf),
];

const camposContato = [
  CampoCadastro('nr_telefone', 'Telefone', tipo: CampoTipo.telefone),
  CampoCadastro(
    'nr_whatsapp',
    'WhatsApp com DDI e DDD',
    tipo: CampoTipo.whatsapp,
  ),
  CampoCadastro('ds_email', 'E-mail', tipo: CampoTipo.email),
];

enum CadastroTipo {
  cliente('cliente', 'cd_cliente', 'nm_cliente', 'Clientes', 'Cliente', [
    CampoCadastro('nm_cliente', 'Nome completo', obrigatorio: true),
    CampoCadastro('nr_cpf', 'CPF', tipo: CampoTipo.cpf),
    ...camposContato,
    CampoCadastro(
      'dt_nascimento',
      'Data de nascimento',
      tipo: CampoTipo.nascimento,
    ),
    ...camposEndereco,
    CampoCadastro(
      'vl_limite_credito',
      'Limite de crédito (R\$)',
      tipo: CampoTipo.dinheiro,
    ),
    CampoCadastro('ds_observacao', 'Observações', tipo: CampoTipo.observacao),
  ]),
  fornecedor(
    'fornecedor',
    'cd_fornecedor',
    'nm_fornecedor',
    'Fornecedores',
    'Fornecedor',
    [
      CampoCadastro('nm_fornecedor', 'Nome / razão social', obrigatorio: true),
      CampoCadastro('nm_fantasia', 'Nome fantasia'),
      CampoCadastro('nr_cpf_cnpj', 'CPF / CNPJ', tipo: CampoTipo.documento),
      CampoCadastro('nm_contato', 'Pessoa de contato'),
      ...camposContato,
      CampoCadastro('ds_site', 'Site'),
      ...camposEndereco,
      CampoCadastro('ds_observacao', 'Observações', tipo: CampoTipo.observacao),
    ],
  ),
  marca('marca', 'cd_marca', 'nm_marca', 'Marcas', 'Marca', [
    CampoCadastro('nm_marca', 'Nome da marca', obrigatorio: true),
    CampoCadastro('ds_observacao', 'Observações', tipo: CampoTipo.observacao),
  ]),
  categoria(
    'categoria',
    'cd_categoria',
    'nm_categoria',
    'Categorias',
    'Categoria',
    [
      CampoCadastro('nm_categoria', 'Nome da categoria', obrigatorio: true),
      CampoCadastro('ds_categoria', 'Descrição', tipo: CampoTipo.observacao),
    ],
  );

  const CadastroTipo(
    this.tabela,
    this.chave,
    this.nome,
    this.plural,
    this.singular,
    this.campos,
  );
  final String tabela;
  final String chave;
  final String nome;
  final String plural;
  final String singular;
  final List<CampoCadastro> campos;

  String get selectColumns => [
    chave,
    'cd_empresa',
    'sn_ativo',
    'dt_alteracao',
    ...campos.map((c) => c.coluna),
  ].join(',');
}

enum FiltroSituacao { ativos, inativos, todos }

bool podeEditar(Perfil perfil) =>
    perfil == Perfil.admin || perfil == Perfil.operador;
bool podeAdministrar(Perfil perfil) => perfil == Perfil.admin;

const ufs = [
  'AC',
  'AL',
  'AP',
  'AM',
  'BA',
  'CE',
  'DF',
  'ES',
  'GO',
  'MA',
  'MT',
  'MS',
  'MG',
  'PA',
  'PB',
  'PR',
  'PE',
  'PI',
  'RJ',
  'RN',
  'RS',
  'RO',
  'RR',
  'SC',
  'SP',
  'SE',
  'TO',
];

String _digits(String value) => value.replaceAll(RegExp(r'[^0-9]'), '');

String? validarCampo(CampoCadastro campo, String raw) {
  final value = raw.trim();
  if (value.isEmpty) {
    return campo.obrigatorio ? 'Campo obrigatório.' : null;
  }
  final digits = _digits(value);
  switch (campo.tipo) {
    case CampoTipo.cpf:
    case CampoTipo.documento:
      if (!RegExp(r'^[0-9.\-/ ]+$').hasMatch(value) ||
          (digits.length != 11 &&
              (campo.tipo != CampoTipo.documento || digits.length != 14))) {
        return campo.tipo == CampoTipo.cpf
            ? 'Informe um CPF com 11 dígitos.'
            : 'Informe um CPF (11) ou CNPJ (14 dígitos).';
      }
      break;
    case CampoTipo.telefone:
    case CampoTipo.whatsapp:
      if (!RegExp(r'^[0-9()+. \-]+$').hasMatch(value)) {
        return 'Informe somente números e separadores de telefone.';
      }
      if (campo.tipo == CampoTipo.whatsapp) {
        if (!RegExp(r'^[1-9][0-9]{9,14}$').hasMatch(digits)) {
          return 'Informe DDI e DDD (10 a 15 dígitos), sem zero inicial.';
        }
      } else if (digits.length < 8 || digits.length > 15) {
        return 'Informe 8 a 15 dígitos.';
      }
      break;
    case CampoTipo.cep:
      if (!RegExp(r'^[0-9\- ]+$').hasMatch(value) || digits.length != 8) {
        return 'Informe um CEP com 8 dígitos.';
      }
      break;
    case CampoTipo.uf:
      if (!ufs.contains(value.toUpperCase())) {
        return 'Informe uma UF válida.';
      }
      break;
    case CampoTipo.numeroEndereco:
      if (value.length > 20) {
        return 'Use até 20 caracteres.';
      }
      break;
    case CampoTipo.email:
      if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) {
        return 'Informe um e-mail válido.';
      }
      break;
    case CampoTipo.nascimento:
      final match = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(value);
      if (match == null) {
        return 'Use DD/MM/AAAA.';
      }
      final d = int.parse(match[1]!);
      final m = int.parse(match[2]!);
      final y = int.parse(match[3]!);
      final date = DateTime.utc(y, m, d);
      if (y < 1 || date.year != y || date.month != m || date.day != d) {
        return 'Informe uma data válida.';
      }
      break;
    case CampoTipo.dinheiro:
      if (!RegExp(r'^\d{1,12}([,.]\d{1,2})?$').hasMatch(value)) {
        return 'Informe um valor não negativo, sem separador de milhar.';
      }
      break;
    case CampoTipo.texto:
    case CampoTipo.observacao:
      break;
  }
  return null;
}

Object? normalizarCampo(CampoCadastro campo, String raw) {
  final value = raw.trim();
  final error = validarCampo(campo, value);
  if (error != null) {
    throw FormatException(error);
  }
  if (value.isEmpty) {
    return null;
  }
  switch (campo.tipo) {
    case CampoTipo.cpf:
    case CampoTipo.documento:
    case CampoTipo.telefone:
    case CampoTipo.whatsapp:
    case CampoTipo.cep:
      return _digits(value);
    case CampoTipo.uf:
      return value.toUpperCase();
    case CampoTipo.nascimento:
      final parts = value.split('/');
      return '${parts[2]}-${parts[1]}-${parts[0]}';
    case CampoTipo.dinheiro:
      return num.parse(value.replaceAll(',', '.'));
    case CampoTipo.texto:
    case CampoTipo.email:
    case CampoTipo.numeroEndereco:
    case CampoTipo.observacao:
      return value;
  }
}

String exibirCampo(CampoCadastro campo, Object? value) {
  if (value == null) {
    return '';
  }
  if (campo.tipo == CampoTipo.nascimento) {
    final parts = value.toString().split('-');
    if (parts.length == 3) {
      return '${parts[2]}/${parts[1]}/${parts[0]}';
    }
  }
  if (campo.tipo == CampoTipo.dinheiro) {
    final parsed = num.tryParse(value.toString());
    if (parsed != null) {
      return parsed.toStringAsFixed(2).replaceAll('.', ',');
    }
  }
  return value.toString();
}

Map<String, dynamic> montarAlteracoes({
  required CadastroTipo tipo,
  required Perfil perfil,
  required Map<String, String> entradas,
  Map<String, dynamic>? original,
  bool? ativo,
}) {
  if (!podeEditar(perfil)) {
    throw StateError('Perfil sem permissão de edição.');
  }
  final dados = <String, dynamic>{};
  for (final campo in tipo.campos) {
    if (campo.tipo == CampoTipo.dinheiro && !podeAdministrar(perfil)) {
      continue;
    }
    final raw = entradas[campo.coluna];
    if (raw == null) {
      continue;
    }
    if (original != null && raw == exibirCampo(campo, original[campo.coluna])) {
      continue;
    }
    final value = normalizarCampo(campo, raw);
    if (original == null || original[campo.coluna] != value) {
      dados[campo.coluna] = value;
    }
  }
  if (original == null && !dados.containsKey(tipo.nome)) {
    throw const FormatException('Informe o nome.');
  }
  if (original != null &&
      podeAdministrar(perfil) &&
      ativo != null &&
      original['sn_ativo'] != ativo) {
    dados['sn_ativo'] = ativo;
  }
  return dados;
}

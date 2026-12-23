import '../empresa/empresa_acesso.dart';

bool podeAdministrarUsuarios(Perfil perfil) => perfil == Perfil.admin;

String uuidUsuario(String valor) {
  final id = valor.trim().toLowerCase();
  if (!RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')
      .hasMatch(id)) {
    throw const FormatException('Informe o código UUID do usuário.');
  }
  return id;
}

String emailUsuario(String valor) {
  final email = valor.trim();
  if (email.length > 254 || !RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(email)) {
    throw const FormatException('Informe o e-mail da conta de acesso.');
  }
  return email;
}

String nomeUsuario(String valor) {
  final nome = valor.trim();
  if (nome.isEmpty || nome.runes.length > 120) {
    throw const FormatException('Informe um nome de até 120 caracteres.');
  }
  return nome;
}

class VinculoUsuario {
  const VinculoUsuario({
    required this.codigo,
    required this.nome,
    required this.email,
    required this.perfil,
    required this.vinculoAtivo,
    required this.usuarioAtivo,
  });

  final String codigo, nome;
  final String? email;
  final Perfil perfil;
  final bool vinculoAtivo, usuarioAtivo;

  bool get acessoAtivo => vinculoAtivo && usuarioAtivo;

  bool proprio(String uid) => codigo.toLowerCase() == uid.toLowerCase();

  factory VinculoUsuario.fromJson(Map<String, dynamic> json) {
    final perfil = Perfil.fromCodigo(json['tp_perfil']);
    final nome = json['nm_usuario'];
    final email = json['ds_email'];
    final vinculo = json['sn_vinculo_ativo'];
    final usuario = json['sn_usuario_ativo'];
    if (perfil == null ||
        nome is! String ||
        nome.trim().isEmpty ||
        (email != null && email is! String) ||
        vinculo is! bool ||
        usuario is! bool) {
      throw const FormatException('Vínculo retornado inválido.');
    }
    return VinculoUsuario(
      codigo: uuidUsuario(json['cd_usuario']?.toString() ?? ''),
      nome: nome,
      email: email as String?,
      perfil: perfil,
      vinculoAtivo: vinculo,
      usuarioAtivo: usuario,
    );
  }
}

List<VinculoUsuario> lerVinculos(Object? resposta, int empresa) {
  if (resposta is! Map ||
      resposta['cd_empresa'].toString() != empresa.toString()) {
    throw const FormatException('Empresa da resposta divergente.');
  }
  final linhas = resposta['usuarios'];
  if (linhas is! List) {
    throw const FormatException('Lista de usuários inválida.');
  }
  final codigos = <String>{};
  final usuarios = <VinculoUsuario>[];
  for (final linha in linhas) {
    if (linha is! Map) {
      throw const FormatException('Vínculo retornado inválido.');
    }
    final usuario = VinculoUsuario.fromJson(Map<String, dynamic>.from(linha));
    if (!codigos.add(usuario.codigo)) {
      throw const FormatException('Vínculo duplicado na resposta.');
    }
    usuarios.add(usuario);
  }
  return List<VinculoUsuario>.unmodifiable(usuarios);
}

class NovoVinculo {
  const NovoVinculo._(this.codigo, this.email, this.nome, this.perfil);
  final String codigo, email, nome;
  final Perfil perfil;

  factory NovoVinculo.validar({
    required String codigo,
    required String email,
    required String nome,
    required Perfil perfil,
  }) => NovoVinculo._(
    uuidUsuario(codigo),
    emailUsuario(email),
    nomeUsuario(nome),
    perfil,
  );

  Map<String, dynamic> parametros(int empresa) => {
    'p_empresa': empresa,
    'p_usuario': codigo,
    'p_email': email,
    'p_nome': nome,
    'p_perfil': perfil.codigo,
  };
}

class AlteracaoVinculo {
  const AlteracaoVinculo._(this.original, this.perfil, this.ativo);
  final VinculoUsuario original;
  final Perfil perfil;
  final bool ativo;

  factory AlteracaoVinculo.validar({
    required VinculoUsuario original,
    required Perfil perfil,
    required bool ativo,
    required String administrador,
  }) {
    if (original.proprio(administrador)) {
      throw const FormatException('Não é permitido alterar o próprio vínculo.');
    }
    if (ativo && !original.usuarioAtivo) {
      throw const FormatException('O usuário está globalmente inativo.');
    }
    return AlteracaoVinculo._(original, perfil, ativo);
  }

  bool get mudou => perfil != original.perfil || ativo != original.vinculoAtivo;

  Map<String, dynamic> parametros(int empresa) => {
    'p_empresa': empresa,
    'p_usuario': original.codigo,
    'p_perfil': perfil.codigo,
    'p_ativo': ativo,
    'p_perfil_anterior': original.perfil.codigo,
    'p_ativo_anterior': original.vinculoAtivo,
  };
}

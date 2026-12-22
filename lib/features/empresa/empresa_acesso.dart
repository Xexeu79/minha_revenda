import 'package:supabase_flutter/supabase_flutter.dart';

enum Perfil {
  admin('ADMIN', 'Administrador'),
  operador('OPERADOR', 'Operador'),
  consulta('CONSULTA', 'Consulta');

  const Perfil(this.codigo, this.rotulo);
  final String codigo;
  final String rotulo;

  static Perfil? fromCodigo(Object? codigo) {
    for (final perfil in values) {
      if (perfil.codigo == codigo) return perfil;
    }
    return null;
  }
}

class EmpresaAcesso {
  const EmpresaAcesso({
    required this.codigo,
    required this.nome,
    required this.perfil,
  });

  final int codigo;
  final String nome;
  final Perfil perfil;
}

class EmpresaRepository {
  const EmpresaRepository(this.client);
  final SupabaseClient client;

  Future<List<EmpresaAcesso>> listar(String uid) async {
    // Não confia em uma empresa informada pelo cliente para conceder acesso.
    // As consultas são limitadas pelas políticas RLS já instaladas.
    final vinculos = await client
        .from('usuario_empresa')
        .select('cd_empresa,tp_perfil')
        .eq('cd_usuario', uid);
    final empresas = await client
        .from('empresa')
        .select('cd_empresa,nm_empresa')
        .order('nm_empresa');
    final perfis = <int, Perfil>{};
    for (final vinculo in vinculos) {
      final id = int.tryParse(vinculo['cd_empresa'].toString());
      final perfil = Perfil.fromCodigo(vinculo['tp_perfil']);
      if (id != null && perfil != null) perfis[id] = perfil;
    }
    final resultado = <EmpresaAcesso>[];
    for (final empresa in empresas) {
      final id = int.tryParse(empresa['cd_empresa'].toString());
      final perfil = perfis[id];
      if (id != null && perfil != null) {
        resultado.add(
          EmpresaAcesso(
            codigo: id,
            nome: empresa['nm_empresa'].toString(),
            perfil: perfil,
          ),
        );
      }
    }
    return List.unmodifiable(resultado);
  }
}

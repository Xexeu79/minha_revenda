import '../auth/session_controller.dart';
import '../empresa/empresa_acesso.dart';
import 'usuario_model.dart';

class UsuarioRepository {
  const UsuarioRepository(this.controller, this.empresa, this.uid);
  final SessionController controller;
  final EmpresaAcesso empresa;
  final String uid;

  void _validarSessao() {
    if (controller.session?.user.id != uid ||
        controller.client.auth.currentUser?.id != uid ||
        controller.empresa?.codigo != empresa.codigo ||
        controller.empresa?.perfil != empresa.perfil ||
        !podeAdministrarUsuarios(empresa.perfil)) {
      throw StateError('Sessão ou permissão indisponível.');
    }
  }

  Future<List<VinculoUsuario>> listar() async {
    _validarSessao();
    final dados = await controller.client.rpc(
      'fn_listar_usuarios_empresa',
      params: {'p_empresa': empresa.codigo},
    );
    _validarSessao();
    return lerVinculos(dados, empresa.codigo);
  }

  Future<void> vincular(NovoVinculo novo) async {
    _validarSessao();
    await controller.client.rpc(
      'fn_vincular_usuario_empresa',
      params: novo.parametros(empresa.codigo),
    );
    _validarSessao();
  }

  Future<void> alterar(AlteracaoVinculo alteracao) async {
    _validarSessao();
    if (alteracao.original.proprio(uid)) {
      throw StateError('Não é permitido alterar o próprio vínculo.');
    }
    if (!alteracao.mudou) {
      return;
    }
    await controller.client.rpc(
      'fn_alterar_vinculo_empresa',
      params: alteracao.parametros(empresa.codigo),
    );
    _validarSessao();
  }
}

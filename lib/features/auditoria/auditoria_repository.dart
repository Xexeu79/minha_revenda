import '../auth/session_controller.dart';
import '../empresa/empresa_acesso.dart';
import '../usuarios/usuario_repository.dart';
import '../usuarios/usuario_model.dart';
import 'auditoria_model.dart';

class AuditoriaRepository {
  const AuditoriaRepository(this.controller, this.empresa, this.uid);
  final SessionController controller;
  final EmpresaAcesso empresa;
  final String uid;

  bool get sessaoValida =>
      uid.isNotEmpty &&
      controller.session?.user.id == uid &&
      controller.client.auth.currentUser?.id == uid &&
      controller.empresa?.codigo == empresa.codigo &&
      controller.empresa?.perfil == Perfil.admin &&
      podeConsultarAuditoria(empresa.perfil);

  void _validar() {
    if (!sessaoValida) {
      throw StateError('Sessão ou permissão indisponível.');
    }
  }

  Future<List<VinculoUsuario>> usuarios() async {
    _validar();
    // Reutiliza a listagem autorizada da etapa 11. Somente nome e UUID
    // são usados na tela; e-mails e dados de outras empresas não são exibidos.
    final lista = await UsuarioRepository(controller, empresa, uid).listar();
    _validar();
    return lista;
  }

  Future<PaginaAuditoria> consultar(
    FiltroAuditoria filtro, {
    String? antes,
  }) async {
    _validar();
    final dados = await controller.client.rpc(
      'fn_consultar_auditoria',
      params: filtro.parametros(empresa.codigo, antes: antes),
    );
    _validar();
    return PaginaAuditoria.ler(dados, empresa.codigo, antes: antes);
  }
}

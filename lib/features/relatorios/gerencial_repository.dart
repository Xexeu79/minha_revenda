import '../auth/session_controller.dart';
import '../empresa/empresa_acesso.dart';
import 'gerencial_model.dart';

class GerencialRepository {
  const GerencialRepository(this.controller, this.empresa, this.usuario);

  final SessionController controller;
  final EmpresaAcesso empresa;
  final String usuario;

  void _validarAcesso() {
    final selecionada = controller.empresa;
    if (controller.session?.user.id != usuario ||
        controller.client.auth.currentUser?.id != usuario ||
        selecionada?.codigo != empresa.codigo ||
        selecionada?.perfil != empresa.perfil ||
        !podeConsultarGerencial(empresa.perfil)) {
      throw StateError('Sessão ou permissão indisponível.');
    }
  }

  Future<DashboardGerencial> consultar(PeriodoGerencial periodo) async {
    _validarAcesso();
    final resposta = await controller.client.rpc(
      'fn_dashboard_gerencial',
      params: periodo.parametros(empresa.codigo),
    );
    _validarAcesso();
    return DashboardGerencial.fromJson(
      Map<String, dynamic>.from(resposta as Map),
      empresa: empresa.codigo,
      periodo: periodo,
    );
  }
}

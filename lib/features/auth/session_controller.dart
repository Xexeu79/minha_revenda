import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../empresa/empresa_acesso.dart';

class SessionController extends ChangeNotifier {
  SessionController(this.client, {this._recoveryRequested = false}) {
    _subscription = client.auth.onAuthStateChange.listen(
      (data) => _handle(data.event, data.session),
      onError: (Object error, StackTrace stack) {
        if (_disposed) return;
        // Não registrar tokens, senhas, nem mensagens internas.
        _clearAccess();
        accessError = 'Não foi possível validar a sessão. Tente novamente.';
        notifyListeners();
      },
    );
    _handle(AuthChangeEvent.initialSession, client.auth.currentSession);
  }

  final SupabaseClient client;
  late final StreamSubscription<AuthState> _subscription;
  Session? session;
  List<EmpresaAcesso> empresas = const [];
  EmpresaAcesso? empresa;
  bool loading = false;
  bool recovery = false;
  String? accessError;
  bool _recoveryRequested;
  bool _disposed = false;
  int _generation = 0;

  void _clearAccess() {
    _generation++;
    empresas = const [];
    empresa = null;
    loading = false;
    accessError = null;
  }

  void _handle(AuthChangeEvent event, Session? next) {
    if (_disposed) return;
    final previousUser = session?.user.id;
    session = next;
    if (next == null) {
      recovery = false;
      _clearAccess();
      notifyListeners();
      return;
    }
    if (event == AuthChangeEvent.passwordRecovery ||
        (_recoveryRequested &&
            (event == AuthChangeEvent.initialSession ||
                event == AuthChangeEvent.signedIn))) {
      _recoveryRequested = false;
      recovery = true;
      _clearAccess();
      notifyListeners();
      return;
    }
    if (previousUser != next.user.id) {
      _clearAccess();
      recovery = false;
      unawaited(loadEmpresas());
    } else {
      notifyListeners();
    }
  }

  Future<void> loadEmpresas() async {
    final uid = session?.user.id;
    if (uid == null || recovery || _disposed) return;
    _clearAccess();
    final generation = _generation;
    loading = true;
    notifyListeners();
    try {
      final rows = await EmpresaRepository(client).listar(uid);
      if (_disposed ||
          generation != _generation ||
          session?.user.id != uid ||
          recovery) {
        return;
      }
      empresas = rows;
    } catch (_) {
      if (_disposed || generation != _generation) return;
      accessError = 'Não foi possível consultar as empresas. Verifique a conexão e o acesso.';
    } finally {
      if (!_disposed && generation == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void selecionar(int codigo) {
    if (loading || session == null || recovery) return;
    for (final item in empresas) {
      if (item.codigo == codigo) {
        empresa = item;
        notifyListeners();
        return;
      }
    }
  }

  Future<void> signIn(String email, String password) async {
    _recoveryRequested = false;
    final response = await client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    if (response.session == null) {
      throw StateError('Sessão não iniciada');
    }
  }

  Future<void> sendRecovery(String email) async {
    if (!kIsWeb) throw UnsupportedError('Recuperação disponível no navegador.');
    final redirect = Uri.base
        .replace(path: '/', queryParameters: {'recovery': '1'}, fragment: '')
        .toString();
    await client.auth.resetPasswordForEmail(email, redirectTo: redirect);
  }

  Future<void> changePassword(String password) async {
    if (session == null || !recovery) throw StateError('Sessão necessária.');
    await client.auth.updateUser(UserAttributes(password: password));
    await signOut();
  }

  Future<void> signOut() async {
    _recoveryRequested = false;
    await client.auth.signOut(scope: SignOutScope.local);
    if (!_disposed) _handle(AuthChangeEvent.signedOut, null);
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    unawaited(_subscription.cancel());
    super.dispose();
  }
}

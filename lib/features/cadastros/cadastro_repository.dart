import 'package:supabase_flutter/supabase_flutter.dart';

import '../empresa/empresa_acesso.dart';
import 'cadastro_model.dart';

class CadastroPagina {
  const CadastroPagina(this.registros, this.temProxima);
  final List<Map<String, dynamic>> registros;
  final bool temProxima;
}

class CadastroConflito implements Exception {
  const CadastroConflito();
}

class CadastroRepository {
  const CadastroRepository(this.client, this.empresa, this.usuario);
  final SupabaseClient client;
  final EmpresaAcesso empresa;
  final String usuario;

  static const tamanhoPagina = 25;

  void _validarSessao() {
    if (client.auth.currentUser?.id != usuario) {
      throw StateError('Sessão encerrada ou alterada.');
    }
  }

  Future<CadastroPagina> listar({
    required CadastroTipo tipo,
    required String pesquisa,
    required FiltroSituacao situacao,
    required int pagina,
  }) async {
    _validarSessao();
    var query = client
        .from(tipo.tabela)
        .select(tipo.selectColumns)
        .eq('cd_empresa', empresa.codigo);
    if (situacao != FiltroSituacao.todos) {
      query = query.eq('sn_ativo', situacao == FiltroSituacao.ativos);
    }
    final term = pesquisa.trim();
    if (term.isNotEmpty) {
      final escaped = term
          .replaceAll(r'\', r'\\')
          .replaceAll('%', r'\%')
          .replaceAll('_', r'\_');
      query = query.ilike(tipo.nome, '%$escaped%');
    }
    final start = pagina * tamanhoPagina;
    final result = await query
        .order(tipo.nome)
        .order(tipo.chave)
        .range(start, start + tamanhoPagina);
    _validarSessao();
    final rows = result.map((row) => Map<String, dynamic>.from(row)).toList();
    return CadastroPagina(
      rows.take(tamanhoPagina).toList(),
      rows.length > tamanhoPagina,
    );
  }

  Future<void> salvar({
    required CadastroTipo tipo,
    required Map<String, String> entradas,
    Map<String, dynamic>? original,
    bool? ativo,
  }) async {
    _validarSessao();
    final dados = montarAlteracoes(
      tipo: tipo,
      perfil: empresa.perfil,
      entradas: entradas,
      original: original,
      ativo: ativo,
    );
    if (original == null) {
      await client
          .from(tipo.tabela)
          .insert({...dados, 'cd_empresa': empresa.codigo})
          .select(tipo.chave)
          .single();
    } else if (dados.isNotEmpty) {
      if (original['cd_empresa'].toString() != empresa.codigo.toString()) {
        throw const CadastroConflito();
      }
      final id = original[tipo.chave];
      final version = original['dt_alteracao'];
      if (id == null || version == null) {
        throw const CadastroConflito();
      }
      final result = await client
          .from(tipo.tabela)
          .update(dados)
          .eq('cd_empresa', empresa.codigo)
          .eq(tipo.chave, id)
          .eq('dt_alteracao', version)
          .select(tipo.chave)
          .maybeSingle();
      if (result == null) {
        throw const CadastroConflito();
      }
    }
    _validarSessao();
  }
}

String mensagemCadastro(Object error, {required bool salvando}) {
  if (error is CadastroConflito) {
    return 'O registro mudou ou não está mais disponível. Volte à lista e atualize antes de editar.';
  }
  if (error is PostgrestException) {
    switch (error.code) {
      case '23505':
        return 'Já existe um cadastro com este documento ou nome nesta empresa.';
      case '23514':
      case '22001':
      case '22003':
      case '22P02':
      case '23502':
        return 'O banco rejeitou algum campo. Revise os valores informados.';
      case '42501':
        return 'Acesso negado. Confira seu perfil e vínculo com a empresa.';
      case 'PGRST106':
      case 'PGRST205':
        return 'O cadastro não está disponível na API. Verifique a configuração do ambiente.';
    }
  }
  if (error is FormatException) {
    return 'Revise os campos informados.';
  }
  return salvando
      ? 'Não foi possível confirmar a gravação. Atualize a lista antes de tentar novamente.'
      : 'Não foi possível consultar os cadastros. Verifique a conexão e tente novamente.';
}

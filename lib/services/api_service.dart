import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/models.dart';

/// Erro devolvido pela API (ou falha de ligação, com [statusCode] = 0).
///
/// A API usa 3 formatos de erro:
///  - validação (422):      { message, errors: { campo: [msgs] } }
///  - regra de negócio:     { codigo, message }
///  - bloqueio de conta:    { codigo: conta_suspensa | conta_inactiva, message } (403)
class ApiException implements Exception {
  final int statusCode;
  final String message;
  final String? codigo;
  final Map<String, List<String>> errors;

  ApiException(this.statusCode, this.message, {this.codigo, this.errors = const {}});

  bool get semLigacao => statusCode == 0;

  /// Texto pronto a mostrar ao utilizador (junta os erros de validação, se existirem).
  String get mensagem {
    if (errors.isNotEmpty) {
      return errors.values.expand((e) => e).join('\n');
    }
    return message;
  }

  factory ApiException.fromResponse(int status, Map<String, dynamic> body) {
    final erros = <String, List<String>>{};
    final e = body['errors'];
    if (e is Map) {
      e.forEach((k, v) {
        erros[k.toString()] = v is List ? v.map((x) => x.toString()).toList() : [v.toString()];
      });
    }
    return ApiException(
      status,
      body['message']?.toString() ?? 'Erro $status',
      codigo: body['codigo']?.toString(),
      errors: erros,
    );
  }

  @override
  String toString() => mensagem;
}

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  final http.Client _client = http.Client();
  static const Duration _timeout = Duration(seconds: 20);

  /// Token Bearer (Sanctum). Definido pelo AuthState.
  String? token;

  /// Chamado quando a API responde 401 com um token definido (sessão expirada/revogada).
  void Function()? onUnauthorized;

  /* ------------------------------------------------------------------ */
  /* Núcleo                                                             */
  /* ------------------------------------------------------------------ */

  Map<String, String> _headers({bool json = false, Map<String, String>? extra}) => {
        'Accept': 'application/json',
        if (json) 'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
        ...?extra,
      };

  Uri _uri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('${AppConfig.baseUrl}$path');
    return (query == null || query.isEmpty) ? uri : uri.replace(queryParameters: query);
  }

  Map<String, dynamic> _tratar(http.Response res) {
    dynamic data;
    try {
      data = res.bodyBytes.isEmpty ? <String, dynamic>{} : jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      data = <String, dynamic>{};
    }
    final map = data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};

    if (res.statusCode >= 200 && res.statusCode < 300) return map;

    if (res.statusCode == 401 && token != null) onUnauthorized?.call();
    throw ApiException.fromResponse(res.statusCode, map);
  }

  ApiException _semLigacao() =>
      ApiException(0, 'Sem ligação ao servidor. Verifica a internet e tenta novamente.');

  Future<Map<String, dynamic>> _get(String path, {Map<String, String>? query}) async {
    try {
      final res = await _client.get(_uri(path, query), headers: _headers()).timeout(_timeout);
      return _tratar(res);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw _semLigacao();
    }
  }

  Future<Map<String, dynamic>> _post(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
  }) async {
    try {
      final res = await _client
          .post(
            _uri(path),
            headers: _headers(json: true, extra: headers),
            body: jsonEncode(body ?? <String, dynamic>{}),
          )
          .timeout(_timeout);
      return _tratar(res);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw _semLigacao();
    }
  }

  /* ------------------------------------------------------------------ */
  /* Autenticação                                                       */
  /* ------------------------------------------------------------------ */

  /// [login] = telefone (9 dígitos, com ou sem +244) ou email.
  Future<Sessao> login(String login, String password, {String dispositivo = 'app-cliente'}) async {
    final r = await _post('/auth/login', body: {
      'login': login,
      'password': password,
      'dispositivo': dispositivo,
    });
    return Sessao(r['token'].toString(), Map<String, dynamic>.from(r['user'] as Map));
  }

  /// Regista um passageiro e já devolve o token (entra logo).
  Future<Sessao> registarCliente({
    required String nome,
    required String telefone,
    String? email,
    String? telefonePagamento,
    required String password,
    required String passwordConfirmacao,
    String? fotoPath,
  }) async {
    final fields = <String, String>{
      'nome': nome,
      'telefone': telefone,
      'password': password,
      'password_confirmation': passwordConfirmacao,
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (telefonePagamento != null && telefonePagamento.trim().isNotEmpty)
        'telefone_pagamento': telefonePagamento.trim(),
    };

    // A API aceita multipart (por causa da foto opcional). Sem foto, o resultado é o mesmo.
    try {
      final req = http.MultipartRequest('POST', _uri('/auth/registar/cliente'))
        ..headers['Accept'] = 'application/json'
        ..fields.addAll(fields);
      if (fotoPath != null) {
        // jpg/jpeg/png até 4 MB (a API valida)
        req.files.add(await http.MultipartFile.fromPath('foto', fotoPath));
      }
      final streamed = await _client.send(req).timeout(_timeout);
      final res = await http.Response.fromStream(streamed);
      final r = _tratar(res);
      return Sessao(r['token'].toString(), Map<String, dynamic>.from(r['user'] as Map));
    } on ApiException {
      rethrow;
    } catch (_) {
      throw _semLigacao();
    }
  }

  /// Passo 1 da recuperação: envia um código de 6 dígitos (resposta é sempre igual, exista a conta ou não).
  Future<String> esqueciSenha(String login) async {
    final r = await _post('/auth/senha/esqueci', body: {'login': login});
    return r['message']?.toString() ?? '';
  }

  /// Passo 2: valida o código e define a nova palavra-passe.
  Future<String> redefinirSenha({
    required String login,
    required String codigo,
    required String password,
    required String passwordConfirmacao,
  }) async {
    final r = await _post('/auth/senha/redefinir', body: {
      'login': login,
      'codigo': codigo,
      'password': password,
      'password_confirmation': passwordConfirmacao,
    });
    return r['message']?.toString() ?? '';
  }

  Future<Map<String, dynamic>> me() async {
    final r = await _get('/cliente/perfil');
    return Map<String, dynamic>.from(r['user'] as Map);
  }

  Future<void> logout() async {
    await _post('/auth/logout');
  }

  Future<void> logoutTodos() async {
    await _post('/auth/logout-todos');
  }

  /* ------------------------------------------------------------------ */
  /* QR + pagamento (funciona com ou sem login)                         */
  /* ------------------------------------------------------------------ */

  /// Valida o texto lido do QR. Devolve sempre um [QrResultado]:
  ///  - !valido                -> QR não registado
  ///  - valido && !autorizado  -> táxi sem viagem / indisponível (ver `codigo` e `message`)
  ///  - autorizado             -> traz `viagem` (usar `viagem.id` no pagamento) e `metodos`
  Future<QrResultado> validarQr(String codigo) async {
    try {
      final r = await _post('/qr/validar', body: {'codigo': codigo});
      return QrResultado.fromJson(r);
    } on ApiException catch (e) {
      if (e.statusCode == 404 && e.codigo == 'qr_invalido') {
        return QrResultado.invalido(e.message);
      }
      rethrow;
    }
  }

  /// Métodos digitais disponíveis (depende do gateway activo).
  Future<List<Metodo>> metodosPagamento() async {
    final r = await _get('/pagamentos/metodos');
    final lista = r['digitais'];
    if (lista is! List) return [];
    return lista.map((e) => Metodo.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Inicia o pagamento. O valor NÃO é enviado: o servidor usa a tarifa da viagem.
  ///
  /// [idempotencyKey] = UUID gerado pela app. Repetir o mesmo pedido com a mesma chave não cobra duas vezes.
  /// [metodo]: multicaixa_express | unitel_money | referencia
  /// [telefonePagador]: obrigatório para multicaixa_express e unitel_money.
  Future<Pagamento> criarPagamento({
    required String codigoQr,
    required int viagemId,
    required String metodo,
    String? telefonePagador,
    required String idempotencyKey,
  }) async {
    final r = await _post(
      '/pagamentos',
      body: {
        'codigo': codigoQr,
        'viagem_id': viagemId,
        'metodo': metodo,
        if (telefonePagador != null && telefonePagador.isNotEmpty)
          'telefone_pagador': telefonePagador,
      },
      headers: {'Idempotency-Key': idempotencyKey},
    );
    return Pagamento.fromJson(Map<String, dynamic>.from(r['pagamento'] as Map));
  }

  /// Consulta o estado de um pagamento (pendente | confirmado | falhado | expirado | reembolsado).
  Future<Pagamento> obterPagamento(String id) async {
    final r = await _get('/pagamentos/$id');
    return Pagamento.fromJson(Map<String, dynamic>.from(r['pagamento'] as Map));
  }

  /// SÓ DESENVOLVIMENTO: o simulador de gateway (rota só existe fora de produção).
  /// [resultado]: 'aprovar' | 'recusar'
  Future<void> simularPagamento(String id, String resultado) async {
    await _post('/simulador/pagamentos/$id/$resultado');
  }

  /* ------------------------------------------------------------------ */
  /* Área do cliente (exige login)                                      */
  /* ------------------------------------------------------------------ */

  /// Histórico do passageiro + contagem/total por estado.
  Future<MeusPagamentos> meusPagamentos({String? estado, int pagina = 1, int porPagina = 20}) async {
    final r = await _get('/cliente/pagamentos', query: {
      if (estado != null && estado.isNotEmpty) 'estado': estado,
      'page': '$pagina',
      'por_pagina': '$porPagina',
    });

    final resumo = <String, ResumoEstado>{};
    final rs = r['resumo'];
    if (rs is Map) {
      rs.forEach((k, v) {
        final m = v is Map ? v : const {};
        resumo[k.toString()] = ResumoEstado(
          (m['quantidade'] as num?)?.toInt() ?? 0,
          m['total']?.toString() ?? '0.00',
        );
      });
    }

    return MeusPagamentos(
      resumo,
      PageResult.fromJson(Map<String, dynamic>.from(r['pagamentos'] as Map), Pagamento.fromJson),
    );
  }

  /// Rotas activas com tarifa em vigor (o passageiro consulta o preço).
  Future<PageResult<Rota>> rotas({String? q, int pagina = 1}) async {
    final r = await _get('/rotas', query: {
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      'page': '$pagina',
    });
    return PageResult.fromJson(r, Rota.fromJson);
  }

  Future<Rota> rota(int id) async {
    final r = await _get('/rotas/$id');
    return Rota.fromJson(Map<String, dynamic>.from(r['rota'] as Map));
  }

  /* ------------------------------------------------------------------ */
  /* Notificações                                                       */
  /* ------------------------------------------------------------------ */

  Future<ListaNotificacoes> notificacoes({bool apenasNaoLidas = false, int pagina = 1}) async {
    final r = await _get('/notificacoes', query: {
      if (apenasNaoLidas) 'nao_lidas': '1',
      'page': '$pagina',
    });
    return ListaNotificacoes(
      (r['nao_lidas'] as num?)?.toInt() ?? 0,
      PageResult.fromJson(Map<String, dynamic>.from(r['notificacoes'] as Map), Notificacao.fromJson),
    );
  }

  Future<void> marcarNotificacaoLida(String id) async {
    await _post('/notificacoes/$id/lida');
  }

  Future<void> marcarTodasLidas() async {
    await _post('/notificacoes/lidas');
  }
}

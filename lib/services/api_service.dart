import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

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

  Future<Map<String, dynamic>> _enviar(
    String metodo,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    try {
      final req = http.Request(metodo, _uri(path))
        ..headers.addAll(_headers(json: true))
        ..body = jsonEncode(body ?? <String, dynamic>{});
      final streamed = await _client.send(req).timeout(_timeout);
      final res = await http.Response.fromStream(streamed);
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

    try {
      final req = http.MultipartRequest('POST', _uri('/auth/registar/cliente'))
        ..headers['Accept'] = 'application/json'
        ..fields.addAll(fields);
      if (fotoPath != null) {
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
    final r = await _get('/auth/me');
    return Map<String, dynamic>.from(r['user'] as Map);
  }

  /// Atualiza a foto de perfil do passageiro autenticado (compatível com Web e mobile).
  Future<Map<String, dynamic>?> atualizarFotoPerfil({
    required Uint8List bytes,
    required String nomeArquivo,
    String? fotoPath,
  }) async {
    try {
      final req = http.MultipartRequest('POST', _uri('/cliente/perfil/foto'))
        ..headers.addAll({
          'Accept': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        });

      req.files.add(
        http.MultipartFile.fromBytes(
          'foto',
          bytes,
          filename: nomeArquivo.isNotEmpty ? nomeArquivo : 'perfil.jpg',
        ),
      );

      final streamed = await _client.send(req).timeout(_timeout);
      final res = await http.Response.fromStream(streamed);
      final r = _tratar(res);

      if (r['user'] is Map) {
        return Map<String, dynamic>.from(r['user'] as Map);
      }
      return null;
    } on ApiException {
      rethrow;
    } catch (_) {
      throw _semLigacao();
    }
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

  Future<List<Metodo>> metodosPagamento() async {
    final r = await _get('/pagamentos/metodos');
    final lista = r['digitais'];
    if (lista is! List) return [];
    return lista.map((e) => Metodo.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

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

  Future<Pagamento> obterPagamento(String id) async {
    final r = await _get('/pagamentos/$id');
    return Pagamento.fromJson(Map<String, dynamic>.from(r['pagamento'] as Map));
  }

  Future<void> simularPagamento(String id, String resultado) async {
    await _post('/simulador/pagamentos/$id/$resultado');
  }

  /* ------------------------------------------------------------------ */
  /* Área do cliente (exige login)                                      */
  /* ------------------------------------------------------------------ */

  Future<MeusPagamentos> meusPagamentos({String? estado, int pagina = 1, int porPagina = 20}) async {
    final r = await _get('/cliente/pagamentos', query: {
      if (estado != null && estado.isNotEmpty) 'estado': estado,
      'page': '$pagina',
      'por_pagina': '$porPagina',
    });

    return _lerMeusPagamentos(r);
  }

  MeusPagamentos _lerMeusPagamentos(Map<String, dynamic> r) {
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

  /// Descarrega o comprovativo (PDF) de um pagamento confirmado do passageiro autenticado.
  /// Erros da API: 404 (não é deste passageiro) e 409 comprovativo_indisponivel (ainda não confirmado).
  Future<Uint8List> descarregarComprovativo(String pagamentoId) async {
    try {
      // Mantém Accept: application/json (vem de _headers): é o que faz o Laravel responder erros em JSON.
      final res = await _client
          .get(_uri('/cliente/pagamentos/$pagamentoId/comprovativo'), headers: _headers())
          .timeout(const Duration(seconds: 40));

      if (res.statusCode == 200) return res.bodyBytes;

      _tratar(res); // lança ApiException com a mensagem da API (e trata o 401)
      throw ApiException(res.statusCode, 'Não foi possível descarregar o comprovativo.');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw _semLigacao();
    }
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

  /* ------------------------------------------------------------------ */
  /* MOTORISTA                                                          */
  /* ------------------------------------------------------------------ */

  /// Registo de motorista (multipart, com BI e carta). Não devolve token:
  /// o motorista só entra depois de a ANATA aprovar. Devolve a mensagem da API.
  Future<String> registarMotorista({
    required String nome,
    required String telefone,
    String? email,
    required String password,
    required String passwordConfirmacao,
    required String biNumero,
    required String cartaNumero,
    required String cartaCategoria,
    required String cartaValidade, // yyyy-MM-dd
    String? numeroAssociado,
    required Uint8List docBi,
    required String docBiNome,
    required Uint8List docCarta,
    required String docCartaNome,
    Uint8List? foto,
    String? fotoNome,
  }) async {
    String comExt(String n) => n.contains('.') ? n : '$n.jpg';

    try {
      final req = http.MultipartRequest('POST', _uri('/auth/registar/motorista'))
        ..headers['Accept'] = 'application/json'
        ..fields.addAll({
          'nome': nome,
          'telefone': telefone,
          'password': password,
          'password_confirmation': passwordConfirmacao,
          'bi_numero': biNumero,
          'carta_numero': cartaNumero,
          'carta_categoria': cartaCategoria,
          'carta_validade': cartaValidade,
          if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
          if (numeroAssociado != null && numeroAssociado.trim().isNotEmpty)
            'numero_associado': numeroAssociado.trim(),
        });

      req.files.add(http.MultipartFile.fromBytes('doc_bi', docBi, filename: comExt(docBiNome)));
      req.files.add(http.MultipartFile.fromBytes('doc_carta', docCarta, filename: comExt(docCartaNome)));
      if (foto != null) {
        req.files.add(http.MultipartFile.fromBytes('foto', foto, filename: comExt(fotoNome ?? 'foto.jpg')));
      }

      // Envio de ficheiros: tempo maior que nos pedidos normais.
      final streamed = await _client.send(req).timeout(const Duration(seconds: 90));
      final res = await http.Response.fromStream(streamed);
      final r = _tratar(res);
      return r['message']?.toString() ?? 'Registo recebido.';
    } on ApiException {
      rethrow;
    } catch (_) {
      throw _semLigacao();
    }
  }

  Future<VeiculoMotorista?> meuVeiculo() async {
    final r = await _get('/motorista/veiculo');
    final v = r['veiculo'];
    return v is Map ? VeiculoMotorista.fromJson(Map<String, dynamic>.from(v)) : null;
  }

  /* ---- Pedidos de registo de veículo ---- */

  /// Os meus pedidos (mais recentes primeiro). Um pedido pendente espera pela aprovação do admin.
  Future<List<PedidoVeiculo>> meusPedidosVeiculo() async {
    final r = await _get('/motorista/veiculo/pedidos');
    final l = r['pedidos'];
    if (l is! List) return [];
    return l.map((e) => PedidoVeiculo.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Cria um pedido PENDENTE. Quando o admin aprovar, o veículo é atribuído automaticamente ao motorista.
  Future<PedidoVeiculo> criarPedidoVeiculo({
    required String matricula,
    required String marca,
    required String modelo,
    required int lotacaoMaxima,
    String? cor,
    int? ano,
    String? numeroLicenca,
    String? licencaValidade, // yyyy-MM-dd
  }) async {
    final r = await _post('/motorista/veiculo/pedidos', body: {
      'matricula': matricula,
      'marca': marca,
      'modelo': modelo,
      'lotacao_maxima': lotacaoMaxima,
      if (cor != null && cor.isNotEmpty) 'cor': cor,
      if (ano != null) 'ano': ano,
      if (numeroLicenca != null && numeroLicenca.isNotEmpty) 'numero_licenca': numeroLicenca,
      if (licencaValidade != null && licencaValidade.isNotEmpty) 'licenca_validade': licencaValidade,
    });
    return PedidoVeiculo.fromJson(Map<String, dynamic>.from(r['pedido'] as Map));
  }

  /// Só funciona enquanto o pedido está pendente.
  Future<void> cancelarPedidoVeiculo(int id) async {
    await _enviar('DELETE', '/motorista/veiculo/pedidos/$id');
  }

  /// Viagem aberta (ou null), com totais ao vivo.
  Future<ViagemMotorista?> viagemActual() async {
    final r = await _get('/motorista/viagens/actual');
    final v = r['viagem'];
    return v is Map ? ViagemMotorista.fromJson(Map<String, dynamic>.from(v)) : null;
  }

  /// [tarifaId] = a tarifa que o motorista viu e confirmou (a API recusa com 409 se entretanto mudou).
  Future<ResultadoIniciar> iniciarViagem({required int rotaId, required int tarifaId}) async {
    final r = await _post('/motorista/viagens', body: {'rota_id': rotaId, 'tarifa_id': tarifaId});
    return ResultadoIniciar.fromJson(r);
  }

  Future<ListaViagens> minhasViagens({String? estado, int pagina = 1, int porPagina = 20}) async {
    final r = await _get('/motorista/viagens', query: {
      if (estado != null && estado.isNotEmpty) 'estado': estado,
      'page': '$pagina',
      'por_pagina': '$porPagina',
    });
    return ListaViagens(
      ResumoViagens.fromJson(Map<String, dynamic>.from(r['resumo'] as Map)),
      PageResult.fromJson(Map<String, dynamic>.from(r['viagens'] as Map), ViagemMotorista.fromJson),
    );
  }

  Future<DetalheViagem> detalheViagem(int id) async {
    final r = await _get('/motorista/viagens/$id');
    final lista = r['pagamentos'];
    return DetalheViagem(
      ViagemMotorista.fromJson(Map<String, dynamic>.from(r['viagem'] as Map)),
      lista is List
          ? lista.map((e) => Pagamento.fromJson(Map<String, dynamic>.from(e as Map))).toList()
          : <Pagamento>[],
    );
  }

  AccaoViagem _accao(Map<String, dynamic> r) => AccaoViagem(
        r['message']?.toString() ?? '',
        ViagemMotorista.fromJson(Map<String, dynamic>.from(r['viagem'] as Map)),
      );

  Future<AccaoViagem> encerrarViagem(int id) async => _accao(await _post('/motorista/viagens/$id/encerrar'));

  Future<AccaoViagem> cancelarViagem(int id, {String? motivo}) async => _accao(await _post(
        '/motorista/viagens/$id/cancelar',
        body: {if (motivo != null && motivo.isNotEmpty) 'motivo': motivo},
      ));

  /// [passageiros] = TOTAL de passageiros que pagaram em dinheiro (não é um incremento).
  Future<AccaoViagem> definirDinheiro(int id, int passageiros) async =>
      _accao(await _enviar('PUT', '/motorista/viagens/$id/dinheiro', body: {'passageiros': passageiros}));

  Future<MeusPagamentos> pagamentosMotorista({String? estado, int pagina = 1, int porPagina = 20}) async {
    final r = await _get('/motorista/pagamentos', query: {
      if (estado != null && estado.isNotEmpty) 'estado': estado,
      'page': '$pagina',
      'por_pagina': '$porPagina',
    });
    return _lerMeusPagamentos(r);
  }

  /* ---- Contas de recebimento ---- */

  Future<List<ContaRecebimento>> minhasContas() async {
    final r = await _get('/motorista/contas-recebimento');
    final l = r['contas'];
    if (l is! List) return [];
    return l.map((e) => ContaRecebimento.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<ContaRecebimento> criarConta({
    required String gateway,
    String? merchantRef,
    String? telefone,
    String? iban,
    bool principal = false,
  }) async {
    final r = await _post('/motorista/contas-recebimento', body: {
      'gateway': gateway,
      if (merchantRef != null && merchantRef.isNotEmpty) 'merchant_ref': merchantRef,
      if (telefone != null && telefone.isNotEmpty) 'telefone_recebimento': telefone,
      if (iban != null && iban.isNotEmpty) 'iban': iban,
      'principal': principal,
    });
    return ContaRecebimento.fromJson(Map<String, dynamic>.from(r['conta'] as Map));
  }

  /// Campos vazios vão como null (limpam o valor). Alterar dados volta a pôr a conta "por verificar".
  Future<ContaRecebimento> actualizarConta(
    int id, {
    required String gateway,
    String? merchantRef,
    String? telefone,
    String? iban,
  }) async {
    final r = await _enviar('PATCH', '/motorista/contas-recebimento/$id', body: {
      'gateway': gateway,
      'merchant_ref': (merchantRef == null || merchantRef.isEmpty) ? null : merchantRef,
      'telefone_recebimento': (telefone == null || telefone.isEmpty) ? null : telefone,
      'iban': (iban == null || iban.isEmpty) ? null : iban,
    });
    return ContaRecebimento.fromJson(Map<String, dynamic>.from(r['conta'] as Map));
  }

  Future<void> tornarContaPrincipal(int id) async {
    await _post('/motorista/contas-recebimento/$id/principal');
  }

  Future<void> apagarConta(int id) async {
    await _enviar('DELETE', '/motorista/contas-recebimento/$id');
  }
}

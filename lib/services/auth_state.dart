import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/models.dart';
import 'api_service.dart';

/// Guarda a sessão do passageiro (token + dados) e avisa a UI quando muda.
/// O pagamento por QR funciona SEM login; a sessão só serve para histórico, rotas e notificações.
class AuthState extends ChangeNotifier {
  final _storage = const FlutterSecureStorage();
  final _api = ApiService.instance;

  Utilizador? user;
  String? token;

  bool get autenticado => token != null && user != null;

  Future<void> carregar() async {
    _api.onUnauthorized = () => limpar();

    token = await _storage.read(key: 'token');
    final raw = await _storage.read(key: 'user');
    if (token != null && raw != null) {
      try {
        user = Utilizador.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
      } catch (_) {
        user = null;
      }
    }
    _api.token = token;
    notifyListeners();

    if (autenticado) {
      // Actualiza os dados em segundo plano; se o token já não for válido, o 401 limpa a sessão.
      try {
        await atualizar();
      } catch (_) {}
    }
  }

  Future<void> atualizar() async {
    final json = await _api.me();
    await _guardar(token!, json);
  }

  Future<void> login(String login, String password) async {
    final s = await _api.login(login, password);
    await _aceitar(s);
  }

  Future<void> registar({
    required String nome,
    required String telefone,
    String? email,
    String? telefonePagamento,
    required String password,
    required String confirmacao,
    String? fotoPath,
  }) async {
    final s = await _api.registarCliente(
      nome: nome,
      telefone: telefone,
      email: email,
      telefonePagamento: telefonePagamento,
      password: password,
      passwordConfirmacao: confirmacao,
      fotoPath: fotoPath,
    );
    await _aceitar(s);
  }

  Future<void> _aceitar(Sessao s) async {
    final u = Utilizador.fromJson(s.userJson);
    if (u.tipo != 'cliente') {
      // Esta app é só para passageiros: fecha o token que acabou de ser criado.
      _api.token = s.token;
      try {
        await _api.logout();
      } catch (_) {}
      _api.token = null;
      throw ApiException(403, 'Esta app é só para passageiros.', codigo: 'sem_permissao');
    }
    await _guardar(s.token, s.userJson);
  }

  Future<void> _guardar(String t, Map<String, dynamic> userJson) async {
    token = t;
    user = Utilizador.fromJson(userJson);
    _api.token = t;
    await _storage.write(key: 'token', value: t);
    await _storage.write(key: 'user', value: jsonEncode(userJson));
    notifyListeners();
  }

  Future<void> logout({bool todos = false}) async {
    try {
      if (todos) {
        await _api.logoutTodos();
      } else {
        await _api.logout();
      }
    } catch (_) {
      // Mesmo sem rede, termina a sessão localmente.
    }
    await limpar();
  }

  Future<void> limpar() async {
    token = null;
    user = null;
    _api.token = null;
    await _storage.delete(key: 'token');
    await _storage.delete(key: 'user');
    notifyListeners();
  }
}

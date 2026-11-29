import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../utils.dart';
import '../widgets/anata_logo.dart';

/// Passo 1: pede o código por telefone/email.
class EsqueciSenhaScreen extends StatefulWidget {
  const EsqueciSenhaScreen({super.key});

  @override
  State<EsqueciSenhaScreen> createState() => _EsqueciSenhaScreenState();
}

class _EsqueciSenhaScreenState extends State<EsqueciSenhaScreen> {
  final _login = TextEditingController();
  bool _aEnviar = false;

  @override
  void dispose() {
    _login.dispose();
    super.dispose();
  }

  Future<void> _pedir() async {
    final login = _login.text.trim();
    if (login.isEmpty) {
      snack(context, 'Indique o telefone ou email.');
      return;
    }
    setState(() => _aEnviar = true);
    try {
      final msg = await ApiService.instance.esqueciSenha(login);
      if (!mounted) return;
      snack(context, msg);
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => RedefinirSenhaScreen(login: login)),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _aEnviar = false);
        snack(context, erroTexto(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Recuperar palavra-passe')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Center(child: AnataLogo(size: 72)),
          const SizedBox(height: 14),
          Chip(
            avatar: const Icon(Icons.looks_one, size: 18),
            label: const Text('Passo 1 de 2 • Pedir código'),
            backgroundColor: cs.primaryContainer.withValues(alpha: 0.5),
            side: BorderSide.none,
          ),
          const SizedBox(height: 12),
          const Text('Indique o telefone ou email da sua conta. Vamos enviar um código de 6 dígitos.'),
          const SizedBox(height: 16),
          TextField(
            controller: _login,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _aEnviar ? null : _pedir(),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.alternate_email),
              labelText: 'Telefone ou email',
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _aEnviar ? null : _pedir,
            child: _aEnviar
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Enviar código'),
          ),
        ],
      ),
    );
  }
}

/// Passo 2: código + nova palavra-passe.
class RedefinirSenhaScreen extends StatefulWidget {
  final String login;
  const RedefinirSenhaScreen({super.key, required this.login});

  @override
  State<RedefinirSenhaScreen> createState() => _RedefinirSenhaScreenState();
}

class _RedefinirSenhaScreenState extends State<RedefinirSenhaScreen> {
  final _codigo = TextEditingController();
  final _password = TextEditingController();
  final _confirmacao = TextEditingController();
  bool _aEnviar = false;
  bool _verSenha = false;

  @override
  void dispose() {
    _codigo.dispose();
    _password.dispose();
    _confirmacao.dispose();
    super.dispose();
  }

  Future<void> _redefinir() async {
    if (!RegExp(r'^\d{6}$').hasMatch(_codigo.text.trim())) {
      snack(context, 'O código tem 6 dígitos.');
      return;
    }
    if (!passwordValida(_password.text)) {
      snack(context, 'A palavra-passe precisa de 8+ caracteres, com letras e números.');
      return;
    }
    if (_password.text != _confirmacao.text) {
      snack(context, 'As palavras-passe não coincidem.');
      return;
    }

    setState(() => _aEnviar = true);
    try {
      final msg = await ApiService.instance.redefinirSenha(
        login: widget.login,
        codigo: _codigo.text.trim(),
        password: _password.text,
        passwordConfirmacao: _confirmacao.text,
      );
      if (!mounted) return;
      snack(context, msg);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _aEnviar = false);
        snack(context, erroTexto(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Nova palavra-passe')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Center(child: AnataLogo(size: 72)),
          const SizedBox(height: 14),
          Chip(
            avatar: const Icon(Icons.looks_two, size: 18),
            label: const Text('Passo 2 de 2 • Definir nova senha'),
            backgroundColor: cs.primaryContainer.withValues(alpha: 0.5),
            side: BorderSide.none,
          ),
          const SizedBox(height: 12),
          Text('Código enviado para ${widget.login}. Vale 15 minutos.'),
          const SizedBox(height: 16),
          TextField(
            controller: _codigo,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.pin),
              labelText: 'Código (6 dígitos)',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _password,
            obscureText: !_verSenha,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.lock_outline),
              labelText: 'Nova palavra-passe',
              helperText: 'Mínimo 8 caracteres, com letras e números.',
              suffixIcon: IconButton(
                icon: Icon(_verSenha ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _verSenha = !_verSenha),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _confirmacao,
            obscureText: !_verSenha,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.lock_reset),
              labelText: 'Confirmar palavra-passe',
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _aEnviar ? null : _redefinir,
            child: _aEnviar
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Redefinir'),
          ),
        ],
      ),
    );
  }
}
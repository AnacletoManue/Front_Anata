import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/auth_state.dart';
import '../utils.dart';
import '../widgets/anata_logo.dart';
import '../motorista/registar_motorista_screen.dart';
import 'esqueci_senha_screen.dart';
import 'registar_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _aEnviar = false;
  bool _ver = false;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _aEnviar = true);
    try {
      await context.read<AuthState>().login(_login.text.trim(), _password.text);
      if (mounted) Navigator.pop(context, true);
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
      appBar: AppBar(title: const Text('Entrar')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 8),
            const Center(child: AnataLogo(size: 80)),
            const SizedBox(height: 12),
            Text(
              'Bem-vindo ao Táxi ANATA',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Passageiros e motoristas entram aqui.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _login,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.person_outline),
                labelText: 'Telefone ou email',
              ),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              obscureText: !_ver,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.lock_outline),
                labelText: 'Palavra-passe',
                suffixIcon: IconButton(
                  icon: Icon(_ver ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => _ver = !_ver),
                ),
              ),
              validator: (v) => (v == null || v.isEmpty) ? 'Obrigatório' : null,
              onFieldSubmitted: (_) => _aEnviar ? null : _entrar(),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _aEnviar ? null : _entrar,
              child: _aEnviar
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Entrar'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EsqueciSenhaScreen()),
              ),
              child: const Text('Esqueci a palavra-passe'),
            ),
            OutlinedButton(
              onPressed: () async {
                final ok = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(builder: (_) => const RegistarScreen()),
                );
                if (ok == true && context.mounted) Navigator.pop(context, true);
              },
              child: const Text('Criar conta'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RegistarMotoristaScreen()),
              ),
              icon: const Icon(Icons.local_taxi),
              label: const Text('Sou motorista: pedir registo'),
            ),
          ],
        ),
      ),
    );
  }
}
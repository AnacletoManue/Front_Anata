import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/auth_state.dart';
import '../utils.dart';
import '../widgets/anata_logo.dart';
import 'login_screen.dart';
import 'registar_screen.dart';

class PerfilTab extends StatelessWidget {
  const PerfilTab({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final u = auth.user;
    final cs = Theme.of(context).colorScheme;

    if (u == null) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const AnataLogo(size: 80),
                  const SizedBox(height: 14),
                  Text(
                    'A sua conta ANATA',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Com conta pode ver o histórico dos pagamentos, as rotas e receber notificações.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                      ),
                      child: const Text('Entrar'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const RegistarScreen()),
                      ),
                      child: const Text('Criar conta'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    CircleAvatar(
                      radius: 46,
                      backgroundColor: cs.primaryContainer,
                      backgroundImage: u.foto != null ? NetworkImage(u.foto!) : null,
                      onBackgroundImageError: u.foto != null ? (_, __) {} : null,
                      child: u.foto == null
                          ? Icon(Icons.person, size: 46, color: cs.primary)
                          : null,
                    ),
                    const AnataLogo(size: 32),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  u.nome,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'Passageiro registado • Táxi ANATA',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.phone_outlined),
                title: const Text('Telefone'),
                subtitle: Text(u.telefone),
              ),
              if (u.email != null)
                ListTile(
                  leading: const Icon(Icons.email_outlined),
                  title: const Text('Email'),
                  subtitle: Text(u.email!),
                ),
              if (u.telefonePagamento != null)
                ListTile(
                  leading: const Icon(Icons.payments_outlined),
                  title: const Text('Telefone para pagamentos'),
                  subtitle: Text(u.telefonePagamento!),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Terminar sessão'),
                onTap: () => context.read<AuthState>().logout(),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.devices, color: cs.error),
                title: Text('Terminar sessão em todos os dispositivos', style: TextStyle(color: cs.error)),
                onTap: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Terminar todas as sessões?'),
                      content: const Text('Vai ter de entrar outra vez em todos os dispositivos.'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancelar'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Terminar'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true && context.mounted) {
                    await context.read<AuthState>().logout(todos: true);
                    if (context.mounted) snack(context, 'Sessões terminadas.');
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
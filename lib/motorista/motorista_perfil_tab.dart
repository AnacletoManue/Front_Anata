import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/auth_state.dart';
import '../utils.dart';
import 'veiculo_screen.dart';

class MotoristaPerfilTab extends StatefulWidget {
  const MotoristaPerfilTab({super.key});

  @override
  State<MotoristaPerfilTab> createState() => _MotoristaPerfilTabState();
}

class _MotoristaPerfilTabState extends State<MotoristaPerfilTab> {
  VeiculoMotorista? _veiculo;
  bool _aCarregar = true;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      // Dados do utilizador e do veículo actualizados.
      await context.read<AuthState>().atualizar();
      final v = await ApiService.instance.meuVeiculo();
      if (mounted) setState(() => _veiculo = v);
    } catch (_) {
      // Sem rede: mostra o que já tem guardado.
    } finally {
      if (mounted) setState(() => _aCarregar = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = context.watch<AuthState>().user;
    final cs = Theme.of(context).colorScheme;
    if (u == null) return const SizedBox.shrink();

    final foto = u.foto;

    return RefreshIndicator(
      onRefresh: _carregar,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 44,
                    backgroundColor: cs.primaryContainer,
                    backgroundImage: foto != null ? NetworkImage(foto) : null,
                    onBackgroundImageError: foto != null ? (_, __) {} : null,
                    child: foto == null ? Icon(Icons.person, size: 44, color: cs.primary) : null,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    u.nome,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text('Motorista • Táxi ANATA', style: TextStyle(color: cs.onSurfaceVariant)),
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
                if (u.numeroAssociado != null)
                  ListTile(
                    leading: const Icon(Icons.badge_outlined),
                    title: const Text('Nº de associado'),
                    subtitle: Text(u.numeroAssociado!),
                  ),
                if (u.cartaNumero != null)
                  ListTile(
                    leading: const Icon(Icons.credit_card),
                    title: const Text('Carta de condução'),
                    subtitle: Text(
                      '${u.cartaNumero}'
                      '${u.cartaCategoria != null ? ' • Cat. ${u.cartaCategoria}' : ''}'
                      '${u.cartaValidade != null ? '\nVálida até ${u.cartaValidade}' : ''}',
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: _aCarregar
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : ListTile(
                    leading: const Icon(Icons.local_taxi),
                    title: const Text('Veículo'),
                    subtitle: Text(
                      _veiculo != null
                          ? '${_veiculo!.descricao}\nDesde ${_veiculo!.desde ?? '-'}'
                          : 'Sem veículo associado. Toque para registar o seu veículo.',
                    ),
                    isThreeLine: _veiculo != null,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.push<void>(
                        context,
                        MaterialPageRoute(builder: (_) => const VeiculoScreen()),
                      );
                      if (mounted) _carregar();
                    },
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
      ),
    );
  }
}

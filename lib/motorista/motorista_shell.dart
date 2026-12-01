import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/notificacoes_screen.dart';
import '../services/auth_state.dart';
import '../widgets/anata_logo.dart';
import 'contas_tab.dart';
import 'motorista_perfil_tab.dart';
import 'viagem_tab.dart';
import 'viagens_tab.dart';

/// Área do motorista: Viagem (em curso) | Histórico | Recebimento | Perfil.
class MotoristaShell extends StatefulWidget {
  const MotoristaShell({super.key});

  @override
  State<MotoristaShell> createState() => _MotoristaShellState();
}

class _MotoristaShellState extends State<MotoristaShell> {
  int _i = 0;

  static const _titulos = ['Viagem', 'Histórico', 'Recebimento', 'Perfil'];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final cs = Theme.of(context).colorScheme;
    final k = ValueKey(auth.user?.id);

    final paginas = <Widget>[
      ViagemTab(key: k, onIrParaContas: () => setState(() => _i = 2)),
      ViagensTab(key: k),
      ContasTab(key: k),
      MotoristaPerfilTab(key: k),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            const AnataLogo(size: 38, withShadow: false),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _titulos[_i],
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    'Motorista • Táxi ANATA',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notificações',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificacoesScreen()),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: paginas[_i],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.local_taxi_outlined),
            selectedIcon: Icon(Icons.local_taxi),
            label: 'Viagem',
          ),
          NavigationDestination(
            icon: Icon(Icons.history),
            selectedIcon: Icon(Icons.history),
            label: 'Histórico',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Recebimento',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}

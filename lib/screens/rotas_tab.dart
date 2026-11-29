import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/auth_state.dart';
import '../utils.dart';
import '../widgets/anata_logo.dart';
import 'login_prompt.dart';

/// Lista de rotas activas com o preço em vigor (exige login: a API só devolve rotas a utilizadores autenticados).
class RotasTab extends StatefulWidget {
  const RotasTab({super.key});

  @override
  State<RotasTab> createState() => _RotasTabState();
}

class _RotasTabState extends State<RotasTab> {
  final _busca = TextEditingController();
  List<Rota> _rotas = [];
  bool _aCarregar = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _busca.addListener(() => setState(() {}));
    if (context.read<AuthState>().autenticado) _carregar();
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _aCarregar = true;
      _erro = null;
    });
    try {
      final r = await ApiService.instance.rotas(q: _busca.text);
      if (!mounted) return;
      setState(() => _rotas = r.itens);
    } catch (e) {
      if (mounted) setState(() => _erro = erroTexto(e));
    } finally {
      if (mounted) setState(() => _aCarregar = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!context.watch<AuthState>().autenticado) {
      return const LoginPrompt(texto: 'Entre na sua conta para consultar as rotas e os preços.');
    }

    final cs = Theme.of(context).colorScheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _busca,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _carregar(),
            decoration: InputDecoration(
              labelText: 'Pesquisar rota',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_busca.text.isNotEmpty)
                    IconButton(
                      tooltip: 'Limpar',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _busca.clear();
                        _carregar();
                      },
                    ),
                  IconButton(
                    tooltip: 'Pesquisar',
                    icon: const Icon(Icons.arrow_forward),
                    onPressed: _carregar,
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: _aCarregar
              ? const Center(child: CircularProgressIndicator())
              : _erro != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_erro!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            FilledButton.tonal(
                              onPressed: _carregar,
                              child: const Text('Tentar novamente'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _carregar,
                      child: _rotas.isEmpty
                          ? ListView(
                              children: const [
                                SizedBox(height: 72),
                                Center(child: AnataLogo(size: 64)),
                                SizedBox(height: 12),
                                Center(child: Text('Nenhuma rota encontrada.')),
                              ],
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                              itemCount: _rotas.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (_, i) {
                                final r = _rotas[i];
                                return Card(
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: cs.primaryContainer,
                                      child: Icon(Icons.route, color: cs.primary),
                                    ),
                                    title: Text(
                                      r.nome,
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                    subtitle: Text('${r.origem?.nome ?? '?'} → ${r.destino?.nome ?? '?'}'),
                                    trailing: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: cs.secondaryContainer,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        dinheiro(r.valor, r.moeda),
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => RotaDetalheScreen(rota: r)),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
        ),
      ],
    );
  }
}

class RotaDetalheScreen extends StatelessWidget {
  final Rota rota;
  const RotaDetalheScreen({super.key, required this.rota});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(rota.nome)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const AnataLogo(size: 44, withShadow: false),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dinheiro(rota.valor, rota.moeda),
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: cs.primary,
                              ),
                            ),
                            Text(
                              '${rota.origem?.nome ?? '?'} → ${rota.destino?.nome ?? '?'}',
                              style: TextStyle(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (rota.distanciaKm != null) ...[
                    const Divider(height: 20),
                    Row(
                      children: [
                        Icon(Icons.straighten, size: 18, color: cs.primary),
                        const SizedBox(width: 8),
                        Text('Distância: ${rota.distanciaKm} km'),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Paragens',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (rota.paragens.isEmpty)
            const Card(
              child: ListTile(title: Text('Sem paragens registadas.')),
            )
          else
            Card(
              child: Column(
                children: [
                  for (final p in rota.paragens)
                    ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 13,
                        backgroundColor: cs.primaryContainer,
                        child: Text(
                          '${p.ordem ?? ''}',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: cs.primary),
                        ),
                      ),
                      title: Text(p.nome),
                      subtitle: p.municipio != null ? Text(p.municipio!) : null,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
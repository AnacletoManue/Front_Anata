import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../utils.dart';
import 'motorista_utils.dart';

/// Escolher a rota e confirmar a tarifa para iniciar a viagem. Devolve `true` se a viagem foi iniciada.
class IniciarViagemScreen extends StatefulWidget {
  const IniciarViagemScreen({super.key});

  @override
  State<IniciarViagemScreen> createState() => _IniciarViagemScreenState();
}

class _IniciarViagemScreenState extends State<IniciarViagemScreen> {
  final _busca = TextEditingController();
  List<Rota> _rotas = [];
  bool _aCarregar = true;
  bool _aIniciar = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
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

  Future<void> _iniciar(Rota rota) async {
    if (rota.tarifaId == null) {
      snack(context, 'Esta rota não tem tarifa em vigor.');
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Iniciar viagem?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rota.nome, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('${rota.origem?.nome ?? '?'} → ${rota.destino?.nome ?? '?'}'),
            const SizedBox(height: 12),
            const Text('Tarifa por passageiro:'),
            Text(
              dinheiro(rota.valor, rota.moeda),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text('Confirme que este é o valor correcto.'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Iniciar')),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _aIniciar = true);
    try {
      final r = await ApiService.instance.iniciarViagem(rotaId: rota.id, tarifaId: rota.tarifaId!);

      // A viagem abre, mas pode não aceitar pagamentos por QR (ex.: conta de recebimento por verificar).
      if (!r.pagamentosActivos && mounted) {
        await showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Viagem iniciada'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Atenção: os pagamentos por QR estão desactivados.'),
                const SizedBox(height: 8),
                for (final m in r.motivos) Text('• ${m.message}'),
              ],
            ),
            actions: [
              FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Entendi')),
            ],
          ),
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _aIniciar = false);
      snack(context, erroTexto(e));
      // Tarifa mudou entretanto: recarrega as rotas para mostrar o valor novo.
      if (e is ApiException && e.codigo == 'tarifa_alterada') _carregar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Escolher rota')),
      body: Column(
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
                suffixIcon: IconButton(
                  tooltip: 'Pesquisar',
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: _carregar,
                ),
              ),
            ),
          ),
          if (_aIniciar) const LinearProgressIndicator(),
          Expanded(
            child: _aCarregar
                ? const Center(child: CircularProgressIndicator())
                : _erro != null
                    ? ErroComRetry(mensagem: _erro!, onRetry: _carregar)
                    : RefreshIndicator(
                        onRefresh: _carregar,
                        child: _rotas.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 80),
                                  Center(child: Text('Nenhuma rota disponível.')),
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
                                      enabled: !_aIniciar,
                                      leading: CircleAvatar(
                                        backgroundColor: cs.primaryContainer,
                                        child: Icon(Icons.route, color: cs.primary),
                                      ),
                                      title: Text(r.nome, style: const TextStyle(fontWeight: FontWeight.w600)),
                                      subtitle: Text('${r.origem?.nome ?? '?'} → ${r.destino?.nome ?? '?'}'),
                                      trailing: Text(
                                        dinheiro(r.valor, r.moeda),
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                      onTap: () => _iniciar(r),
                                    ),
                                  );
                                },
                              ),
                      ),
          ),
        ],
      ),
    );
  }
}

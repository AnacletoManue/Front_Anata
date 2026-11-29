import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../utils.dart';

class NotificacoesScreen extends StatefulWidget {
  const NotificacoesScreen({super.key});

  @override
  State<NotificacoesScreen> createState() => _NotificacoesScreenState();
}

class _NotificacoesScreenState extends State<NotificacoesScreen> {
  List<Notificacao> _itens = [];
  int _naoLidas = 0;
  bool _aCarregar = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _aCarregar = true;
      _erro = null;
    });
    try {
      final r = await ApiService.instance.notificacoes();
      if (!mounted) return;
      setState(() {
        _itens = r.pagina.itens;
        _naoLidas = r.naoLidas;
      });
    } catch (e) {
      if (mounted) setState(() => _erro = erroTexto(e));
    } finally {
      if (mounted) setState(() => _aCarregar = false);
    }
  }

  Future<void> _marcar(int i) async {
    final n = _itens[i];
    if (n.lida) return;
    try {
      await ApiService.instance.marcarNotificacaoLida(n.id);
      if (!mounted) return;
      setState(() {
        _itens[i] = n.comoLida();
        if (_naoLidas > 0) _naoLidas--;
      });
    } catch (e) {
      if (mounted) snack(context, erroTexto(e));
    }
  }

  Future<void> _marcarTodas() async {
    try {
      await ApiService.instance.marcarTodasLidas();
      await _carregar();
    } catch (e) {
      if (mounted) snack(context, erroTexto(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_naoLidas > 0 ? 'Notificações ($_naoLidas)' : 'Notificações'),
        actions: [
          if (_naoLidas > 0)
            TextButton(onPressed: _marcarTodas, child: const Text('Marcar todas')),
        ],
      ),
      body: _aCarregar
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _carregar,
              child: _itens.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 80),
                        Icon(Icons.notifications_off_outlined, size: 48, color: cs.onSurfaceVariant),
                        const SizedBox(height: 8),
                        Center(child: Text(_erro ?? 'Sem notificações.')),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _itens.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final n = _itens[i];
                        return Card(
                          color: n.lida ? null : cs.primaryContainer.withValues(alpha: 0.25),
                          child: ListTile(
                            leading: Icon(
                              n.lida ? Icons.notifications_none : Icons.notifications_active,
                              color: n.lida ? cs.onSurfaceVariant : cs.primary,
                            ),
                            title: Text(
                              n.titulo,
                              style: TextStyle(
                                fontWeight: n.lida ? FontWeight.normal : FontWeight.bold,
                              ),
                            ),
                            subtitle: Text('${n.mensagem}\n${dataHora(n.criadaEm)}'),
                            isThreeLine: true,
                            onTap: () => _marcar(i),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
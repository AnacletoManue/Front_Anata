import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../utils.dart';
import 'iniciar_viagem_screen.dart';
import 'motorista_utils.dart';
import 'veiculo_screen.dart';
import 'viagem_detalhe_screen.dart';

/// Ecrã principal do motorista: viagem em curso (totais ao vivo) ou botão para iniciar uma.
class ViagemTab extends StatefulWidget {
  final VoidCallback? onIrParaContas;
  const ViagemTab({super.key, this.onIrParaContas});

  @override
  State<ViagemTab> createState() => _ViagemTabState();
}

class _ViagemTabState extends State<ViagemTab> {
  final _api = ApiService.instance;

  ViagemMotorista? _viagem;
  VeiculoMotorista? _veiculo;
  List<Pagamento> _pagamentos = [];
  bool _aCarregar = true;
  bool _aAgir = false;
  String? _erro;
  int? _dinheiroEditado; // valor ainda não guardado (null = igual ao do servidor)
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _carregar();
    // Com viagem aberta, actualiza os totais de 10 em 10 segundos.
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_viagem != null && !_aAgir && !_aCarregar) _carregar(silencioso: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _carregar({bool silencioso = false, bool manual = false}) async {
    if (!silencioso) {
      setState(() {
        _aCarregar = true;
        _erro = null;
      });
    }
    try {
      final actual = await _api.viagemActual();
      if (actual == null) {
        final v = await _api.meuVeiculo();
        if (!mounted) return;
        setState(() {
          _viagem = null;
          _veiculo = v;
          _pagamentos = [];
          _dinheiroEditado = null;
        });
      } else {
        final d = await _api.detalheViagem(actual.id);
        // O veículo só é pedido se ainda não o tivermos (evita pedido extra de 10 em 10 s).
        final ve = _veiculo ?? await _api.meuVeiculo();
        if (!mounted) return;
        setState(() {
          _viagem = d.viagem;
          _veiculo = ve;
          _pagamentos = d.pagamentos;
        });
      }
    } catch (e) {
      if (!mounted) return;
      if (!silencioso) {
        setState(() => _erro = erroTexto(e));
      } else if (manual) {
        snack(context, erroTexto(e));
      }
    } finally {
      if (mounted && !silencioso) setState(() => _aCarregar = false);
    }
  }

  Future<void> _iniciar() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const IniciarViagemScreen()),
    );
    if (ok == true) _carregar();
  }

  Future<void> _abrirVeiculo() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const VeiculoScreen()),
    );
    if (mounted) _carregar();
  }

  Future<bool?> _confirmar(String titulo, String texto, String botao) {
    return showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(botao)),
        ],
      ),
    );
  }

  Future<void> _encerrar() async {
    final v = _viagem;
    if (v == null) return;
    final ok = await _confirmar(
      'Encerrar viagem?',
      'A viagem fica concluída e deixa de aceitar pagamentos por QR.',
      'Encerrar',
    );
    if (ok != true) return;

    setState(() => _aAgir = true);
    try {
      final r = await _api.encerrarViagem(v.id);
      if (!mounted) return;
      snack(context, r.message);
      await _carregar();
    } catch (e) {
      if (mounted) snack(context, erroTexto(e));
    } finally {
      if (mounted) setState(() => _aAgir = false);
    }
  }

  Future<void> _cancelar() async {
    final v = _viagem;
    if (v == null) return;

    final motivo = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancelar viagem?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Só é possível cancelar se ainda não houve pagamentos. Caso contrário, encerre a viagem.'),
            const SizedBox(height: 12),
            TextField(
              controller: motivo,
              decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Cancelar viagem')),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _aAgir = true);
    try {
      final r = await _api.cancelarViagem(v.id, motivo: motivo.text.trim());
      if (!mounted) return;
      snack(context, r.message);
      await _carregar();
    } catch (e) {
      if (mounted) snack(context, erroTexto(e));
    } finally {
      if (mounted) setState(() => _aAgir = false);
    }
  }

  Future<void> _guardarDinheiro() async {
    final v = _viagem;
    final n = _dinheiroEditado;
    if (v == null || n == null) return;

    setState(() => _aAgir = true);
    try {
      final r = await _api.definirDinheiro(v.id, n);
      if (!mounted) return;
      setState(() {
        _viagem = r.viagem;
        _dinheiroEditado = null;
      });
      snack(context, r.message);
    } catch (e) {
      if (mounted) snack(context, erroTexto(e));
    } finally {
      if (mounted) setState(() => _aAgir = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_aCarregar) return const Center(child: CircularProgressIndicator());
    if (_erro != null) return ErroComRetry(mensagem: _erro!, onRetry: _carregar);

    final v = _viagem;

    return RefreshIndicator(
      onRefresh: () => _carregar(silencioso: true, manual: true),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: v == null ? _semViagem(context) : _comViagem(context, v),
      ),
    );
  }

  /* ----------------------------- cartão do QR ----------------------------- */

  Widget _cartaoQr(BuildContext context, VeiculoMotorista ve) {
    final cs = Theme.of(context).colorScheme;
    final codigo = ve.qrCodigo;
    if (codigo == null || codigo.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              'QR Code do táxi',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Os passageiros leem este código para pagar.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              color: Colors.white, // fundo branco: necessário para o QR ser lido
              child: QrImageView(
                data: codigo,
                version: QrVersions.auto,
                size: 220,
                errorCorrectionLevel: QrErrorCorrectLevel.M,
              ),
            ),
            const SizedBox(height: 8),
            Text(ve.matricula, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  /* ----------------------------- sem viagem ----------------------------- */

  List<Widget> _semViagem(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ve = _veiculo;

    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Icon(Icons.local_taxi, size: 48, color: cs.primary),
              const SizedBox(height: 8),
              Text(
                'Sem viagem em curso',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                ve != null ? ve.descricao : 'Ainda não tem nenhum veículo associado. Registe o seu veículo para a ANATA aprovar.',
                textAlign: TextAlign.center,
                style: TextStyle(color: ve != null ? cs.onSurfaceVariant : cs.error),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: ve == null ? null : _iniciar,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Iniciar viagem'),
                ),
              ),
              if (ve == null) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _abrirVeiculo,
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text('Registar o meu veículo'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      if (ve != null) ...[
        const SizedBox(height: 12),
        _cartaoQr(context, ve),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                LinhaValor('Matrícula', ve.matricula),
                if (ve.lotacaoMaxima != null) LinhaValor('Lotação máxima', '${ve.lotacaoMaxima} lugares'),
                LinhaValor('Estado do veículo', ve.estado),
                if (ve.licencaValidade != null) LinhaValor('Licença válida até', ve.licencaValidade!),
              ],
            ),
          ),
        ),
      ],
      const SizedBox(height: 12),
      Card(
        color: cs.secondaryContainer.withValues(alpha: 0.4),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: cs.primary),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Para receber pagamentos por QR precisa de uma conta de recebimento principal, verificada pela ANATA.',
                ),
              ),
              if (widget.onIrParaContas != null)
                TextButton(onPressed: widget.onIrParaContas, child: const Text('Ver')),
            ],
          ),
        ),
      ),
    ];
  }

  /* ----------------------------- com viagem ----------------------------- */

  List<Widget> _comViagem(BuildContext context, ViagemMotorista v) {
    final cs = Theme.of(context).colorScheme;
    final t = v.totais;
    final nDinheiro = _dinheiroEditado ?? t.passageirosDinheiro;
    final alterado = _dinheiroEditado != null && _dinheiroEditado != t.passageirosDinheiro;
    // Lotação: app (confirmados + em curso) + dinheiro nunca podem passar os lugares do veículo.
    // O servidor volta a validar; aqui só se evita que o motorista chegue a tentar.
    final maxDinheiro = t.lotacao > 0
        ? (t.lotacao - t.passageirosApp - t.pagamentosPendentes).clamp(0, 100).toInt()
        : 100;

    return [
      // Cabeçalho da viagem
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      v.rotaNome,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  EtiquetaEstado(viagemEstadoNome(v.estado), viagemEstadoCor(v.estado)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${v.origem ?? '?'} → ${v.destino ?? '?'}',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
              const Divider(height: 20),
              LinhaValor('Tarifa por passageiro', dinheiro(v.tarifaValor, v.moeda)),
              LinhaValor('Iniciada às', horaCurta(v.iniciadaEm)),
              if (v.matricula != null) LinhaValor('Veículo', v.matricula!),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),

      // QR do veículo (os passageiros leem-no para pagar)
      if (_veiculo != null) ...[
        _cartaoQr(context, _veiculo!),
        const SizedBox(height: 12),
      ],

      // Totais ao vivo
      Card(
        color: cs.primaryContainer.withValues(alpha: 0.35),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Total arrecadado', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 2),
              Text(
                dinheiro(t.totalGeral, t.moeda),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: cs.primary,
                    ),
              ),
              Text('${t.passageirosTotal} passageiros'),
              const Divider(height: 20),
              LinhaValor('Pela app (${t.passageirosApp})', dinheiro(t.totalApp, t.moeda)),
              LinhaValor('Em dinheiro (${t.passageirosDinheiro})', dinheiro(t.totalDinheiro, t.moeda)),
              if (t.lotacao > 0)
                LinhaValor(
                  'Lugares ocupados',
                  '${t.lotacao - t.lugaresLivres}/${t.lotacao}${t.lugaresLivres == 0 ? ' • lotado' : ''}',
                  forte: t.lugaresLivres == 0,
                ),
              if (t.pagamentosPendentes > 0)
                LinhaValor('Pagamentos pendentes', '${t.pagamentosPendentes}'),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),

      // Dinheiro
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Passageiros que pagaram em dinheiro',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton.filledTonal(
                    onPressed: (_aAgir || nDinheiro <= 0)
                        ? null
                        : () => setState(() => _dinheiroEditado = nDinheiro - 1),
                    icon: const Icon(Icons.remove),
                  ),
                  SizedBox(
                    width: 80,
                    child: Text(
                      '$nDinheiro',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton.filledTonal(
                    onPressed: (_aAgir || nDinheiro >= maxDinheiro)
                        ? null
                        : () => setState(() => _dinheiroEditado = nDinheiro + 1),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              if (t.lotacao > 0) ...[
                const SizedBox(height: 6),
                Text(
                  nDinheiro >= maxDinheiro
                      ? 'Lotação cheia: ${t.lotacao} lugares (app + dinheiro).'
                      : 'Pode registar até $maxDinheiro em dinheiro (lotação de ${t.lotacao}).',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                ),
              ],
              if (alterado) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _aAgir ? null : _guardarDinheiro,
                    child: const Text('Guardar'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),

      // Pagamentos recentes
      Card(
        child: Column(
          children: [
            ListTile(
              title: const Text('Pagamentos desta viagem', style: TextStyle(fontWeight: FontWeight.bold)),
              trailing: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ViagemDetalheScreen(id: v.id)),
                ),
                child: const Text('Ver tudo'),
              ),
            ),
            if (_pagamentos.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Ainda sem pagamentos pela app.'),
                ),
              )
            else
              for (final p in _pagamentos.take(5))
                ListTile(
                  dense: true,
                  leading: Icon(estadoIcone(p.estado), color: estadoCor(p.estado)),
                  title: Text(dinheiro(p.valor, p.moeda)),
                  subtitle: Text('${metodoNome(p.metodo)} • ${estadoNome(p.estado)}'),
                  trailing: Text(horaCurta(p.pagoEm ?? p.criadoEm)),
                ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      FilledButton.icon(
        onPressed: _aAgir ? null : _encerrar,
        icon: const Icon(Icons.flag),
        label: const Text('Encerrar viagem'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: _aAgir ? null : _cancelar,
        style: OutlinedButton.styleFrom(foregroundColor: cs.error),
        icon: const Icon(Icons.close),
        label: const Text('Cancelar viagem'),
      ),
      const SizedBox(height: 20),
    ];
  }
}
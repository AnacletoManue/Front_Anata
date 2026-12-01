import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import '../widgets/anata_logo.dart';

/// Lê um QR e devolve o texto (Navigator.pop com a String).
class ScanQrScreen extends StatefulWidget {
  const ScanQrScreen({super.key});

  @override
  State<ScanQrScreen> createState() => _ScanQrScreenState();
}

class _ScanQrScreenState extends State<ScanQrScreen> {
  final MobileScannerController _controller = MobileScannerController(
    facing: CameraFacing.back,
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );

  bool _feito = false;
  bool _lanternaLigada = false;
  bool _aVerificar = true;
  bool _temPermissao = false;
  bool _bloqueadaParaSempre = false;

  @override
  void initState() {
    super.initState();
    _pedirPermissao();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pedirPermissao() async {
    var estado = await Permission.camera.status;
    if (!estado.isGranted) {
      estado = await Permission.camera.request();
    }
    if (!mounted) return;
    setState(() {
      _temPermissao = estado.isGranted;
      _bloqueadaParaSempre = estado.isPermanentlyDenied;
      _aVerificar = false;
    });
  }

  void _onDetect(BarcodeCapture captura) {
    if (_feito) return;
    for (final b in captura.barcodes) {
      final v = b.rawValue;
      if (v != null && v.isNotEmpty) {
        _feito = true;
        Navigator.pop(context, v);
        return;
      }
    }
  }

  Future<void> _alternarLanterna() async {
    try {
      await _controller.toggleTorch();
      if (mounted) setState(() => _lanternaLigada = !_lanternaLigada);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lanterna não disponível neste dispositivo.')),
      );
    }
  }

  Future<void> _trocarCamara() async {
    try {
      await _controller.switchCamera();
    } catch (_) {}
  }

  Widget _semPermissao() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.no_photography, size: 56),
            const SizedBox(height: 16),
            const Text(
              'É necessária a permissão da câmara para ler o QR Code.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                if (_bloqueadaParaSempre) {
                  await openAppSettings();
                } else {
                  setState(() => _aVerificar = true);
                  await _pedirPermissao();
                }
              },
              child: Text(_bloqueadaParaSempre ? 'Abrir definições' : 'Permitir câmara'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scanner(ColorScheme cs) {
    return Stack(
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: _onDetect,
          errorBuilder: (context, error, child) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Não foi possível abrir a câmara.\n\n'
                'Erro: ${error.errorCode.name}\n'
                '${error.errorDetails?.message ?? ''}',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
        Center(
          child: Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: cs.secondary, width: 3),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnataLogo(size: 32, withShadow: false),
                  SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Aponte a câmara ao QR Code do táxi',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ler QR Code'),
        actions: [
          if (_temPermissao) ...[
            IconButton(
              tooltip: _lanternaLigada ? 'Desligar lanterna' : 'Ligar lanterna',
              icon: Icon(_lanternaLigada ? Icons.flash_on : Icons.flash_off),
              onPressed: _alternarLanterna,
            ),
            IconButton(
              tooltip: 'Trocar câmara',
              icon: const Icon(Icons.cameraswitch),
              onPressed: _trocarCamara,
            ),
          ],
        ],
      ),
      body: _aVerificar
          ? const Center(child: CircularProgressIndicator())
          : !_temPermissao
              ? _semPermissao()
              : _scanner(cs),
    );
  }
}
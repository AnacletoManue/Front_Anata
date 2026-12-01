import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'models/models.dart';
import 'services/api_service.dart';
import 'utils.dart';

/// Pagamentos que têm comprovativo (o servidor só o emite para estes).
bool temComprovativo(Pagamento p) => p.estado == 'confirmado' || p.estado == 'reembolsado';

/// Pede o PDF à API e abre a folha de partilha do sistema (guardar nos Ficheiros, WhatsApp, email...).
/// Em Web, o navegador faz a descarga. Os erros aparecem num snack.
Future<void> baixarComprovativo(BuildContext context, Pagamento p) async {
  try {
    final bytes = await ApiService.instance.descarregarComprovativo(p.id);
    final nome = 'comprovativo-${p.numeroComprovativo ?? p.id}.pdf';

    await Share.shareXFiles(
      [XFile.fromData(bytes, mimeType: 'application/pdf', name: nome)],
      fileNameOverrides: [nome],
      subject: 'Comprovativo de pagamento ANATA',
    );
  } catch (e) {
    if (context.mounted) snack(context, erroTexto(e));
  }
}

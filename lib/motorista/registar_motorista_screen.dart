import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../services/api_service.dart';
import '../utils.dart';
import '../widgets/anata_logo.dart';

/// Pedido de registo de motorista. Não entra logo: a ANATA tem de aprovar a conta.
class RegistarMotoristaScreen extends StatefulWidget {
  const RegistarMotoristaScreen({super.key});

  @override
  State<RegistarMotoristaScreen> createState() => _RegistarMotoristaScreenState();
}

/// Ficheiro escolhido (bytes + nome), compatível com telemóvel e web.
class _Imagem {
  final Uint8List bytes;
  final String nome;
  _Imagem(this.bytes, this.nome);
}

class _RegistarMotoristaScreenState extends State<RegistarMotoristaScreen> {
  final _form = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _telefone = TextEditingController();
  final _email = TextEditingController();
  final _bi = TextEditingController();
  final _carta = TextEditingController();
  final _categoria = TextEditingController();
  final _associado = TextEditingController();
  final _password = TextEditingController();
  final _confirmacao = TextEditingController();

  DateTime? _validade;
  _Imagem? _foto;
  _Imagem? _docBi;
  _Imagem? _docCarta;
  bool _verSenha = false;
  bool _aEnviar = false;

  @override
  void dispose() {
    for (final c in [_nome, _telefone, _email, _bi, _carta, _categoria, _associado, _password, _confirmacao]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<_Imagem?> _escolher({bool permitirCamera = true}) async {
    final origem = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Escolher da galeria'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            if (permitirCamera)
              ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text('Tirar foto'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
          ],
        ),
      ),
    );
    if (origem == null) return null;

    try {
      // Reduz o tamanho para ficar abaixo dos limites da API (4 MB foto, 6 MB documentos).
      final f = await ImagePicker().pickImage(
        source: origem,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (f == null) return null;
      return _Imagem(await f.readAsBytes(), f.name);
    } catch (_) {
      if (mounted) snack(context, 'Não foi possível obter a imagem. Verifique as permissões.');
      return null;
    }
  }

  Future<void> _escolherValidade() async {
    final amanha = DateTime.now().add(const Duration(days: 1));
    final d = await showDatePicker(
      context: context,
      initialDate: _validade ?? DateTime(amanha.year + 1, amanha.month, amanha.day),
      firstDate: amanha,
      lastDate: DateTime(amanha.year + 30),
      helpText: 'Validade da carta',
    );
    if (d != null) setState(() => _validade = d);
  }

  Future<void> _registar() async {
    if (!_form.currentState!.validate()) return;
    if (_validade == null) {
      snack(context, 'Indique a validade da carta de condução.');
      return;
    }
    if (_docBi == null || _docCarta == null) {
      snack(context, 'Anexe a foto do BI e da carta de condução.');
      return;
    }

    setState(() => _aEnviar = true);
    try {
      final msg = await ApiService.instance.registarMotorista(
        nome: _nome.text.trim(),
        telefone: normalizarTelefone(_telefone.text),
        email: _email.text.trim().isEmpty ? null : _email.text.trim(),
        password: _password.text,
        passwordConfirmacao: _confirmacao.text,
        biNumero: _bi.text.trim(),
        cartaNumero: _carta.text.trim(),
        cartaCategoria: _categoria.text.trim(),
        cartaValidade: DateFormat('yyyy-MM-dd').format(_validade!),
        numeroAssociado: _associado.text.trim().isEmpty ? null : _associado.text.trim(),
        docBi: _docBi!.bytes,
        docBiNome: _docBi!.nome,
        docCarta: _docCarta!.bytes,
        docCartaNome: _docCarta!.nome,
        foto: _foto?.bytes,
        fotoNome: _foto?.nome,
      );
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: Colors.green, size: 40),
          title: const Text('Registo recebido'),
          content: Text('$msg\n\nQuando a ANATA aprovar, poderá entrar com o seu telefone e palavra-passe.'),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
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
    final titulo = Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold);

    return Scaffold(
      appBar: AppBar(title: const Text('Registo de motorista')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Center(child: AnataLogo(size: 64)),
            const SizedBox(height: 8),
            Text(
              'O seu registo fica pendente até ser aprovado pela ANATA.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 20),

            Text('Dados pessoais', style: titulo),
            const SizedBox(height: 8),
            _campo(
              _nome,
              'Nome completo',
              icone: Icons.badge_outlined,
              validator: (v) => (v == null || v.trim().length < 3) ? 'Mínimo 3 caracteres' : null,
            ),
            _campo(
              _telefone,
              'Telefone (9 dígitos)',
              icone: Icons.phone_outlined,
              tipo: TextInputType.phone,
              validator: (v) => telefoneValido(v ?? '') ? null : 'Telefone inválido',
            ),
            _campo(
              _email,
              'Email (opcional)',
              icone: Icons.email_outlined,
              tipo: TextInputType.emailAddress,
              validator: (v) {
                final t = (v ?? '').trim();
                return t.isEmpty || t.contains('@') ? null : 'Email inválido';
              },
            ),
            _campo(_associado, 'Nº de associado (opcional)', icone: Icons.confirmation_number_outlined),

            const SizedBox(height: 8),
            Text('Documentos', style: titulo),
            const SizedBox(height: 8),
            _campo(
              _bi,
              'Nº do Bilhete de Identidade',
              icone: Icons.perm_identity,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
            ),
            _campo(
              _carta,
              'Nº da carta de condução',
              icone: Icons.credit_card,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
            ),
            _campo(
              _categoria,
              'Categoria da carta (ex.: B)',
              icone: Icons.category_outlined,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                onTap: _aEnviar ? null : _escolherValidade,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Validade da carta',
                    prefixIcon: Icon(Icons.event),
                  ),
                  child: Text(_validade == null ? 'Toque para escolher' : DateFormat('dd/MM/yyyy').format(_validade!)),
                ),
              ),
            ),
            _anexo(
              'Foto do BI (obrigatório)',
              _docBi,
              () async {
                final i = await _escolher();
                if (i != null) setState(() => _docBi = i);
              },
            ),
            _anexo(
              'Foto da carta de condução (obrigatório)',
              _docCarta,
              () async {
                final i = await _escolher();
                if (i != null) setState(() => _docCarta = i);
              },
            ),
            _anexo(
              'Foto de perfil (opcional)',
              _foto,
              () async {
                final i = await _escolher();
                if (i != null) setState(() => _foto = i);
              },
            ),

            const SizedBox(height: 8),
            Text('Palavra-passe', style: titulo),
            const SizedBox(height: 8),
            _campo(
              _password,
              'Palavra-passe',
              icone: Icons.lock_outline,
              esconder: !_verSenha,
              suporteVisibilidade: true,
              validator: (v) => passwordValida(v ?? '') ? null : 'Mínimo 8 caracteres, com letras e números',
            ),
            _campo(
              _confirmacao,
              'Confirmar palavra-passe',
              icone: Icons.lock_reset,
              esconder: !_verSenha,
              validator: (v) => v == _password.text ? null : 'As palavras-passe não coincidem',
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _aEnviar ? null : _registar,
              child: _aEnviar
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Enviar pedido de registo'),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _anexo(String rotulo, _Imagem? img, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: ListTile(
          leading: img == null
              ? const Icon(Icons.upload_file)
              : ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.memory(img.bytes, width: 44, height: 44, fit: BoxFit.cover),
                ),
          title: Text(rotulo),
          subtitle: Text(img == null ? 'Toque para anexar' : img.nome, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: img == null ? null : const Icon(Icons.check_circle, color: Colors.green),
          onTap: _aEnviar ? null : onTap,
        ),
      ),
    );
  }

  Widget _campo(
    TextEditingController c,
    String label, {
    IconData? icone,
    TextInputType? tipo,
    bool esconder = false,
    bool suporteVisibilidade = false,
    String? Function(String?)? validator,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          keyboardType: tipo,
          obscureText: esconder,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: icone != null ? Icon(icone) : null,
            suffixIcon: suporteVisibilidade
                ? IconButton(
                    icon: Icon(_verSenha ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _verSenha = !_verSenha),
                  )
                : null,
          ),
          validator: validator,
        ),
      );
}

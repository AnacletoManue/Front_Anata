import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../services/auth_state.dart';
import '../utils.dart';
import '../widgets/anata_logo.dart';

class RegistarScreen extends StatefulWidget {
  const RegistarScreen({super.key});

  @override
  State<RegistarScreen> createState() => _RegistarScreenState();
}

class _RegistarScreenState extends State<RegistarScreen> {
  final _form = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _telefone = TextEditingController();
  final _email = TextEditingController();
  final _telPag = TextEditingController();
  final _password = TextEditingController();
  final _confirmacao = TextEditingController();
  bool _aEnviar = false;
  bool _verSenha = false;
  String? _fotoPath;

  @override
  void dispose() {
    for (final c in [_nome, _telefone, _email, _telPag, _password, _confirmacao]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _registar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _aEnviar = true);
    try {
      await context.read<AuthState>().registar(
            nome: _nome.text.trim(),
            telefone: normalizarTelefone(_telefone.text),
            email: _email.text.trim().isEmpty ? null : _email.text.trim(),
            telefonePagamento:
                _telPag.text.trim().isEmpty ? null : normalizarTelefone(_telPag.text),
            password: _password.text,
            confirmacao: _confirmacao.text,
            fotoPath: _fotoPath,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _aEnviar = false);
        snack(context, erroTexto(e));
      }
    }
  }

  Future<void> _escolherFoto() async {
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
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Tirar foto'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            if (_fotoPath != null)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Remover foto'),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _fotoPath = null);
                },
              ),
          ],
        ),
      ),
    );
    if (origem == null) return;

    try {
      // Reduz o tamanho/qualidade para ficar abaixo do limite de 4 MB da API.
      final f = await ImagePicker().pickImage(
        source: origem,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (f != null && mounted) setState(() => _fotoPath = f.path);
    } catch (_) {
      if (mounted) snack(context, 'Não foi possível obter a foto. Verifique as permissões.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Criar conta')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: _aEnviar ? null : _escolherFoto,
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CircleAvatar(
                        radius: 48,
                        backgroundColor: cs.primaryContainer,
                        backgroundImage: _fotoPath != null ? FileImage(File(_fotoPath!)) : null,
                        child: _fotoPath == null
                            ? Icon(Icons.person, size: 48, color: cs.primary)
                            : null,
                      ),
                      CircleAvatar(
                        radius: 15,
                        backgroundColor: cs.secondary,
                        child: const Icon(Icons.edit, size: 15, color: Colors.black87),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                const AnataLogo(size: 56),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Foto de perfil (opcional) • Táxi ANATA',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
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
            _campo(
              _telPag,
              'Telefone para pagamentos (opcional)',
              icone: Icons.payments_outlined,
              tipo: TextInputType.phone,
              validator: (v) {
                final t = (v ?? '').trim();
                return t.isEmpty || telefoneValido(t) ? null : 'Telefone inválido';
              },
            ),
            _campo(
              _password,
              'Palavra-passe',
              icone: Icons.lock_outline,
              esconder: !_verSenha,
              suporteVisibilidade: true,
              validator: (v) => passwordValida(v ?? '')
                  ? null
                  : 'Mínimo 8 caracteres, com letras e números',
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
                  : const Text('Criar conta'),
            ),
          ],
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
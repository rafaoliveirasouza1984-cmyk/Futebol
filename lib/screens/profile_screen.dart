import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../core/errors/error_translator.dart';
import '../models/app_user.dart';
import '../providers/auth_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _clubeController = TextEditingController();

  FootballPosition? _selectedPosition;
  XFile? _selectedImage;
  bool _initialized = false;
  bool _isPickingImage = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _clubeController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    setState(() => _isPickingImage = true);
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        imageQuality: 85,
      );
      if (mounted && image != null) {
        setState(() => _selectedImage = image);
      }
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isPickingImage = false);
    }
  }

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final position = _selectedPosition;
    if (position == null) return;

    setState(() => _isSaving = true);
    try {
      final image = _selectedImage;
      await ref.read(authControllerProvider.notifier).updateProfile(
            posicao: position,
            clubeFavorito: _clubeController.text,
            fotoBytes: image == null ? null : await image.readAsBytes(),
            fotoMimeType: image?.mimeType,
          );
      if (!mounted) return;
      setState(() => _selectedImage = null);
      showSuccessSnackBar(context, 'Perfil atualizado com sucesso.');
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (!_initialized) {
      _clubeController.text = user.clubeFavorito ?? '';
      _selectedPosition = user.posicao;
      _initialized = true;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Meu perfil')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: _profilePhoto(user)),
                    const SizedBox(height: 12),
                    Center(
                      child: OutlinedButton.icon(
                        onPressed:
                            _isPickingImage || _isSaving ? null : _pickPhoto,
                        icon: _isPickingImage
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.photo_library_outlined),
                        label: Text(
                          _selectedImage == null
                              ? 'Escolher foto de perfil'
                              : 'Trocar foto',
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    DropdownButtonFormField<FootballPosition>(
                      initialValue: _selectedPosition,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Posição em campo',
                        prefixIcon: Icon(Icons.sports_soccer),
                      ),
                      items: FootballPosition.values
                          .map(
                            (position) => DropdownMenuItem(
                              value: position,
                              child: Text(position.label),
                            ),
                          )
                          .toList(),
                      onChanged: _isSaving
                          ? null
                          : (position) {
                              setState(() => _selectedPosition = position);
                            },
                      validator: (position) =>
                          position == null ? 'Selecione sua posição.' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _clubeController,
                      enabled: !_isSaving,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        labelText: 'Clube do coração (opcional)',
                        prefixIcon: Icon(Icons.shield_outlined),
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _isSaving ? null : _saveProfile,
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Salvar perfil'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _profilePhoto(AppUser user) {
    final image = _selectedImage;
    final photoUrl = user.fotoUrl;

    return CircleAvatar(
      radius: 58,
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      child: ClipOval(
        child: image != null
            ? Image.file(
                File(image.path),
                width: 112,
                height: 112,
                fit: BoxFit.cover,
              )
            : photoUrl != null && photoUrl.isNotEmpty
                ? Image.network(
                    photoUrl,
                    width: 112,
                    height: 112,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.person_outline,
                      size: 52,
                    ),
                  )
                : const Icon(Icons.person_outline, size: 52),
      ),
    );
  }
}

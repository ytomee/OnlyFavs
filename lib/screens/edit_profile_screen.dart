import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/user_profile.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_nav_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/profile_avatar.dart';

enum _ProfileImage { avatar, banner }

class EditProfileScreen extends StatefulWidget {
  final int userId;
  final int sessionUserId;
  final ProfileService profileService;
  final ValueChanged<int> onTabSelected;

  const EditProfileScreen({
    super.key,
    required this.userId,
    required this.sessionUserId,
    required this.profileService,
    required this.onTabSelected,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const _biographyMaxLength = 500;
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _biography = TextEditingController();
  final _imagePicker = ImagePicker();
  final _selectedImages = <_ProfileImage, Uint8List>{};
  UserProfile? _profile;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isPickingImage = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    if (widget.userId != widget.sessionUserId) {
      setState(() {
        _isLoading = false;
        _loadError = 'Só podes editar o teu perfil.';
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    final result = await widget.profileService.getProfile(
      userId: widget.userId,
      sessionUserId: widget.sessionUserId,
    );
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (result['success'] == true) {
        // Os campos vêm sempre do GET, mesmo que a sessão tenha outros valores.
        final profile = result['profile'] as UserProfile;
        _profile = profile;
        _name.text = profile.name;
        _username.text = profile.username.replaceFirst(RegExp(r'^@+'), '');
        _biography.text = profile.biography;
      } else {
        _loadError = result['message'] as String;
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _biography.dispose();
    super.dispose();
  }

  Future<void> _pickImage(_ProfileImage image) async {
    if (_isPickingImage || _isSaving) return;
    FocusScope.of(context).unfocus();
    setState(() => _isPickingImage = true);
    try {
      final maxDimension = image == _ProfileImage.avatar ? 1024.0 : 1920.0;
      final file = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: maxDimension,
        maxHeight: maxDimension,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (!mounted || file == null) return;
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 1,
        targetHeight: 1,
      );
      try {
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
      if (!mounted) return;
      setState(() => _selectedImages[image] = bytes);
    } catch (_) {
      if (mounted) _showMessage('Não foi possível abrir esta imagem.');
    } finally {
      if (mounted) setState(() => _isPickingImage = false);
    }
  }

  Future<void> _save() async {
    if (_isLoading || _isSaving || _isPickingImage) return;
    final profile = _profile!;
    final onlyImagesChanged =
        _selectedImages.isNotEmpty &&
        _name.text == profile.name &&
        _username.text == profile.username.replaceFirst(RegExp(r'^@+'), '') &&
        _biography.text == profile.biography;
    if (!onlyImagesChanged && !_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);
    final result = await widget.profileService.updateProfile(
      sessionUserId: widget.sessionUserId,
      userId: widget.userId,
      name: _name.text,
      username: _username.text,
      biography: _biography.text,
      avatar: _selectedImages[_ProfileImage.avatar],
      banner: _selectedImages[_ProfileImage.banner],
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (result['success'] == true) {
      Navigator.pop(context, true);
    } else {
      _showMessage(result['message'] as String);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildImageActions() {
    final profile = _profile!;
    final banner = _selectedImages[_ProfileImage.banner] ?? profile.banner;
    final canPick = !_isSaving && !_isPickingImage;
    final actionStyle = TextButton.styleFrom(
      foregroundColor: AppTheme.primaryRed,
      minimumSize: const Size(64, 48),
      padding: const EdgeInsets.symmetric(vertical: 4),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ProfileAvatar(
              image: _selectedImages[_ProfileImage.avatar] ?? profile.avatar,
              size: 72,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextButton(
                    onPressed: canPick
                        ? () => _pickImage(_ProfileImage.avatar)
                        : null,
                    style: actionStyle.copyWith(
                      alignment: Alignment.bottomLeft,
                    ),
                    child: const Text(
                      'Alterar fotografia',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: canPick
                        ? () => _pickImage(_ProfileImage.banner)
                        : null,
                    style: actionStyle.copyWith(alignment: Alignment.topLeft),
                    child: const Text('Alterar banner'),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (banner != null) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              banner,
              height: 88,
              fit: BoxFit.cover,
              semanticLabel: 'Pré-visualização do banner',
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<bool>(
      canPop: !_isSaving,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Editar perfil'),
          backgroundColor: Colors.white,
          foregroundColor: AppTheme.black,
          scrolledUnderElevation: 0,
          leading: IconButton(
            tooltip: 'Voltar',
            onPressed: _isSaving ? null : () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          ),
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: _loadError != null
                          ? Column(
                              children: [
                                Text(_loadError!, textAlign: TextAlign.center),
                                const SizedBox(height: 16),
                                OutlinedButton(
                                  onPressed: _loadProfile,
                                  child: const Text('Tentar novamente'),
                                ),
                              ],
                            )
                          : Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildImageActions(),
                                  const SizedBox(height: 24),
                                  TextFormField(
                                    controller: _name,
                                    enabled: !_isSaving,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Nome',
                                    ),
                                    validator: (value) =>
                                        value == null || value.trim().isEmpty
                                        ? 'Introduz o teu nome.'
                                        : null,
                                  ),
                                  const SizedBox(height: 20),
                                  TextFormField(
                                    controller: _username,
                                    enabled: !_isSaving,
                                    autocorrect: false,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Username',
                                      prefixText: '@',
                                    ),
                                    validator: (value) {
                                      final username = (value ?? '')
                                          .trim()
                                          .replaceFirst(RegExp(r'^@+'), '')
                                          .trim();
                                      if (username.isEmpty) {
                                        return 'Introduz o teu username.';
                                      }
                                      if (RegExp(r'\s').hasMatch(username)) {
                                        return 'O username não pode ter espaços.';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 20),
                                  TextFormField(
                                    controller: _biography,
                                    enabled: !_isSaving,
                                    minLines: 3,
                                    maxLines: 5,
                                    maxLength: _biographyMaxLength,
                                    keyboardType: TextInputType.multiline,
                                    validator: (value) {
                                      final biography = (value ?? '').trim();
                                      if (biography.isEmpty) {
                                        return 'Introduz a tua biografia.';
                                      }
                                      if (biography.characters.length >
                                          _biographyMaxLength) {
                                        return 'A biografia pode ter até 500 caracteres.';
                                      }
                                      return null;
                                    },
                                    decoration: const InputDecoration(
                                      labelText: 'Biografia',
                                      alignLabelWithHint: true,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  const Text(
                                    'Personaliza a forma como a tua comunidade te vê.',
                                    style: TextStyle(
                                      color: AppTheme.grey,
                                      height: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  PrimaryButton(
                                    text: _isSaving
                                        ? 'A guardar...'
                                        : 'Guardar alterações',
                                    onPressed: _isSaving || _isPickingImage
                                        ? null
                                        : _save,
                                  ),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                    onPressed: _isSaving
                                        ? null
                                        : () => Navigator.pop(context),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFFFFF1F2),
                                      foregroundColor: AppTheme.primaryRed,
                                      minimumSize: const Size.fromHeight(52),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: const Text('Cancelar'),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                ),
        ),
        bottomNavigationBar: AppNavBar(
          currentIndex: AppNavBar.profileIndex,
          onTap: _isSaving
              ? null
              : (index) {
                  Navigator.pop(context);
                  widget.onTabSelected(index);
                },
        ),
      ),
    );
  }
}

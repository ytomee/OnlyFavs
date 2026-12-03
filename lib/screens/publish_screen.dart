import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/post_service.dart';
import '../theme/app_theme.dart';
import '../widgets/primary_button.dart';

enum _PublicationAccess {
  subscriptionAndPurchase(3, 'Subscrição + compra individual'),
  subscriptionOnly(2, 'Só subscrição'),
  public(1, 'Público');

  const _PublicationAccess(this.visibilityId, this.label);

  final int visibilityId;
  final String label;
}

class PublishScreen extends StatefulWidget {
  const PublishScreen({
    super.key,
    required this.sessionUserId,
    required this.postService,
    required this.onPublished,
  });

  final int sessionUserId;
  final PostService postService;
  final VoidCallback onPublished;

  @override
  State<PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends State<PublishScreen> {
  static const _maxAttachments = PostService.maxAttachments;
  static const _surface = Color(0xFFF5F5F7);
  static const _border = Color(0xFFE4E4E9);
  static const _muted = Color(0xFF70717D);
  static const _heading = TextStyle(fontSize: 20, fontWeight: FontWeight.w700);

  final _picker = ImagePicker();
  final _description = TextEditingController();
  final _attachments = <XFile>[];
  _PublicationAccess _access = _PublicationAccess.subscriptionAndPurchase;
  bool _isPicking = false;
  bool _isPublishing = false;

  bool get _isBusy => _isPicking || _isPublishing;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickAttachments() async {
    final remaining = _maxAttachments - _attachments.length;
    if (_isBusy || remaining <= 0) return;

    FocusScope.of(context).unfocus();
    setState(() => _isPicking = true);
    try {
      final files = await _picker.pickMultipleMedia(
        limit: remaining,
        requestFullMetadata: false,
      );
      if (!mounted || files.isEmpty) return;
      setState(() => _attachments.addAll(files.take(remaining)));
      if (files.length > remaining) {
        _showMessage('Podes adicionar até $_maxAttachments anexos.');
      }
    } catch (_) {
      if (mounted) _showMessage('Não foi possível abrir os anexos.');
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _publish() async {
    if (_isBusy) return;

    FocusScope.of(context).unfocus();
    setState(() => _isPublishing = true);
    final result = await widget.postService.createPost(
      sessionUserId: widget.sessionUserId,
      description: _description.text,
      visibilityId: _access.visibilityId,
      attachments: List.of(_attachments),
    );
    if (!mounted) return;

    final published = result['success'] == true;
    if (published) _description.clear();
    setState(() {
      _isPublishing = false;
      if (published) {
        _attachments.clear();
        _access = _PublicationAccess.subscriptionAndPurchase;
      }
    });
    _showMessage(
      published ? 'Publicação criada.' : result['message'] as String,
    );
    if (published) widget.onPublished();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  bool _isVideo(XFile file) {
    final mimeType = file.mimeType;
    if (mimeType?.startsWith('video/') == true) return true;
    if (mimeType?.startsWith('image/') == true) return false;
    return const {
      '3g2',
      '3gp',
      'avi',
      'flv',
      'm4v',
      'mkv',
      'mov',
      'mp4',
      'mpeg',
      'mpg',
      'mts',
      'ogv',
      'ts',
      'webm',
      'wmv',
    }.contains(file.name.split('.').last.toLowerCase());
  }

  Widget _descriptionField() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _surface,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: TextField(
        controller: _description,
        readOnly: _isPublishing,
        minLines: 3,
        maxLines: 3,
        maxLength: 4000,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.newline,
        style: const TextStyle(fontSize: 16, color: AppTheme.black),
        decoration: const InputDecoration(
          labelText: 'Descrição',
          hintText: 'Conta a história por trás da publicação...',
          hintMaxLines: 3,
          hintStyle: TextStyle(color: _muted),
          floatingLabelStyle: TextStyle(color: _muted, fontSize: 16),
          floatingLabelBehavior: FloatingLabelBehavior.always,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: EdgeInsets.fromLTRB(14, 16, 14, 18),
          counterText: '',
        ),
      ),
    );
  }

  Widget _attachmentTile(XFile file) {
    final isVideo = _isVideo(file);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 4, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  isVideo ? Icons.play_arrow_outlined : Icons.image_outlined,
                  color: _muted,
                  size: 24,
                ),
                IconButton(
                  tooltip: 'Remover ${file.name}',
                  icon: const Icon(Icons.close, size: 16),
                  color: _muted,
                  onPressed: _isBusy
                      ? null
                      : () => setState(() => _attachments.remove(file)),
                ),
              ],
            ),
            Text(isVideo ? 'Vídeo' : 'Fotografia'),
          ],
        ),
      ),
    );
  }

  Widget _accessOption(_PublicationAccess access) {
    final selected = access == _access;
    final color = selected ? AppTheme.primaryRed : _muted;
    return ChoiceChip(
      label: Text(access.label),
      avatar: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: color,
        size: 16,
      ),
      selected: selected,
      onSelected: _isPublishing
          ? null
          : (_) => setState(() => _access = access),
      showCheckmark: false,
      backgroundColor: _surface,
      selectedColor: AppTheme.lightRed,
      labelStyle: TextStyle(color: color, fontSize: 14),
      shape: const StadiumBorder(),
      side: BorderSide.none,
    );
  }

  @override
  Widget build(BuildContext context) {
    final attachmentCount = _attachments.length;
    return Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _descriptionField(),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Anexos', style: _heading),
                  DecoratedBox(
                    decoration: const ShapeDecoration(
                      color: _surface,
                      shape: StadiumBorder(),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      child: Text(
                        '$attachmentCount / $_maxAttachments',
                        style: const TextStyle(color: _muted),
                      ),
                    ),
                  ),
                ],
              ),
              if (_attachments.isNotEmpty) ...[
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 8.0;
                    final tileMinWidth =
                        96 + MediaQuery.textScalerOf(context).scale(14) - 14;
                    final columns =
                        ((constraints.maxWidth + gap) / (tileMinWidth + gap))
                            .floor()
                            .clamp(1, 3);
                    final width =
                        (constraints.maxWidth - gap * (columns - 1)) / columns;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final file in _attachments)
                          SizedBox(width: width, child: _attachmentTile(file)),
                      ],
                    );
                  },
                ),
              ],
              const SizedBox(height: 16),
              TextButton(
                onPressed: _isBusy || attachmentCount == _maxAttachments
                    ? null
                    : _pickAttachments,
                style: TextButton.styleFrom(
                  backgroundColor: AppTheme.lightRed,
                  disabledBackgroundColor: _surface,
                  foregroundColor: AppTheme.primaryRed,
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Text(
                  _isPicking ? 'A abrir galeria…' : 'Adicionar fotos ou vídeos',
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Máximo de $_maxAttachments anexos por publicação.',
                style: TextStyle(color: _muted),
              ),
              const SizedBox(height: 20),
              const Text('Acesso à publicação', style: _heading),
              const SizedBox(height: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final access in _PublicationAccess.values)
                    _accessOption(access),
                ],
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                text: _isPublishing ? 'A publicar…' : 'Publicar',
                onPressed: _isBusy ? null : _publish,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

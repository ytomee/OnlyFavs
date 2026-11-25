import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';

class AccessSettingsDialog extends StatefulWidget {
  final UserProfile profile;
  final ProfileService profileService;

  const AccessSettingsDialog({
    super.key,
    required this.profile,
    required this.profileService,
  });

  @override
  State<AccessSettingsDialog> createState() => _AccessSettingsDialogState();
}

class _AccessSettingsDialogState extends State<AccessSettingsDialog> {
  static const _muted = Color(0xFF54585F);
  static const _selectedBackground = Color(0xFFF2F3F5);
  static const _selectedForeground = Color(0xFFC81019);

  final _formKey = GlobalKey<FormState>();
  final _monthlyPrice = TextEditingController();
  final _defaultPostPrice = TextEditingController();
  late bool _isPublic;
  bool _isSaving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _isPublic = profile.isPublic;
    _monthlyPrice.text = _formatPrice(profile.monthlyPrice, 9.99);
    _defaultPostPrice.text = _formatPrice(profile.defaultPostPrice, 3.99);
  }

  @override
  void dispose() {
    _monthlyPrice.dispose();
    _defaultPostPrice.dispose();
    super.dispose();
  }

  String _formatPrice(num? price, num fallback) =>
      (price != null && price > 0 ? price : fallback)
          .toStringAsFixed(2)
          .replaceAll('.', ',');

  num? _parsePrice(String value) {
    final text = value.trim();
    if (!RegExp(r'^\d+(?:[,.]\d{1,2})?$').hasMatch(text)) return null;
    final price = num.tryParse(text.replaceAll(',', '.'));
    return price != null && price.isFinite && price > 0 ? price : null;
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final invalidFields = _formKey.currentState!.validateGranularly();
    if (invalidFields.isNotEmpty) {
      final field = invalidFields.first;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!field.mounted) return;
        Scrollable.ensureVisible(
          field.context,
          alignment: 0.5,
          duration: const Duration(milliseconds: 200),
        );
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _isSaving = true;
      _saveError = null;
    });
    final result = await widget.profileService.updateAccess(
      sessionUserId: widget.profile.id,
      isPublic: _isPublic,
      monthlyPrice: _isPublic ? null : _parsePrice(_monthlyPrice.text),
      defaultPostPrice: _isPublic ? null : _parsePrice(_defaultPostPrice.text),
    );
    if (!mounted) return;
    if (result['success'] == true) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _isSaving = false;
      _saveError = result['message'] as String;
    });
  }

  Widget _visibilityOption({
    required bool value,
    required IconData icon,
    required String title,
    required String description,
  }) {
    final selected = value == _isPublic;
    return Material(
      color: selected ? _selectedBackground : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? AppTheme.primaryRed : AppTheme.lightGrey,
          width: 1.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: RadioListTile<bool>(
        value: value,
        enabled: !_isSaving,
        selected: selected,
        controlAffinity: ListTileControlAffinity.trailing,
        secondary: Icon(icon, size: 22),
        horizontalTitleGap: 10,
        minLeadingWidth: 24,
        contentPadding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
        title: Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            description,
            style: const TextStyle(color: _muted, fontSize: 13, height: 1.35),
          ),
        ),
      ),
    );
  }

  Widget _priceField(
    TextEditingController controller, {
    required String label,
    required String description,
    required TextInputAction action,
  }) {
    return TextFormField(
      controller: controller,
      enabled: !_isSaving,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: action,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      decoration: InputDecoration(
        labelText: label,
        suffixText: '€',
        helperText: description,
        helperMaxLines: 6,
        errorMaxLines: 4,
      ),
      validator: (value) {
        final text = (value ?? '').trim();
        if (text.isEmpty) return 'Introduz um preço.';
        if (_parsePrice(text) == null) {
          return 'Introduz um valor positivo com até duas casas decimais.';
        }
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );

    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primary: AppTheme.primaryRed,
          onPrimary: Colors.white,
          secondary: _selectedForeground,
          onSurfaceVariant: _muted,
        ),
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppTheme.primaryRed, width: 1.5),
          ),
        ),
      ),
      child: PopScope<bool>(
        canPop: !_isSaving,
        child: AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          clipBehavior: Clip.antiAlias,
          constraints: const BoxConstraints.tightFor(width: 420),
          insetPadding: const EdgeInsets.all(16),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
          actionsPadding: EdgeInsets.zero,
          title: const Text(
            'Acesso e preços',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppTheme.primaryRed,
            ),
          ),
          scrollable: true,
          content: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Escolhe quem pode ver as tuas publicações.',
                  style: TextStyle(color: _muted),
                ),
                const SizedBox(height: 16),
                RadioGroup<bool>(
                  groupValue: _isPublic,
                  onChanged: (value) {
                    if (_isSaving || value == null) return;
                    FocusScope.of(context).unfocus();
                    setState(() {
                      _isPublic = value;
                      _saveError = null;
                    });
                  },
                  child: Column(
                    children: [
                      _visibilityOption(
                        value: true,
                        icon: Icons.public,
                        title: 'Perfil público',
                        description: 'Publicações abertas a todos.',
                      ),
                      const SizedBox(height: 8),
                      _visibilityOption(
                        value: false,
                        icon: Icons.lock_outline,
                        title: 'Perfil protegido',
                        description: 'Subscrição ou compra individual, quando disponível.',
                      ),
                    ],
                  ),
                ),
                if (!_isPublic) ...[
                  const SizedBox(height: 20),
                  const Text(
                    'Preços',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  _priceField(
                    _monthlyPrice,
                    label: 'Subscrição mensal',
                    description: 'A renovação é manual ao fim de um mês.',
                    action: TextInputAction.next,
                  ),
                  const SizedBox(height: 14),
                  _priceField(
                    _defaultPostPrice,
                    label: 'Preço por publicação',
                    description: 'Valor sugerido quando permites a compra individual de uma nova publicação.',
                    action: TextInputAction.done,
                  ),
                ],
              ],
            ),
          ),
          actions: [
            Container(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppTheme.lightGrey)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_saveError case final error?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          error,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ),
                  OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: 8,
                    children: [
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: _muted,
                          minimumSize: const Size(0, 48),
                          shape: buttonShape,
                        ),
                        onPressed: _isSaving
                            ? null
                            : () => Navigator.pop(context),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          shape: buttonShape,
                        ),
                        onPressed: _isSaving ? null : _save,
                        child: Text(_isSaving ? 'A guardar…' : 'Guardar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

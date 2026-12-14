import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/user_profile.dart';
import '../services/purchase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/primary_button.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/profile_banner.dart';
import '../widgets/reserved_post_content.dart';

const _surfaceColor = Color(0xFFF5F5F7);
const _labelColor = Color(0xFF747680);

String formatPurchaseAmount(num amount) =>
    '${amount.toStringAsFixed(2).replaceAll('.', ',')} €';

class PurchaseScreen extends StatefulWidget {
  const PurchaseScreen.post({
    super.key,
    required this.profile,
    required this.amount,
    required this.sessionUserId,
    required int this.postId,
    this.purchaseService,
  });

  const PurchaseScreen.subscription({
    super.key,
    required this.profile,
    required this.amount,
    required this.sessionUserId,
    this.purchaseService,
  }) : postId = null;

  final UserProfile profile;
  final num amount;
  final int sessionUserId;
  final int? postId;
  final PurchaseService? purchaseService;

  @override
  State<PurchaseScreen> createState() => _PurchaseScreenState();
}

class _PurchaseScreenState extends State<PurchaseScreen> {
  final _formKey = GlobalKey<FormState>();
  late final PurchaseService _purchaseService;
  _CardBrand? _cardBrand;
  bool _isPaying = false;
  String? _error;

  bool get _isSubscription => widget.postId == null;

  @override
  void initState() {
    super.initState();
    _purchaseService = widget.purchaseService ?? PurchaseService();
  }

  @override
  void dispose() {
    if (widget.purchaseService == null) _purchaseService.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    if (_isPaying || !_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isPaying = true;
      _error = null;
    });
    final result = await _purchaseService.confirm(
      sessionUserId: widget.sessionUserId,
      amount: widget.amount,
      postId: widget.postId,
      profileId: _isSubscription ? widget.profile.id : null,
    );
    if (!mounted) return;
    if (result['success'] == true) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Pagamento confirmado.')));
      Navigator.pop(context, true);
      return;
    }

    setState(() {
      _isPaying = false;
      _error = result['message'] as String;
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isSubscription ? 'Comprar subscrição' : 'Comprar post'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.black,
        scrolledUnderElevation: 0,
      ),
      body: PopScope<bool>(
        canPop: !_isPaying,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _surfaceColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_isSubscription) ...[
                            ProfileBanner(image: profile.banner),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                ProfileAvatar(image: profile.avatar, size: 52),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    profile.name,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ] else
                            ReservedPostContent(profile: profile),
                          const SizedBox(height: 14),
                          Text(
                            _isSubscription
                                ? 'Acesso às publicações do perfil durante 1 mês.'
                                : 'Acesso a esta publicação durante 1 mês.',
                            style: const TextStyle(
                              color: _labelColor,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            formatPurchaseAmount(widget.amount),
                            style: const TextStyle(
                              color: AppTheme.primaryRed,
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    _buildPaymentForm(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentForm() {
    final cardBrand = _cardBrand;
    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            readOnly: _isPaying,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableIMEPersonalizedLearning: false,
            decoration: const InputDecoration(labelText: 'Nome no cartão'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Introduz o nome no cartão.'
                : null,
          ),
          const SizedBox(height: 18),
          TextFormField(
            readOnly: _isPaying,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            enableIMEPersonalizedLearning: false,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              TextInputFormatter.withFunction((previous, value) {
                final maxLength =
                    _CardBrand.fromNumber(value.text)?.lengths.last ?? 19;
                return LengthLimitingTextInputFormatter(
                  maxLength,
                  maxLengthEnforcement: MaxLengthEnforcement.enforced,
                ).formatEditUpdate(previous, value);
              }),
            ],
            decoration: InputDecoration(
              labelText: 'Número do cartão de teste',
              suffixIcon: cardBrand == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Image.asset(
                        cardBrand.asset,
                        width: 36,
                        height: 24,
                        cacheWidth: 144,
                        fit: BoxFit.contain,
                        semanticLabel: cardBrand.label,
                      ),
                    ),
            ),
            onChanged: (value) {
              final brand = _CardBrand.fromNumber(value);
              if (brand != _cardBrand) setState(() => _cardBrand = brand);
            },
            validator: (value) {
              final number = value ?? '';
              if (number.isEmpty) return 'Introduz o número do cartão.';
              final brand = _CardBrand.fromNumber(number);
              if (brand == null) return 'Usa um cartão Visa ou Mastercard.';
              return brand.lengths.contains(number.length)
                  ? null
                  : 'Introduz um número de cartão válido.';
            },
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  readOnly: _isPaying,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  enableIMEPersonalizedLearning: false,
                  decoration: const InputDecoration(
                    labelText: 'Validade',
                    hintText: 'MM/AA',
                    errorMaxLines: 2,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(
                      4,
                      maxLengthEnforcement: MaxLengthEnforcement.enforced,
                    ),
                    TextInputFormatter.withFunction(_formatExpiry),
                  ],
                  validator: _validateExpiry,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  readOnly: _isPaying,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  obscureText: true,
                  enableIMEPersonalizedLearning: false,
                  decoration: const InputDecoration(
                    labelText: 'CVC',
                    errorMaxLines: 2,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(
                      3,
                      maxLengthEnforcement: MaxLengthEnforcement.enforced,
                    ),
                  ],
                  validator: (value) =>
                      value?.length == 3 ? null : 'Introduz os 3 dígitos.',
                  onFieldSubmitted: (_) => _pay(),
                ),
              ),
            ],
          ),
          if (_error case final error?) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: const TextStyle(color: AppTheme.primaryRed),
              ),
            ),
          ],
          const SizedBox(height: 18),
          PrimaryButton(
            text: _isPaying ? 'A processar pagamento…' : 'Realizar pagamento',
            onPressed: _isPaying ? null : _pay,
          ),
        ],
      ),
    );
  }

  static TextEditingValue _formatExpiry(
    TextEditingValue _,
    TextEditingValue value,
  ) {
    final text = value.text;
    if (text.length <= 2) return value;
    int offset(int index) => index > 2 ? index + 1 : index;
    return TextEditingValue(
      text: '${text.substring(0, 2)}/${text.substring(2)}',
      selection: TextSelection(
        baseOffset: offset(value.selection.baseOffset),
        extentOffset: offset(value.selection.extentOffset),
      ),
    );
  }

  static String? _validateExpiry(String? value) {
    if (value == null || value.length != 5) return 'Usa MM/AA.';
    final month = int.parse(value.substring(0, 2));
    if (month < 1 || month > 12) return 'Mês inválido.';
    final year = 2000 + int.parse(value.substring(3));
    final now = DateTime.now();
    if (DateTime(year, month + 1).isAfter(now)) return null;
    return 'Cartão expirado.';
  }
}

enum _CardBrand {
  visa('Visa', 'assets/cards/visa.png', [13, 16, 19]),
  mastercard('Mastercard', 'assets/cards/mastercard.png', [16]);

  const _CardBrand(this.label, this.asset, this.lengths);

  final String label;
  final String asset;
  final List<int> lengths;

  static _CardBrand? fromNumber(String number) {
    if (number.startsWith('4')) return visa;
    if (number.length >= 2 && number.startsWith('5')) {
      final prefix = int.parse(number.substring(0, 2));
      if (prefix >= 51 && prefix <= 55) return mastercard;
    }
    if (number.length >= 4 && number.startsWith('2')) {
      final prefix = int.parse(number.substring(0, 4));
      if (prefix >= 2221 && prefix <= 2720) return mastercard;
    }
    return null;
  }
}

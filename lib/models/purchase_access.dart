import 'dart:typed_data';

import 'profile_image_content.dart';

enum PurchaseAccessStatus { active, expired, declined, pending }

class PurchaseAccess {
  const PurchaseAccess._({
    required this.profileId,
    required this.postId,
    required this.title,
    required this.accountName,
    required this.avatar,
    required this._reportedStatus,
    required this.endsAt,
    required this.canOpen,
    required this.renewalAmount,
  });

  final int? profileId;
  final int? postId;
  final String title;
  final String accountName;
  final Uint8List? avatar;
  final PurchaseAccessStatus? _reportedStatus;
  final DateTime? endsAt;
  final bool canOpen;
  final num? renewalAmount;

  bool get isSubscription => postId == null;

  PurchaseAccessStatus get status {
    final reportedStatus = _reportedStatus;
    if (reportedStatus != null &&
        reportedStatus != PurchaseAccessStatus.active) {
      return reportedStatus;
    }
    return endsAt!.isAfter(DateTime.now())
        ? PurchaseAccessStatus.active
        : PurchaseAccessStatus.expired;
  }

  factory PurchaseAccess.fromJson(Map<String, dynamic> json) {
    final profileId = json['ProfileId'];
    final postId = json['PostId'];
    final title = _readText(json['Title']);
    final renewalAmount = json['RenewalAmount'];
    final end = json['EndsAt'];
    final endsAt = end is String ? DateTime.tryParse(end) : null;
    final status = switch (json['Status']) {
      null => null,
      'Active' => PurchaseAccessStatus.active,
      'Expired' => PurchaseAccessStatus.expired,
      'Declined' => PurchaseAccessStatus.declined,
      'Pending' => PurchaseAccessStatus.pending,
      _ => throw const FormatException('Estado de acesso inválido.'),
    };
    if ((profileId != null && (profileId is! int || profileId < 0)) ||
        (postId != null && (postId is! int || postId < 0)) ||
        ((profileId == null || profileId == 0) &&
            (postId == null || postId == 0)) ||
        ((status == null ||
                status == PurchaseAccessStatus.active ||
                status == PurchaseAccessStatus.expired) &&
            endsAt == null)) {
      throw const FormatException('Dados de acesso inválidos.');
    }

    final creatorId = profileId == 0 ? null : profileId as int?;
    final purchasePostId = postId == 0 ? null : postId as int?;
    final accountName =
        _readText(json['AccountName']) ??
        _readText(json['ProfileName']) ??
        (purchasePostId == null ? title : null) ??
        'Perfil';
    final canOpen = json['CanOpen'];
    return PurchaseAccess._(
      profileId: creatorId,
      postId: purchasePostId,
      title: title ?? 'Publicação',
      accountName: accountName,
      avatar:
          decodeProfileImage(json['AvatarBinary']) ??
          decodeProfileImage(json['Avatar']),
      reportedStatus: status,
      endsAt: endsAt,
      canOpen: creatorId != null && (canOpen == null || canOpen == true),
      renewalAmount:
          renewalAmount is num && renewalAmount.isFinite && renewalAmount > 0
          ? renewalAmount
          : null,
    );
  }

  static String? _readText(Object? value) {
    if (value is! String) return null;
    final text = value.trim();
    return text.isEmpty ? null : text;
  }
}

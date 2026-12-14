import 'dart:typed_data';

import 'profile_image_content.dart';

class UserProfile {
  final int id;
  final String name;
  final String username;
  final String biography;
  final bool isPublic;
  final bool isSubscribed;
  final num? monthlyPrice;
  final num? defaultPostPrice;
  final int publicationCount;
  final int photoCount;
  final int videoCount;
  final Uint8List? avatar;
  final Uint8List? banner;

  String get handle => username.startsWith('@') ? username : '@$username';

  const UserProfile({
    required this.id,
    required this.name,
    required this.username,
    required this.biography,
    required this.isPublic,
    this.isSubscribed = false,
    this.monthlyPrice,
    this.defaultPostPrice,
    required this.publicationCount,
    required this.photoCount,
    required this.videoCount,
    this.avatar,
    this.banner,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final defaultPostPrice = json['PostPrice'] ?? json['DefaultPostPrice'];
    if (json['Id'] is! int ||
        (json['Id'] as int) <= 0 ||
        json['Name'] is! String ||
        (json['Name'] as String).trim().isEmpty ||
        json['Username'] is! String ||
        (json['Username'] as String).trim().isEmpty ||
        (json['Biography'] != null && json['Biography'] is! String) ||
        (json['IsPublic'] != null && json['IsPublic'] is! bool) ||
        (json['IsSubscribed'] != null && json['IsSubscribed'] is! bool) ||
        !_isPrice(json['MonthlyPrice']) ||
        !_isPrice(defaultPostPrice) ||
        !_isCount(json['PublicationCount']) ||
        !_isCount(json['PhotoCount']) ||
        !_isCount(json['VideoCount'])) {
      throw const FormatException('Dados do perfil inválidos.');
    }
    return UserProfile(
      id: json['Id'] as int,
      name: json['Name'] as String,
      username: json['Username'] as String,
      // O OutSystems pode omitir atributos com valores vazios ou por defeito.
      biography: json['Biography'] as String? ?? '',
      isPublic: json['IsPublic'] as bool? ?? false,
      isSubscribed: json['IsSubscribed'] as bool? ?? false,
      monthlyPrice: json['MonthlyPrice'] as num?,
      defaultPostPrice: defaultPostPrice as num?,
      publicationCount: json['PublicationCount'] as int? ?? 0,
      photoCount: json['PhotoCount'] as int? ?? 0,
      videoCount: json['VideoCount'] as int? ?? 0,
      avatar: decodeProfileImage(json['Avatar']),
      banner: decodeProfileImage(json['Banner']),
    );
  }

  static bool _isCount(dynamic value) =>
      value == null || (value is int && value >= 0);

  static bool _isPrice(dynamic value) =>
      value == null || (value is num && value.isFinite && value >= 0);
}

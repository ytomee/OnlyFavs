import 'dart:typed_data';

import 'profile_image_content.dart';

class SearchUser {
  final int? id;
  final String name;
  final String username;
  final Uint8List? avatar;

  const SearchUser({
    required this.id,
    required this.name,
    required this.username,
    required this.avatar,
  });

  factory SearchUser.fromJson(Map<String, dynamic> json) {
    final id = json['Id'];
    final name = json['Name'];
    final username = json['Username'];
    if (name is! String ||
        name.trim().isEmpty ||
        username is! String ||
        username.trim().isEmpty) {
      throw const FormatException('Dados do utilizador inválidos.');
    }

    return SearchUser(
      id: id is int && id > 0 ? id : null,
      name: name.trim(),
      username: username.trim().replaceFirst(RegExp(r'^@+'), ''),
      avatar: decodeProfileImage(json['Content']),
    );
  }
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:mime/mime.dart';

import 'profile_image_content.dart';

class ProfilePost {
  final int? id;
  final bool isVisible;
  final String description;
  final String accountName;
  final Uint8List? profilePicture;
  final DateTime? createdOn;
  final int likesCount;
  final bool isLikedByMe;
  final List<PostAttachment> attachments;
  final List<PostComment> comments;

  const ProfilePost._({
    required this.id,
    required this.isVisible,
    required this.description,
    required this.accountName,
    required this.profilePicture,
    required this.createdOn,
    required this.likesCount,
    required this.isLikedByMe,
    required this.attachments,
    required this.comments,
  });

  ProfilePost withLike({required int likesCount, required bool isLikedByMe}) =>
      ProfilePost._(
        id: id,
        isVisible: isVisible,
        description: description,
        accountName: accountName,
        profilePicture: profilePicture,
        createdOn: createdOn,
        likesCount: likesCount,
        isLikedByMe: isLikedByMe,
        attachments: attachments,
        comments: comments,
      );

  static List<ProfilePost> readOutput(Object? output) => [
    for (final post in _records(output))
      if (post['PostQuery'] case final Map<String, dynamic> query)
        ProfilePost._fromJson(query, post),
  ];

  factory ProfilePost._fromJson(
    Map<String, dynamic> query,
    Map<String, dynamic> post,
  ) {
    final id = query['Id'];
    final isVisible = query['IsVisible'] == true;
    final likes = query['Likes'];
    return ProfilePost._(
      id: id is int && id > 0 ? id : null,
      isVisible: isVisible,
      description: _text(query['Description']),
      accountName: _text(query['AccountName']),
      profilePicture: decodeProfileImage(query['ProfilePicture']),
      createdOn: DateTime.tryParse(_text(query['CreatedOn'])),
      likesCount: likes is int && likes >= 0 ? likes : 0,
      isLikedByMe: query['IsLikedByMe'] == true,
      attachments: isVisible
          ? List.unmodifiable(
              _records(post['Attachments'])
                  .map((attachment) => _text(attachment['Content']))
                  .where((content) => content.isNotEmpty)
                  .map(PostAttachment.new),
            )
          : const [],
      comments: List.unmodifiable(
        _records(post['Comments']).map(PostComment._fromJson),
      ),
    );
  }
}

class PostAttachment {
  final String content;

  PostAttachment(this.content);

  late final ({Uint8List? bytes, String type}) decoded = _decode();

  ({Uint8List? bytes, String type}) _decode() {
    try {
      final data = content.startsWith('data:') ? UriData.parse(content) : null;
      final bytes = data?.contentAsBytes() ?? base64Decode(content);
      if (bytes.isEmpty) return (bytes: null, type: '');

      final declaredType = data?.mimeType ?? '';
      final type =
          declaredType.startsWith('image/') || declaredType.startsWith('video/')
          ? declaredType
          : _detectType(bytes);
      return (bytes: bytes, type: type);
    } on FormatException {
      return (bytes: null, type: '');
    }
  }

  String _detectType(Uint8List bytes) {
    final detectedType = lookupMimeType('', headerBytes: bytes);
    if (detectedType == 'audio/weba') return 'video/webm';
    if (detectedType != null) return detectedType;
    if (bytes.length >= 12 && String.fromCharCodes(bytes, 4, 8) == 'ftyp') {
      return switch (String.fromCharCodes(bytes, 8, 12)) {
        'qt  ' => 'video/quicktime',
        'avif' || 'avis' => 'image/avif',
        'hevc' || 'hevx' || 'msf1' => 'image/heif',
        _ => 'video/mp4',
      };
    }
    return '';
  }
}

class PostComment {
  final String name;
  final String content;
  final DateTime? createdOn;

  const PostComment._({
    required this.name,
    required this.content,
    required this.createdOn,
  });

  factory PostComment._fromJson(Map<String, dynamic> json) => PostComment._(
    name: _text(json['Name']),
    content: _text(json['Content']),
    createdOn: DateTime.tryParse(_text(json['CreatedOn'])),
  );
}

Iterable<Map<String, dynamic>> _records(Object? value) =>
    value is List ? value.whereType<Map<String, dynamic>>() : const [];

String _text(Object? value) => value is String ? value.trim() : '';

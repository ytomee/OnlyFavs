import '../models/purchase_access.dart';
import 'api_client.dart';

class PurchaseService {
  PurchaseService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<({List<PurchaseAccess> accesses, String? error})> getMine({
    required int sessionUserId,
  }) async {
    final result = await _apiClient.get(
      '/Purchases/Mine',
      queryParameters: {'SessionUserId': '$sessionUserId'},
    );
    if (result['statusCode'] == 404) {
      return (
        accesses: const <PurchaseAccess>[],
        error: 'A lista de acessos está indisponível.',
      );
    }
    if (result['success'] != true) {
      return (
        accesses: const <PurchaseAccess>[],
        error: result['message'] as String,
      );
    }

    final data = result['data'] as Map<String, dynamic>;
    final status = data['APIResponse'];
    if (status is! Map<String, dynamic> || status['Success'] != true) {
      final message = status is Map<String, dynamic> ? status['Message'] : null;
      return (
        accesses: const <PurchaseAccess>[],
        error: message is String && message.trim().isNotEmpty
            ? message.trim()
            : 'Não foi possível carregar os teus acessos.',
      );
    }
    final rows = data['AccessList'] ?? const [];
    try {
      if (rows is! List) throw const FormatException();
      return (
        accesses: [
          for (final row in rows)
            PurchaseAccess.fromJson(
              row is Map<String, dynamic> ? row : throw const FormatException(),
            ),
        ],
        error: null,
      );
    } on FormatException {
      return (
        accesses: const <PurchaseAccess>[],
        error: 'O servidor devolveu uma lista de acessos inválida.',
      );
    }
  }

  Future<Map<String, dynamic>> confirm({
    required int sessionUserId,
    required num amount,
    int? postId,
    int? profileId,
  }) async {
    if ((postId == null) == (profileId == null)) {
      throw ArgumentError('Indica um PostId ou um ProfileId.');
    }

    final result = await _apiClient.post(
      '/Purchases/Confirm',
      body: {
        'SessionUserId': sessionUserId,
        'PostId': ?postId,
        'ProfileId': ?profileId,
        'Amount': amount,
      },
    );
    if (result['timedOut'] == true) {
      return {
        'success': false,
        'message': 'O servidor demorou a responder. Verifica se já tens acesso antes de repetires o pagamento.',
      };
    }
    if (result['success'] != true) return result;

    final data = result['data'] as Map<String, dynamic>;
    final status = data['APIResponse'] is Map<String, dynamic>
        ? data['APIResponse'] as Map<String, dynamic>
        : data;
    if (status['Success'] == true) return {'success': true};

    final message = status['Message'];
    return {
      'success': false,
      'message': message is String && message.trim().isNotEmpty
          ? message.trim()
          : 'Não foi possível confirmar o pagamento.',
    };
  }

  void dispose() => _apiClient.dispose();
}

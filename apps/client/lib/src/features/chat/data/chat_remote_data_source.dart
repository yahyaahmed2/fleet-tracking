import 'package:dio/dio.dart';

class ChatParticipant {
  const ChatParticipant({required this.id, required this.email});

  factory ChatParticipant.fromJson(Object? value) {
    if (value is! Map) {
      throw const FormatException('Chat participant must be an object.');
    }
    final json = Map<String, dynamic>.from(value);
    if (json['id'] is! String || json['email'] is! String) {
      throw const FormatException('Chat participant has invalid fields.');
    }
    return ChatParticipant(
      id: json['id'] as String,
      email: json['email'] as String,
    );
  }

  final String id;
  final String email;
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.content,
    required this.createdAt,
  });

  factory ChatMessage.fromJson(Object? value) {
    if (value is! Map) {
      throw const FormatException('Chat message must be an object.');
    }
    final json = Map<String, dynamic>.from(value);
    final createdAt = json['createdAt'] is String
        ? DateTime.tryParse(json['createdAt'] as String)
        : null;
    if (json['_id'] is! String ||
        json['sender'] is! String ||
        json['content'] is! String ||
        createdAt == null) {
      throw const FormatException('Chat message has invalid fields.');
    }
    return ChatMessage(
      id: json['_id'] as String,
      senderId: json['sender'] as String,
      content: json['content'] as String,
      createdAt: createdAt,
    );
  }

  final String id;
  final String senderId;
  final String content;
  final DateTime createdAt;
}

class ChatRequestException implements Exception {
  const ChatRequestException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ChatRemoteDataSource {
  const ChatRemoteDataSource({required this._dio});

  final Dio _dio;

  Future<List<ChatParticipant>> searchParticipants(String query) =>
      _request(() async {
        final response = await _dio.get<Object?>(
          '/api/chat/participants',
          queryParameters: {'query': query},
        );
        final data = _data(response.data);
        if (data is! List) {
          throw const FormatException('Participants response is invalid.');
        }
        return data.map(ChatParticipant.fromJson).toList();
      });

  Future<String> createChat(String participantId) => _request(() async {
    final response = await _dio.post<Object?>(
      '/api/chats',
      data: {'participantId': participantId},
    );
    final data = _data(response.data);
    if (data is! Map || data['_id'] is! String) {
      throw const FormatException('Chat response is invalid.');
    }
    return data['_id'] as String;
  });

  Future<List<ChatMessage>> fetchMessages(String chatId) => _request(() async {
    final response = await _dio.get<Object?>(
      '/api/chats/$chatId/messages',
      queryParameters: const {'page': 1, 'limit': 100},
    );
    final data = _data(response.data);
    if (data is! List) {
      throw const FormatException('Messages response is invalid.');
    }
    return data.map(ChatMessage.fromJson).toList();
  });

  Future<ChatMessage> sendMessage(String chatId, String content) =>
      _request(() async {
        final response = await _dio.post<Object?>(
          '/api/chats/$chatId/messages',
          data: {'content': content},
        );
        return ChatMessage.fromJson(_data(response.data));
      });

  Object? _data(Object? response) {
    if (response is! Map || !response.containsKey('data')) {
      throw const FormatException('Chat response has an invalid format.');
    }
    return response['data'];
  }

  Future<T> _request<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (error) {
      final body = error.response?.data;
      final message = body is Map ? body['error'] : null;
      throw ChatRequestException(
        message is String
            ? message
            : 'Chat request failed. Check your connection.',
      );
    }
  }
}

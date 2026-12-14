import 'package:client/src/features/chat/data/chat_remote_data_source.dart';
import 'package:client/src/features/chat/presentation/pages/chat_page.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeChatRemoteDataSource extends ChatRemoteDataSource {
  _FakeChatRemoteDataSource() : super(dio: Dio());

  final participant = const ChatParticipant(
    id: '507f1f77bcf86cd799439011',
    email: 'alex@example.com',
  );
  String? sentContent;

  @override
  Future<List<ChatParticipant>> searchParticipants(String query) async => [
    participant,
  ];

  @override
  Future<String> createChat(String participantId) async => 'chat-1';

  @override
  Future<List<ChatMessage>> fetchMessages(String chatId) async => [];

  @override
  Future<ChatMessage> sendMessage(String chatId, String content) async {
    sentContent = content;
    return ChatMessage(
      id: 'message-1',
      senderId: 'current-user',
      content: content,
      createdAt: DateTime.utc(2026),
    );
  }
}

void main() {
  testWidgets('finds a user, opens a conversation, and sends a message', (
    tester,
  ) async {
    final dataSource = _FakeChatRemoteDataSource();
    await tester.pumpWidget(
      MaterialApp(home: ChatPage(dataSource: dataSource, socketUrl: 'http://localhost:3000', accessToken: 'test-token')),
    );

    await tester.enterText(find.byKey(const Key('participant-search')), 'alex');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('alex@example.com'), findsOneWidget);

    await tester.tap(find.text('alex@example.com'));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('message-input')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('message-input')), 'Hello');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pump();
    await tester.pump();

    expect(dataSource.sentContent, 'Hello');
    expect(find.text('Hello'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}

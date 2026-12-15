import 'package:client/src/core/network/socket/socket_service.dart';
import 'package:client/src/core/network/socket/socket_state.dart';
import 'package:client/src/features/chat/data/chat_remote_data_source.dart';
import 'package:client/src/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:client/src/features/chat/presentation/pages/chat_page.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSocketService extends Cubit<SocketState> implements SocketService {
  _FakeSocketService()
    : super(const SocketState(status: SocketStatus.connected));

  final Map<String, Set<void Function(dynamic)>> _eventHandlers = {};
  final List<MapEntry<String, dynamic>> emitted = [];

  @override
  SocketEventSubscription onEvent(
    String event,
    void Function(dynamic data) handler,
  ) {
    final handlers = _eventHandlers.putIfAbsent(
      event,
      () => <void Function(dynamic)>{},
    );
    handlers.add(handler);
    return _FakeSocketEventSubscription(() => handlers.remove(handler));
  }

  @override
  void emitEvent(String event, [dynamic data]) {
    emitted.add(MapEntry(event, data));
  }

  void setStatus(SocketStatus status) {
    emit(state.copyWith(status: status));
  }

  void receive(String event, dynamic payload) {
    for (final handler in _eventHandlers[event]?.toList() ?? const []) {
      handler(payload);
    }
  }
}

class _FakeSocketEventSubscription implements SocketEventSubscription {
  _FakeSocketEventSubscription(this._onCancel);

  final void Function() _onCancel;
  bool _isCancelled = false;

  @override
  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    _onCancel();
  }
}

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
    final socketService = _FakeSocketService();
    final chatCubit = ChatCubit(
      dataSource: dataSource,
      socketService: socketService,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider(create: (_) => chatCubit, child: const ChatPage()),
      ),
    );

    await tester.enterText(find.byKey(const Key('participant-search')), 'alex');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('alex@example.com'), findsOneWidget);

    await tester.tap(find.text('alex@example.com'));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('message-input')), findsOneWidget);
    expect(
      socketService.emitted.where((event) => event.key == 'chat:join').length,
      1,
    );

    socketService.receive('chat:message', {
      'chatId': 'chat-1',
      'message': {
        '_id': 'message-live',
        'sender': '507f1f77bcf86cd799439011',
        'content': 'Live message',
        'createdAt': '2026-01-01T00:00:00.000Z',
      },
    });
    await tester.pump();
    await tester.pump();
    expect(chatCubit.state.messages, hasLength(1));
    expect(find.text('Live message'), findsOneWidget);

    socketService.setStatus(SocketStatus.reconnecting);
    socketService.setStatus(SocketStatus.connected);
    await tester.pump();
    expect(
      socketService.emitted.where((event) => event.key == 'chat:join').length,
      2,
    );

    await tester.enterText(find.byKey(const Key('message-input')), 'Hello');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pump();
    await tester.pump();

    expect(dataSource.sentContent, 'Hello');
    expect(find.text('Hello'), findsOneWidget);

    await tester.tap(find.byTooltip('Choose another user'));
    await tester.pump();
    expect(
      socketService.emitted.where((event) => event.key == 'chat:leave').length,
      1,
    );

    await tester.pumpWidget(const SizedBox());
    await socketService.close();
  });
}

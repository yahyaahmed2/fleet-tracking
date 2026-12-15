import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:client/src/core/network/socket/socket_service.dart';
import 'package:client/src/core/network/socket/socket_state.dart';
import 'package:client/src/features/chat/data/chat_remote_data_source.dart';
import 'package:client/src/features/chat/presentation/cubit/chat_state.dart';

class ChatCubit extends Cubit<ChatState> {
  ChatCubit({
    required this._dataSource,
    required SocketService socketService,
  }) : _socketService = socketService,
      super(ChatState(connectionStatus: socketService.state.status)) {
    _socketStateSubscription = _socketService.stream.listen(_onSocketState);
  }

  final ChatRemoteDataSource _dataSource;
  final SocketService _socketService;
  late final StreamSubscription<SocketState> _socketStateSubscription;
  SocketEventSubscription? _messageSubscription;
  SocketEventSubscription? _errorSubscription;
  String? _activeChatId;
  int _searchVersion = 0;
  int _conversationVersion = 0;
  int _messagesVersion = 0;

  Future<void> searchParticipants(String query) async {
    final trimmedQuery = query.trim();
    final version = ++_searchVersion;
    if (trimmedQuery.length < 2) {
      emit(state.copyWith(
        participants: const [],
        isSearching: false,
        clearError: true,
      ));
      return;
    }

    emit(state.copyWith(
      participants: const [],
      isSearching: true,
      clearError: true,
    ));
    try {
      final participants = await _dataSource.searchParticipants(trimmedQuery);
      if (isClosed || version != _searchVersion) return;
      emit(state.copyWith(participants: participants));
    } catch (error) {
      if (isClosed || version != _searchVersion) return;
      emit(state.copyWith(error: error.toString()));
    } finally {
      if (!isClosed && version == _searchVersion) {
        emit(state.copyWith(isSearching: false));
      }
    }
  }

  Future<void> openConversation(ChatParticipant participant) async {
    final version = ++_conversationVersion;
    emit(state.copyWith(isOpeningChat: true, clearError: true));
    try {
      final chatId = await _dataSource.createChat(participant.id);
      if (isClosed || version != _conversationVersion) return;

      _activateConversation(chatId, participant);
      emit(state.copyWith(
        isOpeningChat: false,
      ));
      await loadMessages();
    } catch (error) {
      if (isClosed || version != _conversationVersion) return;
      emit(state.copyWith(isOpeningChat: false, error: error.toString()));
    }
  }

  void _activateConversation(
    String chatId,
    ChatParticipant participant,
  ) {
    _leaveConversation();
    _activeChatId = chatId;
    _messageSubscription = _socketService.onEvent(
      'chat:message',
      _onSocketMessage,
    );
    _errorSubscription = _socketService.onEvent(
      'chat:error',
      _onSocketError,
    );
    emit(state.copyWith(
      participant: participant,
      chatId: chatId,
      messages: const [],
      isLoadingMessages: false,
      isSending: false,
      connectionStatus: _socketService.state.status,
      clearError: true,
    ));
    if (_socketService.state.isConnected) {
      _socketService.emitEvent('chat:join', chatId);
    }
  }

  Future<void> loadMessages() async {
    final chatId = _activeChatId;
    if (chatId == null || state.isLoadingMessages) return;
    final version = ++_messagesVersion;
    emit(state.copyWith(isLoadingMessages: true, clearError: true));
    try {
      final messages = await _dataSource.fetchMessages(chatId);
      if (isClosed || chatId != _activeChatId || version != _messagesVersion) {
        return;
      }
      emit(state.copyWith(messages: _mergeMessages(messages, state.messages)));
    } catch (error) {
      if (isClosed || chatId != _activeChatId || version != _messagesVersion) {
        return;
      }
      emit(state.copyWith(error: error.toString()));
    } finally {
      if (!isClosed && chatId == _activeChatId && version == _messagesVersion) {
        emit(state.copyWith(isLoadingMessages: false));
      }
    }
  }

  Future<bool> sendMessage(String content) async {
    final chatId = _activeChatId;
    final trimmedContent = content.trim();
    if (chatId == null || trimmedContent.isEmpty || state.isSending) {
      return false;
    }
    emit(state.copyWith(isSending: true, clearError: true));
    try {
      final message = await _dataSource.sendMessage(chatId, trimmedContent);
      if (isClosed || chatId != _activeChatId) return false;
      emit(state.copyWith(messages: _mergeMessages(state.messages, [message])));
      return true;
    } catch (error) {
      if (!isClosed && chatId == _activeChatId) {
        emit(state.copyWith(error: error.toString()));
      }
      return false;
    } finally {
      if (!isClosed && chatId == _activeChatId) {
        emit(state.copyWith(isSending: false));
      }
    }
  }

  void _onSocketState(SocketState socketState) {
    if (isClosed) return;
    emit(state.copyWith(connectionStatus: socketState.status));
    final chatId = _activeChatId;
    if (chatId != null && socketState.isConnected) {
      _socketService.emitEvent('chat:join', chatId);
    }
  }

  void _onSocketMessage(dynamic payload) {
    final chatId = _activeChatId;
    if (chatId == null || payload is! Map || payload['chatId'] != chatId) {
      return;
    }
    try {
      final message = ChatMessage.fromJson(payload['message']);
      emit(state.copyWith(messages: _mergeMessages(state.messages, [message])));
    } catch (error) {
      _setError('Could not read incoming chat message: $error');
    }
  }

  void _onSocketError(dynamic payload) {
    final message = payload is Map
        ? payload['message'] ?? payload['error']
        : payload;
    _setError(message?.toString() ?? 'Chat socket error.');
  }

  void _setError(String error) {
    if (!isClosed) emit(state.copyWith(error: error));
  }

  List<ChatMessage> _mergeMessages(
    Iterable<ChatMessage> first,
    Iterable<ChatMessage> second,
  ) {
    final messagesById = <String, ChatMessage>{};
    for (final message in [...first, ...second]) {
      messagesById[message.id] = message;
    }
    final messages = messagesById.values.toList()
      ..sort((left, right) => left.createdAt.compareTo(right.createdAt));
    return messages;
  }

  void closeConversation() {
    _conversationVersion++;
    _messagesVersion++;
    _leaveConversation();
    emit(state.copyWith(
      participants: state.participants,
      messages: const [],
      clearParticipant: true,
      clearChatId: true,
      isOpeningChat: false,
      isLoadingMessages: false,
      isSending: false,
      clearError: true,
    ));
  }

  void _leaveConversation() {
    final chatId = _activeChatId;
    _activeChatId = null;
    if (chatId != null && _socketService.state.isConnected) {
      _socketService.emitEvent('chat:leave', chatId);
    }
    _messageSubscription?.cancel();
    _errorSubscription?.cancel();
    _messageSubscription = null;
    _errorSubscription = null;
  }

  @override
  Future<void> close() async {
    _conversationVersion++;
    _messagesVersion++;
    _leaveConversation();
    await _socketStateSubscription.cancel();
    return super.close();
  }
}

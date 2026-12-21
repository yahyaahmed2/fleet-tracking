import 'package:equatable/equatable.dart';

import 'package:client/src/core/network/socket/socket_state.dart';
import 'package:client/src/features/chat/data/chat_remote_data_source.dart';

class ChatState extends Equatable {
  const ChatState({
    this.participants = const [],
    this.messages = const [],
    this.participant,
    this.chatId,
    this.connectionStatus = SocketStatus.initial,
    this.isSearching = false,
    this.isOpeningChat = false,
    this.isLoadingMessages = false,
    this.isSending = false,
    this.error,
  });

  final List<ChatParticipant> participants;
  final List<ChatMessage> messages;
  final ChatParticipant? participant;
  final String? chatId;
  final SocketStatus connectionStatus;
  final bool isSearching;
  final bool isOpeningChat;
  final bool isLoadingMessages;
  final bool isSending;
  final String? error;

  ChatState copyWith({
    List<ChatParticipant>? participants,
    List<ChatMessage>? messages,
    ChatParticipant? participant,
    bool clearParticipant = false,
    String? chatId,
    bool clearChatId = false,
    SocketStatus? connectionStatus,
    bool? isSearching,
    bool? isOpeningChat,
    bool? isLoadingMessages,
    bool? isSending,
    String? error,
    bool clearError = false,
  }) => ChatState(
    participants: participants ?? this.participants,
    messages: messages ?? this.messages,
    participant: clearParticipant ? null : participant ?? this.participant,
    chatId: clearChatId ? null : chatId ?? this.chatId,
    connectionStatus: connectionStatus ?? this.connectionStatus,
    isSearching: isSearching ?? this.isSearching,
    isOpeningChat: isOpeningChat ?? this.isOpeningChat,
    isLoadingMessages: isLoadingMessages ?? this.isLoadingMessages,
    isSending: isSending ?? this.isSending,
    error: clearError ? null : error ?? this.error,
  );

  @override
  List<Object?> get props => [
    participants,
    messages,
    participant,
    chatId,
    connectionStatus,
    isSearching,
    isOpeningChat,
    isLoadingMessages,
    isSending,
    error,
  ];
}

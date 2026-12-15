import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:client/src/core/network/socket/socket_state.dart';
import 'package:client/src/features/chat/data/chat_remote_data_source.dart';
import 'package:client/src/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:client/src/features/chat/presentation/cubit/chat_state.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _searchController = TextEditingController();
  final _messageController = TextEditingController();
  final _messageScrollController = ScrollController();
  Timer? _searchTimer;

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    _messageController.dispose();
    _messageScrollController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchTimer?.cancel();
    final query = value.trim();
    if (query.length < 2) {
      unawaited(context.read<ChatCubit>().searchParticipants(query));
      return;
    }

    _searchTimer = Timer(
      const Duration(milliseconds: 250),
      () {
        if (mounted) {
          unawaited(context.read<ChatCubit>().searchParticipants(query));
        }
      },
    );
  }

  void _openConversation(ChatParticipant participant) {
    unawaited(context.read<ChatCubit>().openConversation(participant));
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();
    if (content.isEmpty) return;
    final sent = await context.read<ChatCubit>().sendMessage(content);
    if (sent && mounted) _messageController.clear();
  }

  void _returnToParticipants() {
    _messageController.clear();
    context.read<ChatCubit>().closeConversation();
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<ChatCubit, ChatState>(
    builder: (context, state) {
      final participant = state.participant;
      return Scaffold(
        appBar: AppBar(
          leading: participant == null
              ? null
              : IconButton(
                  tooltip: 'Choose another user',
                  onPressed: _returnToParticipants,
                  icon: const Icon(Icons.arrow_back),
                ),
          title: Text(participant?.email ?? 'Chats'),
        ),
        body: participant == null
            ? _buildParticipantPicker(state)
            : _buildConversation(participant, state),
      );
    },
  );

  Widget _buildParticipantPicker(ChatState state) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: TextField(
          key: const Key('participant-search'),
          controller: _searchController,
          onChanged: _onSearchChanged,
          decoration: const InputDecoration(
            labelText: 'Find a user by email',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
          ),
        ),
      ),
      if (state.isSearching) const LinearProgressIndicator(),
      if (state.error != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            state.error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      if (state.isOpeningChat) const CircularProgressIndicator(),
      Expanded(
        child: state.participants.isEmpty
            ? Center(
                child: Text(
                  _searchController.text.trim().length < 2
                      ? 'Enter at least 2 characters to search.'
                      : state.isSearching
                      ? 'Searching users...'
                      : 'No users found.',
                ),
              )
            : ListView(
                children: [
                  for (final participant in state.participants)
                    ListTile(
                      leading: CircleAvatar(
                        child: Text(
                          participant.email.substring(0, 1).toUpperCase(),
                        ),
                      ),
                      title: Text(participant.email),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: state.isOpeningChat
                          ? null
                          : () => _openConversation(participant),
                    ),
                ],
              ),
      ),
    ],
  );

  Widget _buildConversation(ChatParticipant participant, ChatState state) =>
      Column(
        children: [
          if (state.connectionStatus != SocketStatus.connected)
            Container(
              width: double.infinity,
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(_connectionMessage(state.connectionStatus)),
            ),
          if (state.error != null)
            MaterialBanner(
              content: Text(state.error!),
              actions: [
                TextButton(
                  onPressed: () => context.read<ChatCubit>().loadMessages(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          Expanded(
            child: state.isLoadingMessages && state.messages.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : state.messages.isEmpty
                ? const Center(child: Text('No messages yet. Say hello!'))
                : RefreshIndicator(
                    onRefresh: () =>
                        context.read<ChatCubit>().loadMessages(),
                    child: ListView.builder(
                      controller: _messageScrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      itemCount: state.messages.length,
                      itemBuilder: (context, index) {
                        final message = state.messages[index];
                        final isMine = message.senderId != participant.id;
                        return Align(
                          alignment: isMine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.sizeOf(context).width * 0.75,
                            ),
                            child: Card(
                              color: isMine
                                  ? Theme.of(context)
                                        .colorScheme
                                        .primaryContainer
                                  : Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest,
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(isMine ? 'You' : participant.email),
                                    const SizedBox(height: 4),
                                    Text(message.content),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('message-input'),
                      controller: _messageController,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: const InputDecoration(
                        hintText: 'Write a message',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Send message',
                    onPressed: state.isSending ? null : _sendMessage,
                    icon: state.isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      );

  String _connectionMessage(SocketStatus status) => switch (status) {
    SocketStatus.connecting || SocketStatus.initial => 'Connecting to chat…',
    SocketStatus.reconnecting => 'Reconnecting to chat…',
    SocketStatus.disconnected => 'Chat connection is unavailable.',
    SocketStatus.error => 'Chat connection failed.',
    SocketStatus.connected => '',
  };
}

import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/chat_remote_data_source.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.dataSource, required this.socketUrl, required this.accessToken});

  final ChatRemoteDataSource dataSource;
  final String socketUrl;
  final String accessToken;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _searchController = TextEditingController();
  final _messageController = TextEditingController();
  final _messageScrollController = ScrollController();
  Timer? _searchTimer;
  int _searchVersion = 0;
  List<ChatParticipant> _participants = [];
  List<ChatMessage> _messages = [];
  ChatParticipant? _participant;
  String? _chatId;
  String? _error;
  bool _isSearching = false;
  bool _isOpeningChat = false;
  bool _isLoadingMessages = false;
  bool _isSending = false;
  socket_io.Socket? _chatSocket;

  @override
  void dispose() {
    _searchTimer?.cancel();
    _chatSocket?.dispose();
    _searchController.dispose();
    _messageController.dispose();
    _messageScrollController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchTimer?.cancel();
    final query = value.trim();
    if (query.length < 2) {
      _searchVersion++;
      setState(() {
        _participants = [];
        _isSearching = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _participants = [];
      _isSearching = true;
      _error = null;
    });
    final version = ++_searchVersion;
    _searchTimer = Timer(
      const Duration(milliseconds: 250),
      () => _searchParticipants(query, version),
    );
  }

  Future<void> _searchParticipants(String query, int version) async {
    setState(() {
      _isSearching = true;
      _error = null;
    });
    try {
      final participants = await widget.dataSource.searchParticipants(query);
      if (!mounted || version != _searchVersion) return;
      setState(() => _participants = participants);
    } catch (error) {
      if (!mounted || version != _searchVersion) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted && version == _searchVersion) {
        setState(() => _isSearching = false);
      }
    }
  }

  Future<void> _openConversation(ChatParticipant participant) async {
    setState(() {
      _isOpeningChat = true;
      _error = null;
    });
    try {
      final chatId = await widget.dataSource.createChat(participant.id);
      if (!mounted) return;
      setState(() {
        _participant = participant;
        _chatId = chatId;
        _messages = [];
        _isOpeningChat = false;
      });
      await _loadMessages();
      _connectChatSocket(chatId);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isOpeningChat = false;
        _error = error.toString();
      });
    }
  }

  void _connectChatSocket(String chatId) {
    if (widget.socketUrl.isEmpty) return;
    _chatSocket?.dispose();
    final socket = socket_io.io(widget.socketUrl, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'reconnection': true,
      'auth': {'token': widget.accessToken},
    });
    _chatSocket = socket;
    socket.on('connect', (_) => socket.emit('chat:join', chatId));
    socket.on('chat:message', (payload) {
      if (payload is! Map || payload['chatId'] != chatId) return;
      try {
        final message = ChatMessage.fromJson(payload['message']);
        if (!mounted) return;
        setState(() {
          if (!_messages.any((item) => item.id == message.id)) {
            _messages = [..._messages, message];
          }
        });
      } catch (_) {}
    });
    socket.on('chat:error', (error) {
      if (mounted) setState(() => _error = error.toString());
    });
    socket.connect();
  }

  Future<void> _loadMessages() async {
    final chatId = _chatId;
    if (chatId == null || _isLoadingMessages) return;
    setState(() {
      _isLoadingMessages = true;
      _error = null;
    });
    try {
      final messages = await widget.dataSource.fetchMessages(chatId);
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isLoadingMessages = false);
    }
  }

  Future<void> _sendMessage() async {
    final chatId = _chatId;
    final content = _messageController.text.trim();
    if (chatId == null || content.isEmpty || _isSending) return;
    setState(() {
      _isSending = true;
      _error = null;
    });
    try {
      final message = await widget.dataSource.sendMessage(chatId, content);
      if (!mounted) return;
      _messageController.clear();
      setState(() {
        if (!_messages.any((item) => item.id == message.id)) {
          _messages = [..._messages, message];
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _returnToParticipants() {
    _chatSocket?.dispose();
    _chatSocket = null;
    setState(() {
      _participant = null;
      _chatId = null;
      _messages = [];
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final participant = _participant;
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
          ? _buildParticipantPicker()
          : _buildConversation(participant),
    );
  }

  Widget _buildParticipantPicker() => Column(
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
      if (_isSearching) const LinearProgressIndicator(),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      if (_isOpeningChat) const CircularProgressIndicator(),
      Expanded(
        child: _participants.isEmpty
            ? Center(
                child: Text(
                  _searchController.text.trim().length < 2
                      ? 'Enter at least 2 characters to search.'
                      : _isSearching
                      ? 'Searching users...'
                      : 'No users found.',
                ),
              )
            : ListView(
                children: [
                  for (final participant in _participants)
                    ListTile(
                      leading: CircleAvatar(
                        child: Text(
                          participant.email.substring(0, 1).toUpperCase(),
                        ),
                      ),
                      title: Text(participant.email),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _isOpeningChat
                          ? null
                          : () => _openConversation(participant),
                    ),
                ],
              ),
      ),
    ],
  );

  Widget _buildConversation(ChatParticipant participant) => Column(
    children: [
      if (_error != null)
        MaterialBanner(
          content: Text(_error!),
          actions: [
            TextButton(
              onPressed: () => _loadMessages(),
              child: const Text('Retry'),
            ),
          ],
        ),
      Expanded(
        child: _isLoadingMessages && _messages.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : _messages.isEmpty
            ? const Center(child: Text('No messages yet. Say hello!'))
            : RefreshIndicator(
                onRefresh: _loadMessages,
                child: ListView.builder(
                  controller: _messageScrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final message = _messages[index];
                    final isMine = message.senderId != participant.id;
                    return Align(
                      alignment: isMine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
                        ),
                        child: Card(
                          color: isMine
                              ? Theme.of(context).colorScheme.primaryContainer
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
                onPressed: _isSending ? null : _sendMessage,
                icon: _isSending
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
}

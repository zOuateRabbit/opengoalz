import 'dart:async';

import 'package:flutter/material.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/widgets/goBack_tool_tip.dart';

import '../models/message.dart';
import '../models/profile.dart';
import '../constants.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timeago/timeago.dart';

/// Page to chat with someone.
///
/// Displays chat bubbles as a ListView and TextField to enter new chat.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  static Route<void> route() {
    return MaterialPageRoute(
      builder: (context) => const ChatPage(),
    );
  }

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  late final Stream<List<Message>> _messagesStream;
  static const _maxMessages = 200;

  final Map<String, Profile> _profiles = {};
  final Set<String> _requestedProfiles = {};

  @override
  void initState() {
    final myUserId = supabase.auth.currentUser!.id;
    _messagesStream = supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .order('created_at')
        .limit(_maxMessages)
        .map((maps) {
          final messages = maps
              .map((map) => Message.fromMap(map: map, myUserId: myUserId))
              .toList();
          _loadProfiles(messages);
          return messages;
        });
    super.initState();
  }

  /// Loads the authors that are not known yet, in one request
  Future<void> _loadProfiles(List<Message> messages) async {
    final missing = messages
        .map((message) => message.profileId)
        .where((id) => !_requestedProfiles.contains(id))
        .toSet();
    if (missing.isEmpty) return;
    _requestedProfiles.addAll(missing);
    try {
      final data = await supabase
          .from('profiles')
          .select()
          .inFilter('uuid_user', missing.toList());
      if (!mounted) return;
      setState(() {
        for (final map in data) {
          _profiles[map['uuid_user']] = Profile.fromMap(map);
        }
      });
    } catch (error) {
      _requestedProfiles.removeAll(missing); // Tried again at the next message
      debugPrint('Chat, authors not loaded: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Chat', style: TextStyle(fontSize: fontSizeLarge)),
        leading: goBackIconButton(context),
      ),
      body: StreamBuilder<List<Message>>(
        stream: _messagesStream,
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            final messages = snapshot.data!;
            return Column(
              children: [
                Expanded(
                  child: messages.isEmpty
                      ? Center(
                          child: Text(
                            'Start your conversation now :)',
                            style: TextStyle(fontSize: fontSizeMedium),
                          ),
                        )
                      : ListView.builder(
                          reverse: true,
                          itemCount: messages.length,
                          itemBuilder: (context, index) {
                            final message = messages[index];
                            return _ChatBubble(
                              message: message,
                              profile: _profiles[message.profileId],
                            );
                          },
                        ),
                ),
                const _MessageBar(),
              ],
            );
          } else if (snapshot.hasError) {
            return Center(child: Text('ERROR: ${snapshot.error}'));
          } else {
            return preloader;
          }
        },
      ),
    );
  }
}

/// Set of widget that contains TextField and Button to submit message
class _MessageBar extends StatefulWidget {
  const _MessageBar();

  @override
  State<_MessageBar> createState() => _MessageBarState();
}

class _MessageBarState extends State<_MessageBar> {
  late final TextEditingController _textController;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.grey[200],
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(
            children: [
              Expanded(
                child: TextFormField(
                  keyboardType: TextInputType.text,
                  maxLines: null,
                  autofocus: true,
                  controller: _textController,
                  style: TextStyle(fontSize: fontSizeMedium),
                  decoration: const InputDecoration(
                    hintText: 'Type a message',
                    border: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.all(8),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => _submitMessage(),
                child: Text('Send', style: TextStyle(fontSize: fontSizeMedium)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    _textController = TextEditingController();
    super.initState();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _submitMessage() async {
    final text = _textController.text.trim();
    final myUserId = supabase.auth.currentUser!.id;
    if (text.isEmpty) {
      return;
    }
    _textController.clear();
    try {
      await supabase.from('messages').insert({
        'profile_id': myUserId,
        'content': text,
      });
    } on PostgrestException catch (error) {
      if (!mounted) return;
      _giveBack(text);
      context.showSnackBarError(error.message);
    } catch (error) {
      if (!mounted) return;
      _giveBack(text);
      context.showSnackBarError(error.toString());
    }
  }

  /// The message was not sent: keeps it, unless another one is being written
  void _giveBack(String text) {
    if (_textController.text.isEmpty) _textController.text = text;
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.message,
    required this.profile,
  });

  final Message message;
  final Profile? profile;

  @override
  Widget build(BuildContext context) {
    List<Widget> chatContents = [
      if (!message.isMine)
        CircleAvatar(
          child: profile == null
              ? preloader
              : Text(
                  profile!.username.characters.take(2).toString(),
                  style: TextStyle(fontSize: fontSizeSmall),
                ),
        ),
      const SizedBox(width: 12),
      Flexible(
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: 8,
            horizontal: 12,
          ),
          decoration: BoxDecoration(
            color: message.isMine
                ? Theme.of(context).primaryColor
                : Colors.grey[300],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            message.content,
            style: TextStyle(fontSize: fontSizeMedium),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Text(
        format(message.createdAt, locale: 'en_short'),
        style: TextStyle(fontSize: fontSizeSmall, color: Colors.grey[600]),
      ),
      const SizedBox(width: 60),
    ];
    if (message.isMine) {
      chatContents = chatContents.reversed.toList();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
      child: Row(
        mainAxisAlignment:
            message.isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: chatContents,
      ),
    );
  }
}

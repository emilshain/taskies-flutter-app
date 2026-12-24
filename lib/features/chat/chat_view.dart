import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../app/ui.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../state/app_controller.dart';
import 'chat_controller.dart';

/// The Chat tab: one [ChatSession] per character, kept alive while the app runs.
class ChatTab extends ConsumerStatefulWidget {
  const ChatTab({
    super.key,
    required this.character,
    required this.onCharacterChanged,
    this.onOpenSettings,
  });

  final CharacterId character;
  final ValueChanged<CharacterId> onCharacterChanged;
  final VoidCallback? onOpenSettings;

  @override
  ConsumerState<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends ConsumerState<ChatTab> {
  final Map<CharacterId, ChatSession> _sessions = {};

  ChatSession _sessionFor(CharacterId c) {
    return _sessions.putIfAbsent(c, () {
      final session = ChatSession(
        character: c,
        controller: ref.read(appControllerProvider.notifier),
      );
      session.init();
      return session;
    });
  }

  @override
  void dispose() {
    for (final s in _sessions.values) {
      s.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dnd = ref.watch(appControllerProvider.select((s) => s.settings.dnd));
    return ChatView(
      session: _sessionFor(widget.character),
      onCharacterChanged: widget.onCharacterChanged,
      onOpenSettings: widget.onOpenSettings,
      dnd: dnd,
      onToggleDnd: () =>
          ref.read(appControllerProvider.notifier).updateSettings((s) => s.dnd = !s.dnd),
    );
  }
}

class ChatView extends StatefulWidget {
  const ChatView({
    super.key,
    required this.session,
    required this.onCharacterChanged,
    this.onOpenSettings,
    this.dnd = false,
    this.onToggleDnd,
  });

  final ChatSession session;
  final ValueChanged<CharacterId> onCharacterChanged;
  final VoidCallback? onOpenSettings;
  final bool dnd;
  final VoidCallback? onToggleDnd;

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final FocusNode _focus = FocusNode();
  final stt.SpeechToText _speech = stt.SpeechToText();

  bool _speechReady = false;
  bool _listening = false;
  bool _canSend = false;

  static const List<String> _suggestions = [
    '/help',
    '/remind 20m stretch',
    '/alarm 7:30',
    '/remember ',
    '/joke',
    '/tierlist ',
    '/kitchen ',
  ];

  @override
  void initState() {
    super.initState();
    _input.addListener(_onInputChanged);
  }

  void _onInputChanged() {
    final ready = _input.text.trim().isNotEmpty;
    if (ready != _canSend) setState(() => _canSend = ready);
  }

  @override
  void dispose() {
    _input.removeListener(_onInputChanged);
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    try {
      _speech.cancel();
    } catch (_) {}
    super.dispose();
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty || widget.session.loading) return;
    _input.clear();
    widget.session.send(text);
    _focus.requestFocus();
  }

  void _fillSuggestion(String suggestion) {
    _input.text = '$suggestion ';
    _input.selection = TextSelection.fromPosition(TextPosition(offset: _input.text.length));
    _focus.requestFocus();
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      try {
        await _speech.stop();
      } catch (_) {}
      if (mounted) setState(() => _listening = false);
      return;
    }
    try {
      if (!_speechReady) {
        _speechReady = await _speech.initialize(
          onStatus: (status) {
            if (!mounted) return;
            if (status == 'done' || status == 'notListening') {
              setState(() => _listening = false);
            }
          },
          onError: (_) {
            if (mounted) setState(() => _listening = false);
          },
        );
      }
      if (!_speechReady) {
        if (mounted) {
          showSnack(context, 'Speech recognition is not available on this device. Type your message instead.');
        }
        return;
      }
      setState(() => _listening = true);
      await _speech.listen(onResult: (result) {
        if (!mounted) return;
        _input.text = result.recognizedWords;
        _input.selection = TextSelection.fromPosition(TextPosition(offset: _input.text.length));
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _listening = false);
      showSnack(context, 'Could not start the microphone.');
    }
  }

  Future<void> _copyLast() async {
    final session = widget.session;
    ChatMessage? last;
    for (final m in session.messages.reversed) {
      if (m.role == 'model') {
        last = m;
        break;
      }
    }
    if (last == null) {
      showSnack(context, 'Nothing to copy yet.');
      return;
    }
    await Clipboard.setData(ClipboardData(text: last.text));
    if (mounted) showSnack(context, 'Copied the last reply.');
  }

  Future<void> _clearChat() async {
    final name = widget.session.character.displayName;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear this chat?'),
        content: Text('This deletes the saved conversation with $name on this phone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Clear')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.session.clear();
    if (mounted) showSnack(context, 'Chat cleared');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final session = widget.session;

    return SafeArea(
      child: AnimatedBuilder(
        animation: session,
        builder: (context, _) {
          final character = session.character;
          final accent = characterColor(character);
          final messages = session.messages;
          final streaming = session.streamingText;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SegmentedButton<CharacterId>(
                          showSelectedIcon: false,
                          style: const ButtonStyle(
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          segments: [
                            ButtonSegment(
                              value: CharacterId.josh,
                              label: Text(CharacterId.josh.displayName),
                              icon: Icon(Icons.circle, size: 10, color: kJoshColor),
                            ),
                            ButtonSegment(
                              value: CharacterId.hope,
                              label: Text(CharacterId.hope.displayName),
                              icon: Icon(Icons.circle, size: 10, color: kHopeColor),
                            ),
                          ],
                          selected: {character},
                          onSelectionChanged: (set) {
                            if (set.isNotEmpty) widget.onCharacterChanged(set.first);
                          },
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: widget.dnd ? 'Turn Do Not Disturb off' : 'Do Not Disturb',
                      onPressed: widget.onToggleDnd,
                      color: widget.dnd ? cs.primary : null,
                      icon: Icon(
                        widget.dnd
                            ? Icons.do_not_disturb_on_rounded
                            : Icons.do_not_disturb_alt_rounded,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy last reply',
                      onPressed: _copyLast,
                      icon: const Icon(Icons.copy_rounded, size: 20),
                    ),
                    IconButton(
                      tooltip: 'Clear chat',
                      onPressed: _clearChat,
                      icon: const Icon(Icons.delete_outline_rounded, size: 21),
                    ),
                  ],
                ),
              ),
              if (session.errorText != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.errorContainer.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.errorText!,
                          style: TextStyle(color: cs.onErrorContainer, fontSize: 13, height: 1.35),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            if (session.canRetry)
                              FilledButton.tonalIcon(
                                onPressed: session.retry,
                                icon: const Icon(Icons.refresh_rounded, size: 18),
                                label: const Text('Retry'),
                              ),
                            if (session.errorText!.contains('API key') && widget.onOpenSettings != null)
                              TextButton(
                                onPressed: widget.onOpenSettings,
                                child: const Text('Open Settings'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: messages.isEmpty && !session.loading
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CharacterImage(character: character, width: 82),
                              const SizedBox(height: 10),
                              Text(
                                'Say hi to ${character.displayName}',
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Ask for reminders, alarms, jokes, tier lists or anything on your mind.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, height: 1.4),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        controller: _scroll,
                        reverse: true,
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                        children: [
                          if (session.loading) _streamingBubble(context, streaming, accent),
                          for (final m in messages.reversed) _bubble(context, m, accent),
                        ],
                      ),
              ),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: _suggestions.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (context, i) {
                    final s = _suggestions[i];
                    return ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(s.trim(), style: const TextStyle(fontSize: 12)),
                      onPressed: () => _fillSuggestion(s),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton.filledTonal(
                      tooltip: _listening ? 'Stop listening' : 'Voice input',
                      onPressed: _toggleMic,
                      style: _listening
                          ? IconButton.styleFrom(backgroundColor: cs.error, foregroundColor: cs.onError)
                          : null,
                      icon: Icon(_listening ? Icons.mic_rounded : Icons.mic_none_rounded),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: _input,
                        focusNode: _focus,
                        minLines: 1,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'Ask anything… (/help for commands)',
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      tooltip: 'Send',
                      onPressed: (_canSend && !session.loading) ? _send : null,
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  MarkdownStyleSheet _markdownStyle(BuildContext context, Color textColor, double size) {
    // Built directly (not from Theme) so it works with the material_ui package.
    return MarkdownStyleSheet(
      p: TextStyle(color: textColor, fontSize: size, height: 1.38),
      a: TextStyle(color: textColor, decoration: TextDecoration.underline),
      strong: TextStyle(color: textColor, fontWeight: FontWeight.w800, fontSize: size),
      em: TextStyle(color: textColor, fontStyle: FontStyle.italic, fontSize: size),
      code: TextStyle(
        color: textColor,
        fontSize: size - 1.5,
        fontFamily: 'monospace',
        backgroundColor: Colors.black.withValues(alpha: 0.08),
      ),
      codeblockDecoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      listBullet: TextStyle(color: textColor, fontSize: size, height: 1.38),
      h1: TextStyle(color: textColor, fontSize: size + 4, fontWeight: FontWeight.w800),
      h2: TextStyle(color: textColor, fontSize: size + 2, fontWeight: FontWeight.w800),
      h3: TextStyle(color: textColor, fontSize: size + 1, fontWeight: FontWeight.w700),
      blockquote: TextStyle(color: textColor.withValues(alpha: 0.85), fontSize: size),
      blockquoteDecoration: BoxDecoration(
        color: textColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }

  Widget _bubble(BuildContext context, ChatMessage m, Color accent) {
    final cs = Theme.of(context).colorScheme;
    if (m.role == 'note') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(
          child: Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.86),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(14),
            ),
            child: MarkdownBody(
              data: m.text,
              styleSheet: _markdownStyle(context, cs.onSurfaceVariant, 12.5),
            ),
          ),
        ),
      );
    }
    final isUser = m.role == 'user';
    final textColor = isUser ? cs.onPrimary : cs.onSurface;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(top: 6, bottom: 2, left: isUser ? 46 : 0, right: isUser ? 0 : 26),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: isUser ? cs.primary : cs.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 5),
            bottomRight: Radius.circular(isUser ? 5 : 18),
          ),
          border: isUser ? null : Border.all(color: accent.withValues(alpha: 0.45)),
        ),
        child: MarkdownBody(
          data: m.text,
          selectable: true,
          styleSheet: _markdownStyle(context, textColor, 15),
        ),
      ),
    );
  }

  Widget _streamingBubble(BuildContext context, String? text, Color accent) {
    final cs = Theme.of(context).colorScheme;
    final hasText = text != null && text.trim().isNotEmpty;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 6, bottom: 2, right: 26),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomRight: Radius.circular(18),
            bottomLeft: Radius.circular(5),
          ),
          border: Border.all(color: accent.withValues(alpha: 0.45)),
        ),
        child: hasText
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MarkdownBody(
                    data: text,
                    styleSheet: _markdownStyle(context, cs.onSurface, 15),
                  ),
                  const SizedBox(height: 6),
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'AI is thinking…',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                  ),
                ],
              ),
      ),
    );
  }
}

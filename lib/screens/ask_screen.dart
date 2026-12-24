import 'package:flutter/material.dart';

import '../state/app_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';

class _ChatMessage {
  final String text;
  final bool isUser;
  final bool alert;

  const _ChatMessage(this.text, {this.isUser = false, this.alert = false});
}

/// "Ask SpendSense" chat. Answers come from SQLite; the local LLM only reads
/// the question.
class AskScreen extends StatefulWidget {
  const AskScreen({super.key});

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<_ChatMessage> _messages = [
    const _ChatMessage(
      'Ask me about your money. For example: "How much did I spend on food '
      'this month?" or "Any unusual spending?"',
    ),
  ];
  bool _thinking = false;

  AppController get controller => AppController.instance;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _thinking) return;
    _input.clear();
    setState(() {
      _messages.add(_ChatMessage(text, isUser: true));
      _thinking = true;
    });
    _scrollToBottom();

    String answer;
    var alert = false;
    try {
      final result = await controller.ai.ask(text);
      answer = result.answer;
      alert = result.alert;
    } catch (_) {
      answer = 'Sorry, I could not answer that. Try a simpler question.';
    }

    if (!mounted) return;
    setState(() {
      _messages.add(_ChatMessage(answer, alert: alert));
      _thinking = false;
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const suggestions = [
      'How much did I spend on food this month?',
      'Any unusual spending?',
      'How much budget is left for shopping?',
    ];
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Ask SpendSense',
                            style: TextStyle(
                                color: AppColors.text,
                                fontSize: 17,
                                fontWeight: FontWeight.w700),
                          ),
                          SizedBox(width: 4),
                          Icon(Icons.auto_awesome,
                              size: 15, color: AppColors.emerald),
                        ],
                      ),
                      SizedBox(height: 3),
                      TagBadge('Offline AI Assistant'),
                    ],
                  ),
                ),
                PillChip(
                  label: controller.modelInstalled ? 'Local AI' : 'Rules only',
                  icon: Icons.bolt,
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              itemCount: _messages.length + (_thinking ? 1 : 0),
              itemBuilder: (context, index) {
                if (index >= _messages.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.emerald),
                        ),
                        SizedBox(width: 8),
                        Text('Thinking locally…',
                            style: TextStyle(
                                color: AppColors.muted, fontSize: 12)),
                      ],
                    ),
                  );
                }
                final m = _messages[index];
                return m.isUser ? _userBubble(m.text) : _aiCard(m);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final s in suggestions) ...[
                    PillChip(label: s, onTap: () => _send(s)),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    onSubmitted: (_) => _send(),
                    style: const TextStyle(color: AppColors.text, fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: 'Ask about your spending…',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () => _send(),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                    foregroundColor: AppColors.bg,
                  ),
                  icon: const Icon(Icons.arrow_upward, size: 18),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _userBubble(String text) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: BoxDecoration(
          color: AppColors.cardAlt,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(16),
            bottomRight: Radius.circular(4),
          ),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(text,
            style: const TextStyle(color: AppColors.text, fontSize: 12.5)),
      ),
    );
  }

  Widget _aiCard(_ChatMessage m) {
    final color = m.alert ? AppColors.amber : AppColors.emerald;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.30)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SpendSense Offline AI',
              style: TextStyle(
                  color: color, fontSize: 11, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 5),
            Text(m.text,
                style: const TextStyle(
                    color: Color(0xFFE2E8F0), fontSize: 12.5, height: 1.5)),
          ],
        ),
      ),
    );
  }
}

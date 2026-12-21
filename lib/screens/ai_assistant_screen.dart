import 'package:flutter/material.dart';

import '../services/ai_assistant_service.dart';
import '../state/app_controller.dart';
import '../widgets/auth_required_prompt.dart';

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({
    required this.controller,
    required this.authAccess,
    this.assistant,
    super.key,
  });

  final AppController controller;
  final AuthRequiredPrompt authAccess;
  final AiAssistantService? assistant;

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _controller = TextEditingController();
  final _messages = <String>[];
  late final AiAssistantService _assistant =
      widget.assistant ?? GeminiAssistantService();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _controller.text.trim();
    if (message.isEmpty) return;
    final canUse = await widget.authAccess.requireAuthentication(
      context,
      feature: 'use the AI assistant',
    );
    if (!mounted || !canUse) return;

    setState(() {
      _messages.add('You: $message');
      _controller.clear();
      _sending = true;
    });

    try {
      final response = await _assistant.ask(message: message);
      if (!mounted) return;
      setState(() => _messages.add('LifeSync AI: $response'));
    } catch (error) {
      if (!mounted) return;
      setState(() => _messages.add('LifeSync AI: $error'));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AI Assistant')),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Ask about tasks, wardrobe, budget, belongings, or travel.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) => Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(_messages[index]),
                      ),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      labelText: 'Ask LifeSync',
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : _send,
                  icon: _sending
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
        ],
      ),
    );
  }
}

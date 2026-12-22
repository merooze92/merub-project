import '../theme/lifesync_theme.dart';
import '../theme/interactive.dart';
import '../widgets/life_sync_ui.dart';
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
  String? _error;
  late final AiAssistantService _assistant = widget.assistant ??
      GeminiAssistantService(weather: () => widget.controller.weather);
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _controller.text.trim();
    if (_sending || message.isEmpty) return;
    final canUse = await widget.authAccess.requireAuthentication(
      context,
      feature: 'use the AI assistant',
    );
    if (!mounted || !canUse) return;

    setState(() {
      _messages.add(message);
      _error = null;
      _controller.clear();
      _sending = true;
    });

    try {
      final response = await _assistant.ask(message: message);
      if (!mounted) return;
      setState(() => _messages.add(response));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.removeLast();
        _controller.text = message;
        _error = aiError(error);
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
        appBar: AppBar(title: const Text('AI Assistant'), actions: [
          IconButton(
              tooltip: 'Clear conversation',
              icon: const Icon(Icons.refresh),
              onPressed: _sending
                  ? null
                  : () => setState(() {
                        _messages.clear();
                        _error = null;
                        final service = _assistant;
                        if (service is GeminiAssistantService) {
                          service.clear();
                        }
                      }))
        ]),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(children: [
                      Expanded(
                          child: _messages.isEmpty
                              ? ListView(
                                  padding: const EdgeInsets.all(18),
                                  children: [
                                      const StudioHeader('What’s on your mind?',
                                          'Plan a getaway, pull together a look or find a little time for yourself.'),
                                      const SizedBox(height: 24),
                                      for (final idea in const [
                                        (
                                          Icons.explore_outlined,
                                          'Plan a weekend trip',
                                          'Help me plan a weekend getaway. Ask about my starting point and budget.'
                                        ),
                                        (
                                          Icons.checkroom_outlined,
                                          'Style my wardrobe',
                                          'Suggest an outfit from my wardrobe for '
                                        ),
                                        (
                                          Icons.wb_sunny_outlined,
                                          'Make time today',
                                          'Suggest a relaxing activity around my schedule today.'
                                        ),
                                      ])
                                        Padding(
                                            padding: const EdgeInsets.only(
                                                bottom: 10),
                                            child: LifeCard(
                                                child: ListTile(
                                                    leading: Icon(idea.$1,
                                                        color: primary),
                                                    title: Text(idea.$2),
                                                    trailing: const Icon(
                                                        Icons.north_west,
                                                        size: 18),
                                                    onTap: () => _controller
                                                            .value =
                                                        TextEditingValue(
                                                            text: idea.$3,
                                                            selection:
                                                                TextSelection.collapsed(
                                                                    offset: idea
                                                                        .$3
                                                                        .length))))),
                                      const Text(
                                          'AI providers use recent chat and summaries of tasks, wardrobe, trips and belongings. Chat clears when you sign out.',
                                          style: TextStyle(
                                              fontSize: 12, height: 1.5)),
                                    ])
                              : ListView.builder(
                                  reverse: true,
                                  padding: const EdgeInsets.all(16),
                                  itemCount: _messages.length,
                                  itemBuilder: (context, i) {
                                    final index = _messages.length - i - 1;
                                    final mine = index.isEven;
                                    return Align(
                                        alignment: mine
                                            ? Alignment.centerRight
                                            : Alignment.centerLeft,
                                        child: FractionallySizedBox(
                                            widthFactor: .88,
                                            child: TweenAnimationBuilder<double>(
                                                key: ValueKey(index),
                                                duration: const Duration(
                                                    milliseconds: 220),
                                                tween: Tween(begin: 0, end: 1),
                                                builder: (_, value, child) =>
                                                    Opacity(
                                                        opacity: value,
                                                        child: child),
                                                child: Container(
                                                    margin: const EdgeInsets.only(
                                                        bottom: 12),
                                                    padding:
                                                        const EdgeInsets.all(
                                                            16),
                                                    decoration: BoxDecoration(
                                                        color: mine
                                                            ? primary
                                                            : context
                                                                .tones.surface,
                                                        borderRadius:
                                                            BorderRadius.circular(20)),
                                                    child: SelectableText(_messages[index], style: TextStyle(height: 1.55, color: mine ? context.tones.onPrimary : context.tones.onSurface))))));
                                  })),
                      if (_error != null)
                        ListTile(
                            leading: const Icon(Icons.cloud_off),
                            title: Text(_error!),
                            trailing: TextButton(
                                onPressed: _send, child: const Text('Retry'))),
                      if (_sending) const LinearProgressIndicator(),
                      Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(children: [
                            Expanded(
                                child: TextField(
                                    controller: _controller,
                                    enabled: !_sending,
                                    maxLength: 2000,
                                    maxLines: 3,
                                    minLines: 1,
                                    textInputAction: TextInputAction.send,
                                    onSubmitted: (_) => _send(),
                                    decoration: const InputDecoration(
                                        hintText: 'Ask LifeSync',
                                        counterText: ''))),
                            const SizedBox(width: 8),
                            IconButton.filled(
                                tooltip: 'Send',
                                onPressed: _sending ? null : _send,
                                icon: const Icon(Icons.arrow_upward))
                          ]))
                    ])))));
  }
}

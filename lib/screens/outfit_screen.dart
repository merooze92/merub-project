import '../theme/interactive.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/life_sync_models.dart';
import '../services/ai_assistant_service.dart';
import '../widgets/life_sync_ui.dart';

class OutfitScreen extends StatefulWidget {
  const OutfitScreen(this.anchor, this.inventory, this.creative,
      {super.key, this.service});
  final ClothingItem anchor;
  final List<ClothingItem> inventory;
  final bool creative;
  final GeminiAssistantService? service;
  @override
  State<OutfitScreen> createState() => _OutfitScreenState();
}

class _OutfitScreenState extends State<OutfitScreen> {
  late final service = widget.service ?? GeminiAssistantService();
  late Future<Map<String, dynamic>> request = load();
  Future<Map<String, dynamic>> load() =>
      service.outfit(widget.anchor.id, widget.creative);
  Widget photo(ClothingItem item, double size) => ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          child: SizedBox(
              width: size,
              height: size,
              child: item.referenceImageBase64.isEmpty
                  ? Icon(Icons.checkroom, color: Color(item.colorValue))
                  : Image.memory(base64Decode(item.referenceImageBase64),
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.broken_image_outlined)))));
  Widget piece(Map p) {
    final item = widget.creative
        ? null
        : widget.inventory.where((c) => c.id == p['id']).firstOrNull;
    if (!widget.creative && item == null) return const SizedBox.shrink();
    final color = Color(int.parse('FF${p["color"].substring(1)}', radix: 16));
    return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: LifeCard(
            child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  if (item != null)
                    photo(item, 80)
                  else
                    Container(
                        width: 78,
                        height: 94,
                        alignment: Alignment.bottomCenter,
                        padding: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                            gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color.lerp(color, Colors.white, .18)!,
                                  color,
                                  color
                                ]),
                            border: Border.all(color: Colors.black12),
                            borderRadius: BorderRadius.circular(18)),
                        child: Text(p['color'],
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: color.computeLuminance() > .35
                                    ? Colors.black87
                                    : Colors.white))),
                  const SizedBox(width: 16),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(item?.name ?? p['name'],
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 5),
                        Text(p['reason'], style: const TextStyle(height: 1.5)),
                      ]))
                ]))));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: Text(
              widget.creative ? 'You Try AI Outfit' : 'From your wardrobe')),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 700),
                  child: ListView(padding: const EdgeInsets.all(18), children: [
                    TweenAnimationBuilder<double>(
                        duration: const Duration(milliseconds: 320),
                        tween: Tween(begin: .96, end: 1),
                        builder: (_, scale, child) =>
                            Transform.scale(scale: scale, child: child),
                        child: photo(widget.anchor, 220)),
                    const SizedBox(height: 12),
                    Text(widget.anchor.name,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 20),
                    FutureBuilder<Map<String, dynamic>>(
                        future: request,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return Column(children: [
                              const Icon(Icons.cloud_off_outlined, size: 36),
                              Text(aiError(snapshot.error!),
                                  textAlign: TextAlign.center),
                              TextButton(
                                  onPressed: () =>
                                      setState(() => request = load()),
                                  child: const Text('Try again'))
                            ]);
                          }
                          if (!snapshot.hasData) {
                            return const Column(children: [
                              LinearProgressIndicator(),
                              SizedBox(height: 18),
                              Text('Studying the cut, colors and details…')
                            ]);
                          }
                          final result = snapshot.data!;
                          return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                StudioHeader(
                                    result['style'], result['explanation']),
                                const SizedBox(height: 22),
                                Text(
                                    widget.creative
                                        ? 'Suggested additions · color guide'
                                        : 'Matching pieces you own',
                                    style:
                                        Theme.of(context).textTheme.titleLarge),
                                const SizedBox(height: 12),
                                for (final p in result['pieces']) piece(p),
                                if ((result['pieces'] as List).isEmpty)
                                  const Text(
                                      'No compatible pieces found in this wardrobe.'),
                                const SizedBox(height: 12),
                                if (!widget.creative)
                                  FilledButton.icon(
                                      icon: const Icon(Icons.auto_awesome),
                                      label: const Text('You Try AI Outfit'),
                                      onPressed: () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                              builder: (_) => OutfitScreen(
                                                  widget.anchor,
                                                  widget.inventory,
                                                  true,
                                                  service: service)))),
                                TextButton(
                                    onPressed: () =>
                                        setState(() => request = load()),
                                    child: const Text('Explore another look'))
                              ]);
                        })
                  ])))));
}

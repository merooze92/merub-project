import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/life_sync_models.dart';

class ClothingImagePreview extends StatefulWidget {
  const ClothingImagePreview({
    required this.images,
    required this.initialIndex,
    super.key,
  });

  final List<ClothingItem> images;
  final int initialIndex;

  @override
  State<ClothingImagePreview> createState() => _ClothingImagePreviewState();
}

class _ClothingImagePreviewState extends State<ClothingImagePreview> {
  late int _index;
  final _transformController = TransformationController();

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _showImage(int index) {
    setState(() {
      _index = index;
      _transformController.value = Matrix4.identity();
    });
  }

  void _zoom(double amount) {
    final scale = (_transformController.value.getMaxScaleOnAxis() + amount)
        .clamp(1.0, 5.0)
        .toDouble();
    _transformController.value = Matrix4.identity()
      ..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final image = widget.images[_index];
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F8),
      appBar: AppBar(
        title: Text(image.name),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Close image preview',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.zoom_out),
            tooltip: 'Zoom out',
            onPressed: () => _zoom(-0.5),
          ),
          IconButton(
            icon: const Icon(Icons.zoom_in),
            tooltip: 'Zoom in',
            onPressed: () => _zoom(0.5),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => InteractiveViewer(
                key: ValueKey(image.id),
                transformationController: _transformController,
                minScale: 1,
                maxScale: 5,
                child: Image.memory(
                  base64Decode(image.referenceImageBase64),
                  width: constraints.maxWidth,
                  height: constraints.maxHeight,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          if (widget.images.length > 1)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Previous image',
                    onPressed:
                        _index == 0 ? null : () => _showImage(_index - 1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('${_index + 1} / ${widget.images.length}'),
                  IconButton(
                    tooltip: 'Next image',
                    onPressed: _index == widget.images.length - 1
                        ? null
                        : () => _showImage(_index + 1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

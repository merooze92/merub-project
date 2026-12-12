import 'package:flutter/material.dart';

class DisposeTextControllers extends StatefulWidget {
  const DisposeTextControllers({
    required this.controllers,
    required this.child,
    super.key,
  });

  final List<TextEditingController> controllers;
  final Widget child;

  @override
  State<DisposeTextControllers> createState() => _DisposeTextControllersState();
}

class _DisposeTextControllersState extends State<DisposeTextControllers> {
  @override
  Widget build(BuildContext context) => widget.child;

  @override
  void dispose() {
    for (final controller in widget.controllers) {
      controller.dispose();
    }
    super.dispose();
  }
}

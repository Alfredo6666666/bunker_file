import 'package:flutter/material.dart';

class TrashCleanerScreen extends StatelessWidget {
  const TrashCleanerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Limpieza y Papelera'),
      ),
      body: const Center(
        child: Text('Pantalla en construcción...'),
      ),
    );
  }
}

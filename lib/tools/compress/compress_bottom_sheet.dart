import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;
import 'package:provider/provider.dart';

import '../compress_service.dart';
import '../../../explorer/file_service.dart';

// ---------------------------------------------------------------------------
// Public entry points
// ---------------------------------------------------------------------------

Future<void> showCompressSheet(
  BuildContext context,
  List<String> filePaths,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _CompressSheet(filePaths: filePaths),
  );
}

Future<void> showExtractSheet(
  BuildContext context,
  String zipPath,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _ExtractSheet(zipPath: zipPath),
  );
}

// ===========================================================================
// COMPRESS SHEET
// ===========================================================================

enum _CompressState { input, compressing, done }

class _CompressSheet extends StatefulWidget {
  const _CompressSheet({required this.filePaths});

  final List<String> filePaths;

  @override
  State<_CompressSheet> createState() => _CompressSheetState();
}

class _CompressSheetState extends State<_CompressSheet>
    with SingleTickerProviderStateMixin {
  _CompressState _state = _CompressState.input;

  late final TextEditingController _nameController;
  String _outputPath = '';
  String? _nameError;

  late final AnimationController _checkAnim;
  late final Animation<double> _checkScale;

  @override
  void initState() {
    super.initState();

    _checkAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _checkScale = CurvedAnimation(parent: _checkAnim, curve: Curves.elasticOut);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final compress = context.read<CompressService>();
      _nameController = TextEditingController(
        text: CompressService.suggestZipName(widget.filePaths),
      );
      setState(() {});
    });

    _nameController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _checkAnim.dispose();
    super.dispose();
  }

  Future<void> _compress() async {
    String name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Ingresa un nombre para el archivo ZIP');
      return;
    }
    if (!name.toLowerCase().endsWith('.zip')) {
      name = '$name.zip';
    }

    setState(() {
      _nameError = null;
      _state = _CompressState.compressing;
    });

    final compress = context.read<CompressService>();
    final fileService = context.read<FileService>();
    final destDir = fileService.currentPath;
    final destPath = path.join(destDir, name);

    try {
      await compress.createZip(widget.filePaths, destPath);
      if (mounted) {
        setState(() {
          _outputPath = destPath;
          _state = _CompressState.done;
        });
        _checkAnim.forward();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _state = _CompressState.input);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al comprimir: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.viewInsetsOf(context);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + insets.bottom),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _buildBody(context),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    switch (_state) {
      case _CompressState.input:
        return _buildInput(context);
      case _CompressState.compressing:
        return _buildCompressing(context);
      case _CompressState.done:
        return _buildDone(context);
    }
  }

  // INPUT -----------------------------------------------------------------------

  Widget _buildInput(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final fileService = context.watch<FileService>();

    return Column(
      key: const ValueKey('input'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Crear archivo ZIP',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${widget.filePaths.length} archivos seleccionados',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurface.withOpacity(0.6),
          ),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _nameController,
          decoration: InputDecoration(
            labelText: 'Nombre del archivo ZIP',
            hintText: 'mi_archivo.zip',
            errorText: _nameError,
            prefixIcon: const Icon(Icons.inventory_2_outlined),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onChanged: (_) {
            if (_nameError != null) setState(() => _nameError = null);
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Icon(
              Icons.folder_open_rounded,
              size: 18,
              color: colorScheme.onSurface.withOpacity(0.6),
            ),
            const SizedBox(width: 8),
            Text(
              'Destino: ',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
            Expanded(
              child: Text(
                fileService.currentPath,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              onPressed: _compress,
              icon: const Icon(Icons.archive_rounded, size: 18),
              label: const Text('Comprimir'),
            ),
          ],
        ),
      ],
    );
  }

  // COMPRESSING -----------------------------------------------------------------

  Widget _buildCompressing(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      key: const ValueKey('compressing'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 32),
        const CircularProgressIndicator(),
        const SizedBox(height: 20),
        Text(
          'Creando ZIP...',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Por favor espera',
          style: theme.textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
          ),
        ),
        const SizedBox(height: 32),
      ],
    );
  }

  // DONE ------------------------------------------------------------------------

  Widget _buildDone(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final fileService = context.read<FileService>();

    return Column(
      key: const ValueKey('done'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 24),
        ScaleTransition(
          scale: _checkScale,
          child: const Icon(
            Icons.check_circle_rounded,
            color: Colors.green,
            size: 60,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'ZIP creado exitosamente',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                Icons.inventory_2_rounded,
                size: 16,
                color: colorScheme.onSurface.withOpacity(0.6),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _outputPath,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              fileService.refresh();
            },
            child: const Text('Cerrar'),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

// ===========================================================================
// EXTRACT SHEET
// ===========================================================================

enum _ExtractState { confirm, extracting, done }

class _ExtractSheet extends StatefulWidget {
  const _ExtractSheet({required this.zipPath});

  final String zipPath;

  @override
  State<_ExtractSheet> createState() => _ExtractSheetState();
}

class _ExtractSheetState extends State<_ExtractSheet>
    with SingleTickerProviderStateMixin {
  _ExtractState _state = _ExtractState.confirm;

  List<String> _contents = [];
  bool _loadingContents = true;

  late final AnimationController _checkAnim;
  late final Animation<double> _checkScale;

  @override
  void initState() {
    super.initState();

    _checkAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _checkScale = CurvedAnimation(parent: _checkAnim, curve: Curves.elasticOut);

    WidgetsBinding.instance.addPostFrameCallback((_) => _loadContents());
  }

  @override
  void dispose() {
    _checkAnim.dispose();
    super.dispose();
  }

  Future<void> _loadContents() async {
    final compress = context.read<CompressService>();
    try {
      final contents = await compress.listContents(widget.zipPath);
      if (mounted) {
        setState(() {
          _contents = contents;
          _loadingContents = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingContents = false);
    }
  }

  Future<void> _extract() async {
    setState(() => _state = _ExtractState.extracting);

    final compress = context.read<CompressService>();
    final fileService = context.read<FileService>();
    final destDir = fileService.currentPath;

    try {
      await compress.extractZip(widget.zipPath, destDir);
      if (mounted) {
        setState(() => _state = _ExtractState.done);
        _checkAnim.forward();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _state = _ExtractState.confirm);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al extraer: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.viewInsetsOf(context);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + insets.bottom),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _buildBody(context),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    switch (_state) {
      case _ExtractState.confirm:
        return _buildConfirm(context);
      case _ExtractState.extracting:
        return _buildExtracting(context);
      case _ExtractState.done:
        return _buildDone(context);
    }
  }

  // CONFIRM ---------------------------------------------------------------------

  Widget _buildConfirm(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final fileService = context.watch<FileService>();
    final zipName = path.basename(widget.zipPath);

    const maxPreview = 10;
    final previewItems = _contents.take(maxPreview).toList();
    final remaining = _contents.length - previewItems.length;

    return Column(
      key: const ValueKey('confirm'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Extraer archivo ZIP',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          zipName,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurface.withOpacity(0.6),
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Icon(
              Icons.folder_open_rounded,
              size: 18,
              color: colorScheme.onSurface.withOpacity(0.6),
            ),
            const SizedBox(width: 8),
            Text(
              'Extraer en: ',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
            Expanded(
              child: Text(
                fileService.currentPath,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_loadingContents)
          const Center(child: CircularProgressIndicator())
        else if (_contents.isNotEmpty)
          Flexible(
            child: Container(
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: previewItems.length + (remaining > 0 ? 1 : 0),
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  color: colorScheme.outline.withOpacity(0.2),
                ),
                itemBuilder: (context, index) {
                  if (index == previewItems.length) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Text(
                        '... y $remaining más',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withOpacity(0.5),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    );
                  }
                  final item = previewItems[index];
                  final isDir = item.endsWith('/');
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isDir
                              ? Icons.folder_rounded
                              : Icons.insert_drive_file_rounded,
                          size: 16,
                          color: isDir
                              ? Colors.amber
                              : colorScheme.onSurface.withOpacity(0.5),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item,
                            style: theme.textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              onPressed: _extract,
              icon: const Icon(Icons.unarchive_rounded, size: 18),
              label: const Text('Extraer aquí'),
            ),
          ],
        ),
      ],
    );
  }

  // EXTRACTING ------------------------------------------------------------------

  Widget _buildExtracting(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      key: const ValueKey('extracting'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 32),
        const CircularProgressIndicator(),
        const SizedBox(height: 20),
        Text(
          'Extrayendo...',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Por favor espera',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurface.withOpacity(0.6),
          ),
        ),
        const SizedBox(height: 32),
      ],
    );
  }

  // DONE ------------------------------------------------------------------------

  Widget _buildDone(BuildContext context) {
    final theme = Theme.of(context);
    final fileService = context.read<FileService>();

    return Column(
      key: const ValueKey('done'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 24),
        ScaleTransition(
          scale: _checkScale,
          child: const Icon(
            Icons.check_circle_rounded,
            color: Colors.green,
            size: 60,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Extraído correctamente',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              fileService.refresh();
            },
            child: const Text('Cerrar'),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:path/path.dart' as p;

import '../image_converter_service.dart';
import '../../../explorer/file_service.dart';

Future<void> showConverterSheet(
  BuildContext context,
  List<String> imagePaths,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _ConverterSheet(imagePaths: imagePaths),
  );
}

// ---------------------------------------------------------------------------
// States
// ---------------------------------------------------------------------------

enum _ConverterState { options, converting, done }

// ---------------------------------------------------------------------------
// Widget
// ---------------------------------------------------------------------------

class _ConverterSheet extends StatefulWidget {
  const _ConverterSheet({required this.imagePaths});

  final List<String> imagePaths;

  @override
  State<_ConverterSheet> createState() => _ConverterSheetState();
}

class _ConverterSheetState extends State<_ConverterSheet>
    with SingleTickerProviderStateMixin {
  _ConverterState _state = _ConverterState.options;

  ImageFormat _selectedFormat = ImageFormat.jpg;
  double _quality = 85;

  // Converting state
  double _progress = 0;
  int _currentIndex = 0;
  String _currentFile = '';

  // Done state
  int _successCount = 0;
  int _failureCount = 0;
  final List<String> _outputFiles = [];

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
  }

  @override
  void dispose() {
    _checkAnim.dispose();
    super.dispose();
  }

  bool get _showQuality =>
      _selectedFormat == ImageFormat.jpg ||
      _selectedFormat == ImageFormat.webp;

  Future<void> _startConversion() async {
    // Warn if source format matches target
    final sourceExt = p.extension(widget.imagePaths.first)
        .toLowerCase()
        .replaceFirst('.', '');
    if (sourceExt == _selectedFormat.extension) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Las imágenes ya están en formato ${_selectedFormat.label}.',
          ),
          action: SnackBarAction(
            label: 'Continuar',
            onPressed: _doConvert,
          ),
        ),
      );
      return;
    }

    await _doConvert();
  }

  Future<void> _doConvert() async {
    setState(() {
      _state = _ConverterState.converting;
      _successCount = 0;
      _failureCount = 0;
      _outputFiles.clear();
    });

    final converter = context.read<ImageConverterService>();
    final total = widget.imagePaths.length;

    for (int i = 0; i < total; i++) {
      final filePath = widget.imagePaths[i];
      if (!mounted) break;

      setState(() {
        _currentIndex = i + 1;
        _currentFile = p.basename(filePath);
        _progress = i / total;
      });

      try {
        final outputPath = await converter.convert(
          inputPath: filePath,
          targetFormat: _selectedFormat,
          quality: _quality.round(),
        );
        _successCount++;
        _outputFiles.add(outputPath);
      } catch (_) {
        _failureCount++;
      }
    }

    if (mounted) {
      setState(() {
        _progress = 1.0;
        _state = _ConverterState.done;
      });
      _checkAnim.forward();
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
      case _ConverterState.options:
        return _buildOptions(context);
      case _ConverterState.converting:
        return _buildConverting(context);
      case _ConverterState.done:
        return _buildDone(context);
    }
  }

  // OPTIONS -------------------------------------------------------------------

  Widget _buildOptions(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final count = widget.imagePaths.length;

    return SingleChildScrollView(
      key: const ValueKey('options'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Text(
            'Convertir imágenes',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$count ${count == 1 ? 'imagen seleccionada' : 'imágenes seleccionadas'}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 24),

          // Format selector label
          Text(
            'Formato de salida',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurface.withOpacity(0.7),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),

          // SegmentedButton
          SegmentedButton<ImageFormat>(
            segments: const [
              ButtonSegment(
                value: ImageFormat.jpg,
                label: Text('JPEG'),
                icon: Icon(Icons.image_rounded),
              ),
              ButtonSegment(
                value: ImageFormat.png,
                label: Text('PNG'),
                icon: Icon(Icons.image_outlined),
              ),
              ButtonSegment(
                value: ImageFormat.webp,
                label: Text('WebP'),
                icon: Icon(Icons.photo_size_select_actual_rounded),
              ),
            ],
            selected: {_selectedFormat},
            onSelectionChanged: (Set<ImageFormat> selected) {
              setState(() => _selectedFormat = selected.first);
            },
            style: SegmentedButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),

          // Quality slider
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            child: _showQuality
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Calidad',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.onSurface.withOpacity(0.7),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${_quality.round()}%',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: _quality,
                        min: 10,
                        max: 100,
                        divisions: 9,
                        onChanged: (v) => setState(() => _quality = v),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),

          const SizedBox(height: 16),

          // Info note
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: colorScheme.onSurface.withOpacity(0.5),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Los archivos convertidos se guardarán en la misma carpeta con la nueva extensión.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface.withOpacity(0.7),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancelar'),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _startConversion,
                icon: const Icon(Icons.autorenew_rounded, size: 18),
                label: const Text('Convertir'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // CONVERTING ----------------------------------------------------------------

  Widget _buildConverting(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final total = widget.imagePaths.length;

    return Column(
      key: const ValueKey('converting'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(
          'Convirtiendo imágenes...',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Convirtiendo $_currentIndex de $total: $_currentFile',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurface.withOpacity(0.6),
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: _progress,
            minHeight: 8,
            backgroundColor: colorScheme.surfaceContainerHighest,
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            '${(_progress * 100).round()}%',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurface.withOpacity(0.5),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  // DONE ----------------------------------------------------------------------

  Widget _buildDone(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final fileService = context.read<FileService>();

    const maxPreview = 5;
    final previewFiles = _outputFiles.take(maxPreview).toList();
    final remaining = _outputFiles.length - previewFiles.length;

    return SingleChildScrollView(
      key: const ValueKey('done'),
      child: Column(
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
            'Conversión completada',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$_successCount ${_successCount == 1 ? 'archivo convertido' : 'archivos convertidos'}'
            '${_failureCount > 0 ? ', $_failureCount error(es)' : ''}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurface.withOpacity(0.7),
            ),
          ),

          if (previewFiles.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...previewFiles.map(
                    (fp) => Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.image_rounded,
                            size: 16,
                            color: colorScheme.primary.withOpacity(0.7),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              p.basename(fp),
                              style: theme.textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (remaining > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      child: Text(
                        '... y $remaining más',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withOpacity(0.5),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],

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
      ),
    );
  }
}

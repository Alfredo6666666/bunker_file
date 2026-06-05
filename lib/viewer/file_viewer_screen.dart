import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:just_audio/just_audio.dart';
import 'package:open_file/open_file.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../explorer/file_service.dart';
import '../shared/utils/file_utils.dart';

class FileViewerScreen extends StatefulWidget {
  final FileItem item;

  const FileViewerScreen({super.key, required this.item});

  @override
  State<FileViewerScreen> createState() => _FileViewerScreenState();
}

class _FileViewerScreenState extends State<FileViewerScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  int _pdfCurrentPage = 0;
  int _pdfTotalPages = 0;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  void _share() {
    Share.shareXFiles([XFile(widget.item.fullPath)]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final item = widget.item;
    final isPdf = item.fileType == FileType.pdf;
    final isVideo = item.fileType == FileType.video;

    // Para video: fondo negro puro, sin AppBar (pantalla completa)
    if (isVideo) {
      return _VideoPlayerScreen(item: item);
    }

    final backgroundColor = item.fileType == FileType.image
        ? Colors.black
        : item.fileType == FileType.audio
            ? colorScheme.surface
            : theme.scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: item.fileType == FileType.image
            ? Colors.black.withOpacity(0.7)
            : null,
        foregroundColor:
            item.fileType == FileType.image ? Colors.white : null,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.name,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
            if (isPdf && _pdfTotalPages > 0)
              Text(
                'Página ${_pdfCurrentPage + 1} de $_pdfTotalPages',
                style: const TextStyle(fontSize: 11),
              ),
          ],
        ),
        leading: const BackButton(),
        elevation: item.fileType == FileType.image ? 0 : null,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded),
            tooltip: 'Compartir',
            onPressed: _share,
          ),
        ],
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: _buildContent(item, colorScheme, theme),
      ),
    );
  }

  Widget _buildContent(
      FileItem item, ColorScheme colorScheme, ThemeData theme) {
    switch (item.fileType) {
      case FileType.image:
        return _buildImageViewer(item);
      case FileType.pdf:
        return _buildPdfViewer(item);
      case FileType.audio:
        return _AudioPlayerWidget(item: item);
      case FileType.video:
        return _VideoPlayerScreen(item: item); // fallback (handled above)
      case FileType.document:
        return _buildTextViewer(item, colorScheme, theme, isCode: false);
      case FileType.code:
        return _buildTextViewer(item, colorScheme, theme, isCode: true);
      default:
        return _buildUnsupportedView(item, colorScheme, theme);
    }
  }

  Widget _buildImageViewer(FileItem item) {
    return InteractiveViewer(
      maxScale: 5.0,
      minScale: 0.5,
      child: Center(
        child: Image.file(
          File(item.fullPath),
          fit: BoxFit.contain,
          errorBuilder: (context, error, stack) => const Center(
            child: Icon(Icons.broken_image_rounded,
                size: 64, color: Colors.white54),
          ),
        ),
      ),
    );
  }

  Widget _buildPdfViewer(FileItem item) {
    return PDFView(
      filePath: item.fullPath,
      enableSwipe: true,
      swipeHorizontal: true,
      autoSpacing: false,
      pageFling: true,
      onPageChanged: (page, total) {
        setState(() {
          _pdfCurrentPage = page ?? 0;
          _pdfTotalPages = total ?? 0;
        });
      },
      onRender: (pages) {
        setState(() {
          _pdfTotalPages = pages ?? 0;
        });
      },
      onError: (error) {
        debugPrint('PDF Error: $error');
      },
    );
  }

  Widget _buildTextViewer(
      FileItem item, ColorScheme colorScheme, ThemeData theme,
      {required bool isCode}) {
    String content;
    try {
      content = File(item.fullPath).readAsStringSync();
    } catch (e) {
      content = 'Error al leer el archivo: $e';
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: SelectableText(
        content,
        style: TextStyle(
          fontFamily: isCode ? 'monospace' : null,
          fontSize: isCode ? 13 : 14,
          height: 1.6,
          color: isCode
              ? colorScheme.primary.withOpacity(0.9)
              : colorScheme.onSurface,
          backgroundColor: isCode
              ? colorScheme.surfaceContainerHighest.withOpacity(0.4)
              : null,
        ),
      ),
    );
  }

  Widget _buildUnsupportedView(
      FileItem item, ColorScheme colorScheme, ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              FileUtils.getFileIcon(item.fileType),
              size: 72,
              color: FileUtils.getFileColor(item.fileType),
            ),
            const SizedBox(height: 20),
            Text(
              item.name,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'No se puede previsualizar este tipo de archivo',
              style: TextStyle(
                color: colorScheme.onSurface.withOpacity(0.6),
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: () => OpenFile.open(item.fullPath),
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('Abrir con...'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(180, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// REPRODUCTOR DE VIDEO INTERNO (pantalla completa)
// ─────────────────────────────────────────────

class _VideoPlayerScreen extends StatefulWidget {
  final FileItem item;
  const _VideoPlayerScreen({required this.item});

  @override
  State<_VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<_VideoPlayerScreen>
    with SingleTickerProviderStateMixin {
  late VideoPlayerController _controller;
  bool _isInitializing = true;
  String? _initError;
  bool _showControls = true;
  bool _isFullScreen = false;

  // Animación para ocultar/mostrar controles
  late AnimationController _controlsAnimController;
  late Animation<double> _controlsAnim;

  @override
  void initState() {
    super.initState();
    _controlsAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
      value: 1.0,
    );
    _controlsAnim = CurvedAnimation(
      parent: _controlsAnimController,
      curve: Curves.easeOut,
    );

    _controller = VideoPlayerController.file(File(widget.item.fullPath))
      ..initialize().then((_) {
        if (mounted) {
          setState(() => _isInitializing = false);
          _controller.play();
          _scheduleHideControls();
        }
      }).catchError((e) {
        if (mounted) {
          setState(() {
            _isInitializing = false;
            _initError = e.toString();
          });
        }
      });

    _controller.addListener(_onVideoUpdate);

    // Orientación horizontal para video
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.portraitUp,
    ]);
  }

  void _onVideoUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controlsAnimController.dispose();
    _controller.removeListener(_onVideoUpdate);
    _controller.dispose();
    // Restaurar orientación
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
    super.dispose();
  }

  void _togglePlayPause() {
    setState(() {
      if (_controller.value.isPlaying) {
        _controller.pause();
        _showControlsNow();
      } else {
        _controller.play();
        _scheduleHideControls();
      }
    });
  }

  void _showControlsNow() {
    _showControls = true;
    _controlsAnimController.forward();
  }

  void _scheduleHideControls() {
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _controller.value.isPlaying) {
        setState(() => _showControls = false);
        _controlsAnimController.reverse();
      }
    });
  }

  void _onTapScreen() {
    setState(() => _showControls = !_showControls);
    if (_showControls) {
      _controlsAnimController.forward();
      if (_controller.value.isPlaying) _scheduleHideControls();
    } else {
      _controlsAnimController.reverse();
    }
  }

  void _seekTo(double ratio) {
    final dur = _controller.value.duration;
    final ms = (ratio * dur.inMilliseconds).round();
    _controller.seekTo(Duration(milliseconds: ms));
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) return '$hours:$minutes:$seconds';
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _onTapScreen,
        child: Stack(
          children: [
            // ── Video ──────────────────────────────────────────────────────
            Center(
              child: _isInitializing
                  ? _buildLoading()
                  : _initError != null
                      ? _buildError()
                      : AspectRatio(
                          aspectRatio: _controller.value.aspectRatio,
                          child: VideoPlayer(_controller),
                        ),
            ),

            // ── Capa de controles (aparece/desaparece) ─────────────────────
            FadeTransition(
              opacity: _controlsAnim,
              child: _buildControlsLayer(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
        SizedBox(height: 16),
        Text('Cargando video...',
            style: TextStyle(color: Colors.white60, fontSize: 14)),
      ],
    );
  }

  Widget _buildError() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.videocam_off_rounded, size: 64, color: Colors.red),
        const SizedBox(height: 16),
        const Text('No se puede reproducir este video',
            style: TextStyle(color: Colors.white, fontSize: 16)),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => OpenFile.open(widget.item.fullPath),
          icon: const Icon(Icons.open_in_new_rounded, color: Colors.white70),
          label: const Text('Abrir con otra app',
              style: TextStyle(color: Colors.white70)),
        ),
      ],
    );
  }

  Widget _buildControlsLayer() {
    if (_isInitializing || _initError != null) return const SizedBox();

    final value = _controller.value;
    final position = value.position;
    final duration = value.duration;
    final ratio = duration.inMilliseconds > 0
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;
    final isPlaying = value.isPlaying;

    return Stack(
      children: [
        // Gradiente superior (título)
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Container(
            height: 100,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black54, Colors.transparent],
              ),
            ),
          ),
        ),

        // Gradiente inferior (controles)
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: Container(
            height: 130,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Colors.black87, Colors.transparent],
              ),
            ),
          ),
        ),

        // Botón atrás
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded,
                      color: Colors.white, size: 22),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: Text(
                    widget.item.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.share_rounded,
                      color: Colors.white, size: 22),
                  onPressed: () => Share.shareXFiles(
                      [XFile(widget.item.fullPath)]),
                ),
              ],
            ),
          ),
        ),

        // Controles centrales (play/pause + seek ±10s)
        Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Retroceder 10s
              _buildControlButton(
                icon: Icons.replay_10_rounded,
                size: 38,
                onTap: () {
                  final newPos = position - const Duration(seconds: 10);
                  _controller.seekTo(
                      newPos < Duration.zero ? Duration.zero : newPos);
                  _showControlsNow();
                },
              ),
              const SizedBox(width: 28),
              // Play/Pause
              GestureDetector(
                onTap: _togglePlayPause,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white30, width: 2),
                  ),
                  child: Icon(
                    isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 42,
                  ),
                ),
              ),
              const SizedBox(width: 28),
              // Adelantar 10s
              _buildControlButton(
                icon: Icons.forward_10_rounded,
                size: 38,
                onTap: () {
                  final newPos = position + const Duration(seconds: 10);
                  _controller.seekTo(
                      newPos > duration ? duration : newPos);
                  _showControlsNow();
                },
              ),
            ],
          ),
        ),

        // Barra inferior: progreso + tiempo + mute
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Seek bar
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 7),
                      overlayShape:
                          const RoundSliderOverlayShape(overlayRadius: 16),
                      activeTrackColor: const Color(0xFF0A84FF),
                      inactiveTrackColor: Colors.white24,
                      thumbColor: Colors.white,
                      overlayColor: Colors.white24,
                    ),
                    child: Slider(
                      value: ratio,
                      onChanged: (v) {
                        _seekTo(v);
                        _showControlsNow();
                      },
                    ),
                  ),

                  // Tiempo + volumen
                  Row(
                    children: [
                      Text(
                        _formatDuration(position),
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12),
                      ),
                      const Text(
                        ' / ',
                        style:
                            TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                      Text(
                        _formatDuration(duration),
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12),
                      ),
                      const Spacer(),
                      // Mute toggle
                      GestureDetector(
                        onTap: () {
                          final isMuted = value.volume == 0;
                          _controller.setVolume(isMuted ? 1.0 : 0.0);
                          _showControlsNow();
                        },
                        child: Icon(
                          value.volume == 0
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded,
                          color: Colors.white70,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required double size,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Icon(icon, color: Colors.white, size: size),
    );
  }
}

// ─────────────────────────────────────────────
// AUDIO PLAYER WIDGET
// ─────────────────────────────────────────────

class _AudioPlayerWidget extends StatefulWidget {
  final FileItem item;

  const _AudioPlayerWidget({required this.item});

  @override
  State<_AudioPlayerWidget> createState() => _AudioPlayerWidgetState();
}

class _AudioPlayerWidgetState extends State<_AudioPlayerWidget> {
  late final AudioPlayer _player;
  bool _isInitializing = true;
  String? _initError;

  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    try {
      await _player.setFilePath(widget.item.fullPath);
      if (mounted) {
        setState(() => _isInitializing = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _initError = e.toString();
        });
      }
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (_isInitializing) {
      return Center(
        child: CircularProgressIndicator(color: colorScheme.primary),
      );
    }

    if (_initError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded,
                size: 56, color: colorScheme.error),
            const SizedBox(height: 12),
            Text('Error al cargar audio',
                style: TextStyle(color: colorScheme.error)),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            colorScheme.primaryContainer.withOpacity(0.4),
            colorScheme.surface,
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Album Art placeholder
            Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.primary.withOpacity(0.3),
                    blurRadius: 30,
                    offset: const Offset(0, 10),
                  )
                ],
              ),
              child: Icon(
                Icons.music_note_rounded,
                size: 120,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 32),

            // File name
            Text(
              widget.item.name,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Text(
              FileUtils.formatFileSize(widget.item.size),
              style: TextStyle(
                color: colorScheme.onSurface.withOpacity(0.55),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 32),

            // Seek bar
            StreamBuilder<Duration>(
              stream: _player.positionStream,
              builder: (context, posSnap) {
                final position = posSnap.data ?? Duration.zero;
                final duration = _player.duration ?? Duration.zero;
                final ratio = duration.inMilliseconds > 0
                    ? (position.inMilliseconds / duration.inMilliseconds)
                        .clamp(0.0, 1.0)
                    : 0.0;

                return Column(
                  children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 8),
                        overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 18),
                      ),
                      child: Slider(
                        value: ratio,
                        onChanged: (v) {
                          final ms =
                              (v * duration.inMilliseconds).round();
                          _player.seek(Duration(milliseconds: ms));
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _formatDuration(position),
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurface.withOpacity(0.6),
                            ),
                          ),
                          Text(
                            _formatDuration(duration),
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurface.withOpacity(0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),

            // Control row
            StreamBuilder<PlayerState>(
              stream: _player.playerStateStream,
              builder: (context, snapshot) {
                final state = snapshot.data;
                final isPlaying = state?.playing ?? false;
                final isLoading =
                    state?.processingState == ProcessingState.loading ||
                        state?.processingState == ProcessingState.buffering;

                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Skip back 10s
                    IconButton(
                      iconSize: 36,
                      icon: const Icon(Icons.replay_10_rounded),
                      color: colorScheme.onSurface,
                      onPressed: () async {
                        final pos = _player.position;
                        final newPos = pos - const Duration(seconds: 10);
                        await _player.seek(
                            newPos < Duration.zero ? Duration.zero : newPos);
                      },
                    ),
                    const SizedBox(width: 16),

                    // Play/Pause
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: colorScheme.primary.withOpacity(0.4),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          )
                        ],
                      ),
                      child: isLoading
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: CircularProgressIndicator(
                                color: colorScheme.onPrimary,
                                strokeWidth: 2.5,
                              ),
                            )
                          : IconButton(
                              icon: Icon(
                                isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 34,
                              ),
                              color: colorScheme.onPrimary,
                              onPressed: () {
                                if (isPlaying) {
                                  _player.pause();
                                } else {
                                  _player.play();
                                }
                              },
                            ),
                    ),
                    const SizedBox(width: 16),

                    // Skip forward 10s
                    IconButton(
                      iconSize: 36,
                      icon: const Icon(Icons.forward_10_rounded),
                      color: colorScheme.onSurface,
                      onPressed: () async {
                        final pos = _player.position;
                        final dur = _player.duration ?? Duration.zero;
                        final newPos = pos + const Duration(seconds: 10);
                        await _player.seek(newPos > dur ? dur : newPos);
                      },
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

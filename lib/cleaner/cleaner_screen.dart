/// Pantalla de limpieza — rediseño con animación de sonar siempre activa.
/// Animación de pulso de anillos expansivos aunque no se esté escaneando.
/// Botón de eliminar único (en barra inferior cuando hay selección).

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../cleaner/cleaner_service.dart';
import '../explorer/file_service.dart';
import '../shared/utils/file_utils.dart';

class CleanerScreen extends StatefulWidget {
  const CleanerScreen({super.key});

  @override
  State<CleanerScreen> createState() => _CleanerScreenState();
}

class _CleanerScreenState extends State<CleanerScreen>
    with TickerProviderStateMixin {
  // Animación del sonar (siempre activa)
  late AnimationController _sonarController;
  // Animación de rotación del radar central
  late AnimationController _radarRotController;
  // Animación de aparición de resultados
  late AnimationController _resultsFadeController;
  late Animation<double> _resultsFade;

  final Set<String> _selectedForDeletion = {};

  @override
  void initState() {
    super.initState();

    _sonarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();

    _radarRotController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();

    _resultsFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _resultsFade = CurvedAnimation(
      parent: _resultsFadeController,
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _sonarController.dispose();
    _radarRotController.dispose();
    _resultsFadeController.dispose();
    super.dispose();
  }

  Future<void> _startScan(CleanerService cleaner) async {
    _resultsFadeController.reset();
    final fileService = context.read<FileService>();
    final rootPath = fileService.currentPath.isNotEmpty
        ? fileService.currentPath
        : '/storage/emulated/0';
    await cleaner.scan(rootPath);
    if (mounted) _resultsFadeController.forward();
  }

  Future<void> _deleteSelected(CleanerService cleaner) async {
    int deletedCount = 0;
    int failedCount = 0;
    int totalBytes = 0;

    for (final path in _selectedForDeletion) {
      try {
        final file = File(path);
        final stat = await file.stat();
        totalBytes += stat.size;
        await file.delete();
        deletedCount++;
      } catch (_) {
        failedCount++;
      }
    }

    cleaner.reset();
    setState(() => _selectedForDeletion.clear());

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failedCount == 0
                ? '✅ $deletedCount eliminados · ${FileUtils.formatFileSize(totalBytes)} liberados'
                : '✅ $deletedCount eliminados · ⚠️ $failedCount fallidos',
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1C1C2E),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(12),
        ),
      );
    }
  }

  double get _selectedBytes {
    double total = 0;
    final cleaner = context.read<CleanerService>();
    final result = cleaner.result;
    if (result == null) return 0;
    for (final group in result.duplicates) {
      for (final path in group.paths.skip(1)) {
        if (_selectedForDeletion.contains(path)) total += group.fileSize;
      }
    }
    for (final f in result.thumbnails) {
      if (_selectedForDeletion.contains(f.path)) total += f.size;
    }
    for (final f in result.caches) {
      if (_selectedForDeletion.contains(f.path)) total += f.size;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final cleaner = context.watch<CleanerService>();

    return Scaffold(
      backgroundColor: const Color(0xFF0D0D0D),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D0D0D),
        title: const Text(
          'Limpiador',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        leading: const BackButton(color: Color(0xFF0A84FF)),
        elevation: 0,
      ),
      body: Stack(
        children: [
          // Contenido principal
          if (cleaner.isScanning)
            _buildScanningState()
          else if (cleaner.result == null)
            _buildIdleState(cleaner)
          else
            _buildResultsState(cleaner),

          // Botón de eliminar flotante (solo cuando hay selección)
          if (_selectedForDeletion.isNotEmpty)
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: _buildDeleteBar(cleaner),
            ),
        ],
      ),
    );
  }

  // ── Estado inicial (idle) con animación de sonar ──────────────────────────
  Widget _buildIdleState(CleanerService cleaner) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Animación de sonar
          _buildSonarWidget(scanning: false),
          const SizedBox(height: 40),
          const Text(
            'Listo para escanear',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 48),
            child: Text(
              'Detecta duplicados, archivos vacíos\ny cachés para liberar espacio',
              style: TextStyle(
                color: Colors.white38,
                fontSize: 14,
                height: 1.6,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 44),
          _buildScanButton(cleaner),
        ],
      ),
    );
  }

  // ── Estado escaneando ──────────────────────────────────────────────────────
  Widget _buildScanningState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildSonarWidget(scanning: true),
          const SizedBox(height: 40),
          const Text(
            'Escaneando...',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Analizando archivos del dispositivo',
            style: TextStyle(color: Colors.white38, fontSize: 13),
          ),
        ],
      ),
    );
  }

  // ── Widget de animación sonar ──────────────────────────────────────────────
  Widget _buildSonarWidget({required bool scanning}) {
    final Color accentColor =
        scanning ? const Color(0xFF30D158) : const Color(0xFF0A84FF);

    return SizedBox(
      width: 220,
      height: 220,
      child: AnimatedBuilder(
        animation: Listenable.merge([_sonarController, _radarRotController]),
        builder: (_, __) {
          return Stack(
            alignment: Alignment.center,
            children: [
              // Anillo pulsante 1
              _buildPulseRing(
                  _sonarController.value, 220, accentColor),
              // Anillo pulsante 2 (desfasado)
              _buildPulseRing(
                  (_sonarController.value + 0.33) % 1.0, 220, accentColor),
              // Anillo pulsante 3 (desfasado)
              _buildPulseRing(
                  (_sonarController.value + 0.66) % 1.0, 220, accentColor),

              // Círculo central con gradiente
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      accentColor.withOpacity(0.3),
                      accentColor.withOpacity(0.05),
                    ],
                  ),
                  border: Border.all(
                    color: accentColor.withOpacity(0.5),
                    width: 1.5,
                  ),
                ),
              ),

              // Radar giratorio (rayo de escáner)
              Transform.rotate(
                angle: _radarRotController.value * 2 * math.pi,
                child: CustomPaint(
                  size: const Size(90, 90),
                  painter: _RadarBeamPainter(color: accentColor),
                ),
              ),

              // Icono central
              Icon(
                scanning
                    ? Icons.manage_search_rounded
                    : Icons.radar_rounded,
                size: 36,
                color: accentColor,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPulseRing(double progress, double maxSize, Color color) {
    final size = maxSize * progress;
    final opacity = (1.0 - progress) * 0.7;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withOpacity(opacity.clamp(0.0, 1.0)),
          width: 1.5,
        ),
      ),
    );
  }

  // ── Botón de escanear con glow ─────────────────────────────────────────────
  Widget _buildScanButton(CleanerService cleaner) {
    return GestureDetector(
      onTap: () => _startScan(cleaner),
      child: AnimatedBuilder(
        animation: _sonarController,
        builder: (_, child) {
          final glow = 0.3 + 0.15 * math.sin(_sonarController.value * math.pi * 2);
          return Container(
            width: 200,
            height: 56,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A84FF), Color(0xFF5E5CE6)],
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0A84FF).withOpacity(glow),
                  blurRadius: 28,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.search_rounded, color: Colors.white, size: 22),
                SizedBox(width: 10),
                Text(
                  'Escanear',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ── Estado con resultados ──────────────────────────────────────────────────
  Widget _buildResultsState(CleanerService cleaner) {
    final result = cleaner.result!;
    final totalRecoverable = result.totalReclaimableBytes;
    final totalFiles = result.duplicatePaths.length +
        result.emptyFiles.length +
        result.thumbnails.length +
        result.caches.length;

    return FadeTransition(
      opacity: _resultsFade,
      child: CustomScrollView(
        slivers: [
          // Tarjeta de resumen
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: _buildResultSummary(
                  cleaner, totalRecoverable, totalFiles),
            ),
          ),
          // Secciones
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildSection(
                  icon: Icons.copy_all_rounded,
                  color: const Color(0xFFFF453A),
                  title: 'Duplicados',
                  count: result.duplicates.length,
                  unit: 'grupos',
                  child: _buildDuplicates(result),
                ),
                const SizedBox(height: 10),
                _buildSection(
                  icon: Icons.file_present_rounded,
                  color: const Color(0xFFFF9F0A),
                  title: 'Archivos vacíos',
                  count: result.emptyFiles.length,
                  unit: 'archivos',
                  child: _buildEmptyFiles(result),
                ),
                const SizedBox(height: 10),
                _buildSection(
                  icon: Icons.grid_view_rounded,
                  color: const Color(0xFFFFD60A),
                  title: 'Miniaturas',
                  count: result.thumbnails.length,
                  unit: 'archivos',
                  child: _buildThumbnails(result),
                ),
                const SizedBox(height: 10),
                _buildSection(
                  icon: Icons.storage_rounded,
                  color: const Color(0xFF0A84FF),
                  title: 'Cachés',
                  count: result.caches.length,
                  unit: 'archivos',
                  child: _buildCaches(result),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultSummary(
      CleanerService cleaner, int totalRecoverable, int totalFiles) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1C1C2E), Color(0xFF16213E)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF30D158).withOpacity(0.25),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF30D158).withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0xFF30D158).withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.cleaning_services_rounded,
              color: Color(0xFF30D158),
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  FileUtils.formatFileSize(totalRecoverable),
                  style: const TextStyle(
                    color: Color(0xFF30D158),
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'recuperables · $totalFiles archivos',
                  style: const TextStyle(color: Colors.white54, fontSize: 13),
                ),
              ],
            ),
          ),
          // Botón de re-escanear
          GestureDetector(
            onTap: () => _startScan(cleaner),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.refresh_rounded,
                      color: Colors.white70, size: 16),
                  SizedBox(width: 6),
                  Text(
                    'Reescanear',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required IconData icon,
    required Color color,
    required String title,
    required int count,
    required String unit,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          title: Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: count > 0
                      ? color.withOpacity(0.15)
                      : Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$count $unit',
                  style: TextStyle(
                    color: count > 0 ? color : Colors.white30,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.expand_more_rounded, color: Colors.white38),
            ],
          ),
          children: count == 0
              ? [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Sin archivos en esta categoría',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.3), fontSize: 13),
                    ),
                  ),
                ]
              : [child],
        ),
      ),
    );
  }

  Widget _buildDuplicates(dynamic result) {
    final groups = result.duplicates as List<DuplicateGroup>;
    return Column(
      children: groups.map<Widget>((group) {
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.04),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      group.fileName,
                      style: const TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w600,
                          fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    FileUtils.formatFileSize(group.fileSize),
                    style: const TextStyle(
                        color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...group.paths.asMap().entries.map((entry) {
                final isKeep = entry.key == 0;
                final path = entry.value;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      if (isKeep)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF30D158).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('Conservar',
                              style: TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF30D158),
                                  fontWeight: FontWeight.w600)),
                        )
                      else
                        Transform.scale(
                          scale: 0.85,
                          child: Checkbox(
                            value: _selectedForDeletion.contains(path),
                            activeColor: const Color(0xFFFF453A),
                            onChanged: (val) {
                              setState(() {
                                if (val == true) {
                                  _selectedForDeletion.add(path);
                                } else {
                                  _selectedForDeletion.remove(path);
                                }
                              });
                            },
                          ),
                        ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          path,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withOpacity(
                                isKeep ? 0.3 : 0.7),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        );
      }).toList()
        ..add(const SizedBox(height: 8)),
    );
  }

  Widget _buildEmptyFiles(dynamic result) {
    final files = result.emptyFiles as List<String>;
    return Column(
      children: files.map<Widget>((path) {
        return CheckboxListTile(
          dense: true,
          activeColor: const Color(0xFFFF9F0A),
          title: Text(
            path.split('/').last,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            path,
            style: const TextStyle(color: Colors.white30, fontSize: 11),
            overflow: TextOverflow.ellipsis,
          ),
          value: _selectedForDeletion.contains(path),
          onChanged: (val) {
            setState(() {
              if (val == true) {
                _selectedForDeletion.add(path);
              } else {
                _selectedForDeletion.remove(path);
              }
            });
          },
        );
      }).toList()
        ..add(const SizedBox(height: 4)),
    );
  }

  Widget _buildThumbnails(dynamic result) {
    final files = result.thumbnails as List<CleanableFile>;
    return Column(
      children: files.map<Widget>((f) {
        return CheckboxListTile(
          dense: true,
          activeColor: const Color(0xFFFFD60A),
          title: Text(
            f.path.split('/').last,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            FileUtils.formatFileSize(f.size),
            style: const TextStyle(color: Colors.white30, fontSize: 11),
          ),
          value: _selectedForDeletion.contains(f.path),
          onChanged: (val) {
            setState(() {
              if (val == true) {
                _selectedForDeletion.add(f.path);
              } else {
                _selectedForDeletion.remove(f.path);
              }
            });
          },
        );
      }).toList()
        ..add(const SizedBox(height: 4)),
    );
  }

  Widget _buildCaches(dynamic result) {
    final files = result.caches as List<CleanableFile>;
    return Column(
      children: files.map<Widget>((f) {
        return CheckboxListTile(
          dense: true,
          activeColor: const Color(0xFF0A84FF),
          title: Text(
            f.path.split('/').last,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            FileUtils.formatFileSize(f.size),
            style: const TextStyle(color: Colors.white30, fontSize: 11),
          ),
          value: _selectedForDeletion.contains(f.path),
          onChanged: (val) {
            setState(() {
              if (val == true) {
                _selectedForDeletion.add(f.path);
              } else {
                _selectedForDeletion.remove(f.path);
              }
            });
          },
        );
      }).toList()
        ..add(const SizedBox(height: 4)),
    );
  }

  // ── Barra de eliminar (único botón) ───────────────────────────────────────
  Widget _buildDeleteBar(CleanerService cleaner) {
    final bytes = _selectedBytes;
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFF453A), Color(0xFFFF2D55)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF453A).withOpacity(0.4),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _deleteSelected(cleaner),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.delete_sweep_rounded,
                    color: Colors.white, size: 22),
                const SizedBox(width: 10),
                Text(
                  'Eliminar ${_selectedForDeletion.length} archivos · ${FileUtils.formatFileSize(bytes.toInt())}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Pintor del rayo de radar ───────────────────────────────────────────────────
class _RadarBeamPainter extends CustomPainter {
  final Color color;
  const _RadarBeamPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    final paint = Paint()
      ..shader = SweepGradient(
        startAngle: -math.pi / 6,
        endAngle: math.pi / 6,
        colors: [color.withOpacity(0), color.withOpacity(0.35)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    final path = Path()
      ..moveTo(center.dx, center.dy)
      ..lineTo(center.dx + radius * math.cos(-math.pi / 6),
          center.dy + radius * math.sin(-math.pi / 6))
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 6,
        math.pi / 3,
        false,
      )
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_RadarBeamPainter oldDelegate) => false;
}

/// Pantalla de estadísticas de almacenamiento — rediseño visual premium.
/// Muestra: indicador circular de uso, barra segmentada por categoría,
/// y tarjetas de categorías con gradientes.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'storage_stats_service.dart';
import '../explorer/file_service.dart';
import '../shared/utils/file_utils.dart';

class StorageStatsScreen extends StatefulWidget {
  const StorageStatsScreen({super.key});

  @override
  State<StorageStatsScreen> createState() => _StorageStatsScreenState();
}

class _StorageStatsScreenState extends State<StorageStatsScreen>
    with TickerProviderStateMixin {
  late AnimationController _ringController;
  late Animation<double> _ringAnim;
  late AnimationController _barController;
  late Animation<double> _barAnim;

  @override
  void initState() {
    super.initState();

    _ringController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _ringAnim = CurvedAnimation(
      parent: _ringController,
      curve: Curves.easeOutCubic,
    );

    _barController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _barAnim = CurvedAnimation(
      parent: _barController,
      curve: Curves.easeOutCubic,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final fileService = context.read<FileService>();
      final stats = context.read<StorageStatsService>();
      final scanPath = fileService.currentPath.isNotEmpty
          ? fileService.currentPath
          : '/storage/emulated/0';
      stats.loadDeviceStats(scanPath).then((_) {
        if (mounted) {
          _ringController.forward();
          Future.delayed(const Duration(milliseconds: 200),
              () => _barController.forward());
        }
      });
    });
  }

  @override
  void dispose() {
    _ringController.dispose();
    _barController.dispose();
    super.dispose();
  }

  Color _categoryColor(String category) {
    switch (category) {
      case 'Imágenes':
        return const Color(0xFF30D158);
      case 'Audio':
        return const Color(0xFF5E5CE6);
      case 'Video':
        return const Color(0xFFFF375F);
      case 'Documentos':
        return const Color(0xFF0A84FF);
      case 'Comprimidos':
        return const Color(0xFFFF9F0A);
      case 'APKs':
        return const Color(0xFF64D2FF);
      default:
        return const Color(0xFF8E8E93);
    }
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'Imágenes':
        return Icons.image_rounded;
      case 'Audio':
        return Icons.music_note_rounded;
      case 'Video':
        return Icons.play_circle_rounded;
      case 'Documentos':
        return Icons.article_rounded;
      case 'Comprimidos':
        return Icons.archive_rounded;
      case 'APKs':
        return Icons.android_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = context.watch<StorageStatsService>();

    return Scaffold(
      backgroundColor: const Color(0xFF0D0D0D),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D0D0D),
        title: const Text(
          'Almacenamiento',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        leading: const BackButton(color: Color(0xFF0A84FF)),
        elevation: 0,
      ),
      body: stats.isLoading
          ? _buildLoading()
          : _buildBody(stats),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(
            color: Color(0xFF0A84FF),
            strokeWidth: 3,
          ),
          SizedBox(height: 20),
          Text(
            'Analizando el dispositivo...',
            style: TextStyle(color: Colors.white54, fontSize: 15),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(StorageStatsService stats) {
    final device = stats.deviceInfo;
    final sorted = stats.categorySizes.entries
        .where((e) => e.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Tarjeta principal con indicador circular ──
          if (device != null && device.totalMB > 0) ...[
            _buildMainStorageCard(device),
            const SizedBox(height: 20),
          ],

          // ── Barra segmentada por categoría ──
          if (sorted.isNotEmpty) ...[
            _buildSectionLabel('Distribución por tipo'),
            const SizedBox(height: 12),
            _buildSegmentedBar(sorted, stats.totalCategorySize),
            const SizedBox(height: 8),
            _buildSegmentLegend(sorted),
            const SizedBox(height: 24),

            // ── Tarjetas de categoría ──
            _buildSectionLabel('Desglose detallado'),
            const SizedBox(height: 12),
            ...sorted.map((e) => _buildCategoryCard(
                  e.key,
                  e.value,
                  stats.totalCategorySize,
                )),
          ],

          // ── Alerta espacio bajo ──
          if (device != null && device.freeMB < 1024) ...[
            const SizedBox(height: 8),
            _buildLowSpaceAlert(device),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Text(
      label.toUpperCase(),
      style: const TextStyle(
        color: Colors.white38,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.2,
      ),
    );
  }

  // ── Tarjeta principal con anillo circular ──────────────────────────────────
  Widget _buildMainStorageCard(DeviceStorageInfo device) {
    final Color ringColor = device.usageRatio < 0.6
        ? const Color(0xFF30D158)
        : device.usageRatio < 0.8
            ? const Color(0xFFFF9F0A)
            : const Color(0xFFFF453A);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF1C1C2E),
            ringColor.withOpacity(0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: ringColor.withOpacity(0.25),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: ringColor.withOpacity(0.15),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          // Anillo circular animado
          AnimatedBuilder(
            animation: _ringAnim,
            builder: (_, __) => SizedBox(
              width: 130,
              height: 130,
              child: CustomPaint(
                painter: _StorageRingPainter(
                  progress: device.usageRatio * _ringAnim.value,
                  color: ringColor,
                  backgroundColor: Colors.white.withOpacity(0.07),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${device.usagePercent}%',
                        style: TextStyle(
                          color: ringColor,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'usado',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(width: 24),

          // Stats
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Almacenamiento\ndel dispositivo',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 20),
                _buildStatRow(
                    Icons.circle, ringColor, 'Usado', device.usedGB),
                const SizedBox(height: 10),
                _buildStatRow(Icons.circle, const Color(0xFF30D158), 'Libre',
                    device.freeGB),
                const SizedBox(height: 10),
                _buildStatRow(
                    Icons.circle, Colors.white24, 'Total', device.totalGB),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatRow(
      IconData icon, Color color, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: color, size: 8),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(color: Colors.white38, fontSize: 12),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            color: color == Colors.white24 ? Colors.white54 : Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  // ── Barra segmentada (iOS-style) ───────────────────────────────────────────
  Widget _buildSegmentedBar(
      List<MapEntry<String, int>> sorted, int total) {
    return AnimatedBuilder(
      animation: _barAnim,
      builder: (_, __) {
        return Container(
          height: 28,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.06),
            borderRadius: BorderRadius.circular(10),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: sorted.map((entry) {
              final fraction = total > 0
                  ? (entry.value / total) * _barAnim.value
                  : 0.0;
              return Flexible(
                flex: (fraction * 10000).round(),
                child: Container(
                  decoration: BoxDecoration(
                    color: _categoryColor(entry.key),
                  ),
                ),
              );
            }).toList()
              ..add(
                // Free space remainder
                Flexible(
                  flex: ((1.0 - _barAnim.value) * 10000).round().clamp(0, 10000),
                  child: Container(color: Colors.transparent),
                ),
              ),
          ),
        );
      },
    );
  }

  Widget _buildSegmentLegend(List<MapEntry<String, int>> sorted) {
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: sorted.map((entry) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: _categoryColor(entry.key),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              entry.key,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
              ),
            ),
          ],
        );
      }).toList(),
    );
  }

  // ── Tarjeta de categoría ───────────────────────────────────────────────────
  Widget _buildCategoryCard(String name, int bytes, int total) {
    final color = _categoryColor(name);
    final pct = total > 0 ? bytes / total : 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: color.withOpacity(0.15),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [color.withOpacity(0.3), color.withOpacity(0.1)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_categoryIcon(name), color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      FileUtils.formatFileSize(bytes),
                      style: TextStyle(
                        color: color,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Stack(
                  children: [
                    Container(
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.07),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    AnimatedBuilder(
                      animation: _barAnim,
                      builder: (_, __) => FractionallySizedBox(
                        widthFactor: (pct * _barAnim.value).clamp(0.0, 1.0),
                        child: Container(
                          height: 5,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [color.withOpacity(0.7), color],
                            ),
                            borderRadius: BorderRadius.circular(3),
                            boxShadow: [
                              BoxShadow(
                                color: color.withOpacity(0.5),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${(pct * 100).toStringAsFixed(1)}% del espacio escaneado',
                  style: const TextStyle(
                    color: Colors.white24,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLowSpaceAlert(DeviceStorageInfo device) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFF453A).withOpacity(0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFFF453A).withOpacity(0.4),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: Color(0xFFFF453A), size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '¡Espacio bajo! Solo quedan ${device.freeGB} libres.',
              style: const TextStyle(
                color: Color(0xFFFF453A),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Pintor del anillo de almacenamiento ────────────────────────────────────────
class _StorageRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color backgroundColor;

  const _StorageRingPainter({
    required this.progress,
    required this.color,
    required this.backgroundColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 10;
    const strokeWidth = 10.0;

    // Fondo del anillo
    final bgPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, bgPaint);

    // Arco de progreso
    final fgPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: -math.pi / 2 + 2 * math.pi,
        colors: [color.withOpacity(0.5), color],
        stops: const [0.0, 1.0],
      ).createShader(
        Rect.fromCircle(center: center, radius: radius),
      );

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2, // Empieza arriba
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      fgPaint,
    );

    // Punto de inicio del arco (glow)
    if (progress > 0) {
      final dotAngle = -math.pi / 2 + 2 * math.pi * progress;
      final dotX = center.dx + radius * math.cos(dotAngle);
      final dotY = center.dy + radius * math.sin(dotAngle);
      final dotPaint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(dotX, dotY), strokeWidth / 2, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_StorageRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

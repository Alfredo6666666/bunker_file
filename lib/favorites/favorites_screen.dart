import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:path/path.dart' as p;

import 'favorites_service.dart';
import '../shared/utils/file_utils.dart';
import '../viewer/file_viewer_screen.dart';
import '../explorer/file_service.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final favs = context.watch<FavoritesService>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Favoritos y Recientes'),
        leading: const BackButton(),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Favoritos', icon: Icon(Icons.star_rounded)),
            Tab(text: 'Recientes', icon: Icon(Icons.history_rounded)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildFavoritesTab(favs, colorScheme),
          _buildRecentsTab(favs, colorScheme),
        ],
      ),
    );
  }

  Widget _buildFavoritesTab(FavoritesService favs, ColorScheme colorScheme) {
    if (favs.favoritePaths.isEmpty) {
      return _buildEmptyState(
        'No tienes favoritos',
        'Selecciona archivos o carpetas y presiona ★ Favorito',
        Icons.star_outline_rounded,
        colorScheme,
      );
    }

    // Separar carpetas y archivos
    final allPaths = favs.favoritePaths.toList();
    final folders = <String>[];
    final files = <String>[];

    for (final path in allPaths) {
      final type = FileSystemEntity.typeSync(path);
      if (type == FileSystemEntityType.directory) {
        folders.add(path);
      } else {
        files.add(path);
      }
    }

    // Ordenar alfabéticamente
    folders.sort((a, b) => p.basename(a).toLowerCase().compareTo(p.basename(b).toLowerCase()));
    files.sort((a, b) => p.basename(a).toLowerCase().compareTo(p.basename(b).toLowerCase()));

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // Carpetas favoritas
        if (folders.isNotEmpty) ...[
          _buildSectionHeader('Carpetas', Icons.folder_rounded, const Color(0xFFFF9F0A), colorScheme),
          const SizedBox(height: 8),
          ...folders.map((path) => _buildFavoriteItem(path, true, favs, colorScheme)),
          const SizedBox(height: 16),
        ],
        // Archivos favoritos
        if (files.isNotEmpty) ...[
          _buildSectionHeader('Archivos', Icons.insert_drive_file_rounded, const Color(0xFF0A84FF), colorScheme),
          const SizedBox(height: 8),
          ...files.map((path) => _buildFavoriteItem(path, false, favs, colorScheme)),
        ],
      ],
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, Color color, ColorScheme colorScheme) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 16),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface.withValues(alpha: 0.6),
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }

  Widget _buildFavoriteItem(String path, bool isDirectory, FavoritesService favs, ColorScheme colorScheme) {
    final exists = isDirectory
        ? Directory(path).existsSync()
        : File(path).existsSync();
    final name = p.basename(path);

    IconData icon;
    Color iconColor;

    if (isDirectory) {
      icon = Icons.folder_rounded;
      iconColor = const Color(0xFFFF9F0A);
    } else if (exists) {
      final ext = p.extension(path).replaceFirst('.', '');
      final fileType = FileUtils.getFileType(ext, null);
      icon = FileUtils.getFileIcon(fileType);
      iconColor = FileUtils.getFileColor(fileType);
    } else {
      icon = Icons.broken_image_rounded;
      iconColor = colorScheme.error;
    }

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: ListTile(
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        title: Text(
          name,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: exists ? colorScheme.onSurface : colorScheme.error,
            decoration: exists ? null : TextDecoration.lineThrough,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          isDirectory ? 'Carpeta' : p.dirname(path).split('/').last,
          style: TextStyle(
            fontSize: 12,
            color: colorScheme.onSurface.withValues(alpha: 0.45),
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: IconButton(
          icon: const Icon(Icons.star_rounded, color: Colors.amber),
          tooltip: 'Quitar de favoritos',
          onPressed: () => favs.toggleFavorite(path),
        ),
        onTap: () {
          if (!exists) return;
          if (isDirectory) {
            // Navegar a la carpeta en el explorador
            final fileService = context.read<FileService>();
            fileService.navigateTo(path);
            Navigator.of(context).pop(); // Cerrar favoritos
          } else {
            // Abrir archivo
            final file = File(path);
            final stat = file.statSync();
            final item = FileItem(
              name: name,
              fullPath: path,
              isDirectory: false,
              size: stat.size,
              lastModified: stat.modified,
              extension: p.extension(path).replaceFirst('.', ''),
            );

            favs.addRecentFile(path);

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => FileViewerScreen(item: item),
              ),
            );
          }
        },
      ),
    );
  }

  Widget _buildRecentsTab(FavoritesService favs, ColorScheme colorScheme) {
    if (favs.recentFiles.isEmpty) {
      return _buildEmptyState(
        'No hay archivos recientes',
        'Los archivos que abras aparecerán aquí',
        Icons.history_rounded,
        colorScheme,
      );
    }
    return _buildRecentsList(favs.recentFiles, favs, colorScheme);
  }

  Widget _buildRecentsList(List<String> paths, FavoritesService favs, ColorScheme colorScheme) {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: paths.length,
      itemBuilder: (context, index) {
        final path = paths[index];
        final file = File(path);
        final exists = file.existsSync();
        final name = p.basename(path);

        FileType fileType = FileType.other;
        if (exists) {
          fileType = FileUtils.getFileType(p.extension(path).replaceFirst('.', ''), null);
        }

        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: ListTile(
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: exists
                    ? FileUtils.getFileColor(fileType).withValues(alpha: 0.12)
                    : colorScheme.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                exists ? FileUtils.getFileIcon(fileType) : Icons.broken_image_rounded,
                color: exists ? FileUtils.getFileColor(fileType) : colorScheme.error,
                size: 22,
              ),
            ),
            title: Text(
              name,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: exists ? colorScheme.onSurface : colorScheme.error,
                decoration: exists ? null : TextDecoration.lineThrough,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              p.dirname(path).split('/').last,
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurface.withValues(alpha: 0.45),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              icon: Icon(
                favs.isFavorite(path) ? Icons.star_rounded : Icons.star_outline_rounded,
                color: favs.isFavorite(path) ? Colors.amber : colorScheme.onSurfaceVariant,
              ),
              onPressed: () => favs.toggleFavorite(path),
            ),
            onTap: () {
              if (exists) {
                final stat = file.statSync();
                final item = FileItem(
                  name: name,
                  fullPath: path,
                  isDirectory: false,
                  size: stat.size,
                  lastModified: stat.modified,
                  extension: p.extension(path).replaceFirst('.', ''),
                );

                favs.addRecentFile(path);

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => FileViewerScreen(item: item),
                  ),
                );
              }
            },
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(String title, String subtitle, IconData icon, ColorScheme colorScheme) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 40,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 13,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
            ),
          ),
        ],
      ),
    );
  }
}

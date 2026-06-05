/// Pantalla principal del explorador de archivos — BunkerFile.
/// Incluye: Drawer expandido, barra contextual de selección, portapapeles,
/// botón Ocultar en bóveda, y fix del bug de lista vacía inicial.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'file_service.dart';
import 'file_item_widget.dart';
import 'file_operations_service.dart';
import 'clipboard_service.dart';
import '../private/private_auth_screen.dart';
import '../shared/utils/dialog_utils.dart';
import '../favorites/favorites_screen.dart';
import '../favorites/favorites_service.dart';
import '../trash/trash_screen.dart';
import '../trash/trash_service.dart';
import '../cleaner/cleaner_screen.dart';
import '../stats/storage_stats_screen.dart';
import '../settings/settings_screen.dart';
import '../tools/compress/compress_bottom_sheet.dart';
import '../tools/converter/image_converter_bottom_sheet.dart';
import '../viewer/file_viewer_screen.dart';
import '../shared/utils/file_utils.dart';

class FileExplorerScreen extends StatefulWidget {
  const FileExplorerScreen({super.key});

  @override
  State<FileExplorerScreen> createState() => _FileExplorerScreenState();
}

class _FileExplorerScreenState extends State<FileExplorerScreen>
    with SingleTickerProviderStateMixin {
  late FileService _fileService;
  late FileOperationsService _fileOps;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _isSearching = false;
  bool _isGridView = true; // Vista cuadrícula por defecto
  final Set<String> _selectedItems = {};
  bool get _isSelectionMode => _selectedItems.isNotEmpty;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;
  // Animation for the contextual tool bar
  late AnimationController _toolBarController;
  late Animation<Offset> _toolBarSlide;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _fadeController.forward();

    _toolBarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _toolBarSlide = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _toolBarController, curve: Curves.easeOut));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fileService = context.read<FileService>();
    _fileOps = context.read<FileOperationsService>();
    // FIX: solo inicializar si todavía no se ha hecho (evita re-inicializaciones)
    if (!_fileService.initialized && !_fileService.loading) {
      _fileService.initialize();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    _fadeController.dispose();
    _toolBarController.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _isSearching = !_isSearching;
      if (!_isSearching) {
        _searchController.clear();
        _fileService.setSearchQuery('');
      } else {
        _searchFocus.requestFocus();
      }
    });
  }

  Future<void> _onItemTap(FileItem item) async {
    if (_isSelectionMode) {
      setState(() {
        if (_selectedItems.contains(item.fullPath)) {
          _selectedItems.remove(item.fullPath);
        } else {
          _selectedItems.add(item.fullPath);
        }
      });
      if (_selectedItems.isEmpty) {
        _toolBarController.reverse();
      }
      return;
    }

    if (item.isDirectory) {
      await _fileService.navigateTo(item.fullPath);
    } else {
      // Abrir visor interno para tipos soportados (incluido video)
      final viewableTypes = [
        FileType.image, FileType.audio, FileType.video, FileType.pdf,
        FileType.document, FileType.code,
      ];
      if (viewableTypes.contains(item.fileType)) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => FileViewerScreen(item: item)),
        );
        // Register as recent
        context.read<FavoritesService>().addRecentFile(item.fullPath);
      } else {
        final result = await _fileOps.openFile(item.fullPath);
        if (!result.success && mounted) {
          DialogUtils.showError(context, result.message);
        }
      }
    }
  }

  void _onItemLongPress(FileItem item) {
    setState(() {
      _selectedItems.add(item.fullPath);
    });
    _toolBarController.forward();
  }

  void _cancelSelection() {
    setState(() => _selectedItems.clear());
    _toolBarController.reverse();
  }

  void _selectAll() {
    setState(() {
      _selectedItems.addAll(
        _fileService.items.map((item) => item.fullPath),
      );
    });
    _toolBarController.forward();
  }

  Future<void> _deleteSelected() async {
    final confirmed = await DialogUtils.showConfirmation(
      context,
      title: 'Mover a papelera',
      message:
          '¿Mover ${_selectedItems.length} elemento(s) a la papelera?',
      confirmText: 'Mover',
      isDangerous: false,
    );

    if (!confirmed || !mounted) return;

    final trash = context.read<TrashService>();
    int success = 0;
    for (final path in _selectedItems.toList()) {
      try {
        await trash.moveToTrash(path);
        success++;
      } catch (e) {
        // Handle error if needed
      }
    }

    if (mounted) {
      DialogUtils.showSuccess(context, '$success elemento(s) movidos a la papelera');
      _cancelSelection();
      await _fileService.refresh();
    }
  }

  Future<void> _createFolder() async {
    final name = await DialogUtils.showTextInput(
      context,
      title: 'Nueva carpeta',
      hint: 'Nombre de la carpeta',
      validator: (v) {
        if (v == null || v.isEmpty) return 'Ingresa un nombre';
        if (v.contains('/')) return 'Nombre inválido';
        return null;
      },
    );

    if (name != null && name.isNotEmpty && mounted) {
      final scaffoldMsg = ScaffoldMessenger.of(context);
      final result = await _fileOps.createFolder(_fileService.currentPath, name);
      if (mounted) {
        if (result.success) {
          await _fileService.refresh();
          // ignore: use_build_context_synchronously
          DialogUtils.showSuccess(context, 'Carpeta "$name" creada');
        } else {
          // ignore: use_build_context_synchronously
          DialogUtils.showError(context, result.message);
        }
      }
      // Suppress unused variable warning
      scaffoldMsg.toString();
    }
  }

  /// Ejecuta la acción de pegar desde el portapapeles.
  Future<void> _pasteFromClipboard() async {
    final clipboard = context.read<ClipboardService>();
    if (!clipboard.hasContent) return;

    final destDir = _fileService.currentPath;
    if (destDir.isEmpty) return;

    final op = clipboard.operation;
    int success = 0;
    int failed = 0;

    for (final entry in clipboard.entries) {
      FileOperationResult result;
      if (op == ClipboardOperation.copy) {
        result = await _fileOps.copy(entry.path, destDir);
      } else {
        result = await _fileOps.move(entry.path, destDir);
      }
      if (result.success) {
        success++;
      } else {
        failed++;
      }
    }

    clipboard.clear();
    await _fileService.refresh();

    if (mounted) {
      final msg = op == ClipboardOperation.copy
          ? '$success archivo(s) copiado(s)'
          : '$success archivo(s) movido(s)';
      if (success > 0) DialogUtils.showSuccess(context, msg);
      if (failed > 0) DialogUtils.showError(context, '$failed elemento(s) fallaron');
    }
  }

  /// Oculta los archivos seleccionados en la bóveda.
  Future<void> _hideSelectedInVault() async {
    final selectedFiles = _fileService.items
        .where((i) => _selectedItems.contains(i.fullPath) && !i.isDirectory)
        .toList();

    if (selectedFiles.isEmpty) {
      DialogUtils.showError(context, 'Solo se pueden ocultar archivos (no carpetas)');
      return;
    }

    final confirmed = await DialogUtils.showConfirmation(
      context,
      title: 'Ocultar en bóveda',
      message:
          '¿Ocultar ${selectedFiles.length} archivo(s) en la bóveda privada?\n\nLos originales serán eliminados y cifrados.',
      confirmText: 'Ocultar',
      isDangerous: false,
    );
    if (!confirmed || !mounted) return;

    // Recopilar las rutas antes de limpiar la selección
    final filePaths = selectedFiles.map((f) => f.fullPath).toList();
    _cancelSelection();

    // Navegar a la bóveda para autenticación — pasar todas las rutas
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PrivateAuthScreen(filesToHide: filePaths),
      ),
    );
    if (mounted) await _fileService.refresh();
  }

  /// Agrega/quita los elementos seleccionados de favoritos.
  Future<void> _toggleFavoritesSelected() async {
    final favs = context.read<FavoritesService>();
    final paths = _selectedItems.toList();
    
    // Verificar si todos ya son favoritos (para decidir si agregar o quitar)
    final allAreFavorites = paths.every((p) => favs.isFavorite(p));
    
    for (final path in paths) {
      if (allAreFavorites) {
        // Quitar todos de favoritos
        if (favs.isFavorite(path)) await favs.toggleFavorite(path);
      } else {
        // Agregar los que no estén en favoritos
        if (!favs.isFavorite(path)) await favs.toggleFavorite(path);
      }
    }
    
    _cancelSelection();
    if (mounted) {
      DialogUtils.showSuccess(
        context,
        allAreFavorites
            ? '${paths.length} elemento(s) quitado(s) de favoritos'
            : '${paths.length} elemento(s) agregado(s) a favoritos',
      );
    }
  }

  void _openPrivateVault() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PrivateAuthScreen()),
    );
  }

  void _navigateTo(BuildContext context, Widget screen) {
    Navigator.of(context).pop(); // close drawer
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  // Show sort options as a bottom sheet
  void _showSortSheet() {
    final fs = _fileService;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ordenar por',
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            ...[
              (SortType.nameAsc, 'Nombre A → Z', Icons.sort_by_alpha_rounded),
              (SortType.nameDesc, 'Nombre Z → A', Icons.sort_by_alpha_rounded),
              (SortType.dateDesc, 'Más recientes', Icons.schedule_rounded),
              (SortType.dateAsc, 'Más antiguos', Icons.history_rounded),
              (SortType.sizeDesc, 'Mayor tamaño', Icons.arrow_downward_rounded),
              (SortType.sizeAsc, 'Menor tamaño', Icons.arrow_upward_rounded),
              (SortType.typeAsc, 'Tipo de archivo', Icons.category_rounded),
            ].map((entry) {
              final (type, label, icon) = entry;
              final isSelected = fs.sortType == type;
              return ListTile(
                leading: Icon(
                  icon,
                  color: isSelected
                      ? Theme.of(ctx).colorScheme.primary
                      : null,
                  size: 20,
                ),
                title: Text(label),
                trailing: isSelected
                    ? Icon(Icons.check_rounded,
                        color: Theme.of(ctx).colorScheme.primary)
                    : null,
                selected: isSelected,
                selectedColor: Theme.of(ctx).colorScheme.primary,
                onTap: () {
                  fs.changeSortType(type);
                  Navigator.pop(ctx);
                },
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // Contextual tool actions for selected items
  Future<void> _compressSelected() async {
    await showCompressSheet(context, _selectedItems.toList());
    _cancelSelection();
    await _fileService.refresh();
  }

  Future<void> _extractSelected() async {
    if (_selectedItems.length == 1) {
      final path = _selectedItems.first;
      await showExtractSheet(context, path);
    }
    _cancelSelection();
    await _fileService.refresh();
  }

  Future<bool> _onWillPop() async {
    if (_isSelectionMode) {
      _cancelSelection();
      return false;
    }
    if (_isSearching) {
      _toggleSearch();
      return false;
    }
    if (_fileService.canGoBack) {
      await _fileService.goBack();
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await _onWillPop();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: _buildAppBar(),
        body: FadeTransition(
          opacity: _fadeAnim,
          child: Column(
            children: [
              _buildBreadcrumb(),
              if (_isSearching) _buildSearchBar(),
              Expanded(child: _buildFileList()),
            ],
          ),
        ),
        floatingActionButton: _buildFAB(),
        bottomNavigationBar: _buildContextualToolBar(),
        drawer: _buildDrawer(),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final theme = Theme.of(context);
    if (_isSelectionMode) {
      return AppBar(
        backgroundColor: theme.colorScheme.primary.withOpacity(0.12),
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: theme.colorScheme.primary),
          onPressed: _cancelSelection,
        ),
        title: Text(
          '${_selectedItems.length} seleccionado(s)',
          style: TextStyle(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.select_all_rounded, color: theme.colorScheme.primary),
            tooltip: 'Seleccionar todo',
            onPressed: _selectAll,
          ),
        ],
      );
    }

    return AppBar(
      backgroundColor: theme.scaffoldBackgroundColor,
      leading: Builder(
        builder: (ctx) => IconButton(
          icon: const Icon(Icons.menu_rounded),
          onPressed: () => Scaffold.of(ctx).openDrawer(),
        ),
      ),
      title: Consumer<FileService>(
        builder: (ctx, fs, _) => Text(
          fs.availableStorages.isEmpty
              ? 'BunkerFile'
              : fs.availableStorages.first.name,
        ),
      ),
      actions: [
        // Favorite current folder button
        Consumer<FavoritesService>(
          builder: (ctx, favs, _) {
            final currentPath = _fileService.currentPath;
            if (currentPath.isEmpty) return const SizedBox.shrink();
            final isFav = favs.isFavorite(currentPath);
            return IconButton(
              icon: Icon(
                isFav ? Icons.star_rounded : Icons.star_border_rounded,
                color: isFav ? Colors.amber : null,
              ),
              tooltip: isFav ? 'Quitar de favoritos' : 'Agregar a favoritos',
              onPressed: () async {
                await favs.toggleFavorite(currentPath);
                if (mounted) {
                  DialogUtils.showSuccess(
                    context,
                    isFav
                        ? 'Quitado de favoritos'
                        : 'Carpeta agregada a favoritos',
                  );
                }
              },
            );
          },
        ),
        IconButton(
          icon: Icon(_isSearching ? Icons.search_off_rounded : Icons.search_rounded),
          tooltip: 'Buscar',
          onPressed: _toggleSearch,
        ),
        IconButton(
          icon: Icon(_isGridView ? Icons.view_list_rounded : Icons.grid_view_rounded),
          tooltip: _isGridView ? 'Vista lista' : 'Vista cuadrícula',
          onPressed: () => setState(() => _isGridView = !_isGridView),
        ),
        IconButton(
          icon: const Icon(Icons.sort_rounded),
          tooltip: 'Ordenar',
          onPressed: _showSortSheet,
        ),
      ],
    );
  }

  Widget _buildBreadcrumb() {
    final theme = Theme.of(context);
    return Consumer<FileService>(
      builder: (ctx, fs, _) {
        final segments = fs.pathSegments;
        if (segments.isEmpty) return const SizedBox.shrink();

        return Container(
          height: 44,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(
              bottom: BorderSide(
                color: theme.dividerColor.withOpacity(0.5),
                width: 0.5,
              ),
            ),
          ),
          child: Row(
            children: [
              IconButton(
                icon: Icon(
                  Icons.home_rounded,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                onPressed: () => fs.goToRoot(),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              Expanded(
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: segments.length,
                  itemBuilder: (ctx, index) {
                    final segment = segments[index];
                    final isLast = index == segments.length - 1;

                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (index > 0)
                          Icon(
                            Icons.chevron_right_rounded,
                            color: theme.dividerColor,
                            size: 16,
                          ),
                        TextButton(
                          onPressed:
                              isLast ? null : () => fs.navigateTo(segment.path),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            segment.name,
                            style: TextStyle(
                              color: isLast
                                  ? theme.colorScheme.onSurface
                                  : theme.colorScheme.primary,
                              fontSize: 13,
                              fontWeight: isLast
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSearchBar() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      color: theme.colorScheme.surface,
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocus,
              style: theme.textTheme.bodyMedium,
              decoration: InputDecoration(
                hintText: 'Buscar archivos...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          _fileService.setSearchQuery('');
                        },
                      )
                    : null,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                isDense: true,
              ),
              onChanged: (value) {
                _fileService.setSearchQuery(value);
                setState(() {});
              },
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: () {
              if (_searchController.text.isNotEmpty) {
                _fileService.searchRecursive(_searchController.text);
              }
            },
            icon: const Icon(Icons.folder_open_rounded, size: 16),
            label: const Text('Subcarpetas', style: TextStyle(fontSize: 12)),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFileList() {
    return Consumer<FileService>(
      builder: (ctx, fs, _) {
        if (fs.loading) {
          return Center(
            child: CircularProgressIndicator(
              color: Theme.of(context).colorScheme.primary,
              strokeWidth: 3,
            ),
          );
        }

        if (fs.error != null) {
          return _buildErrorState(fs.error!);
        }

        if (fs.items.isEmpty) {
          return _buildEmptyState(fs.searchQuery);
        }

        // ── Vista cuadrícula (predeterminada) ──
        if (_isGridView) {
          return GridView.builder(
            padding: const EdgeInsets.all(10),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 0.82,
            ),
            itemCount: fs.items.length,
            itemBuilder: (ctx, index) {
              final item = fs.items[index];
              return FileItemWidget(
                item: item,
                isSelected: _selectedItems.contains(item.fullPath),
                isSelectionMode: _isSelectionMode,
                isGridView: true,
                onTap: () => _onItemTap(item),
                onLongPress: () => _onItemLongPress(item),
                onDeleted: () async => await fs.refresh(),
                onRenamed: (_) async => await fs.refresh(),
              );
            },
          );
        }

        // ── Vista lista ──
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          itemCount: fs.items.length,
          itemBuilder: (ctx, index) {
            final item = fs.items[index];
            return FileItemWidget(
              item: item,
              isSelected: _selectedItems.contains(item.fullPath),
              isSelectionMode: _isSelectionMode,
              isGridView: false,
              onTap: () => _onItemTap(item),
              onLongPress: () => _onItemLongPress(item),
              onDeleted: () async => await fs.refresh(),
              onRenamed: (_) async => await fs.refresh(),
            );
          },
        );
      },
    );
  }

  Widget _buildEmptyState(String searchQuery) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            searchQuery.isNotEmpty
                ? Icons.search_off_rounded
                : Icons.folder_open_rounded,
            size: 72,
            color: theme.colorScheme.onSurface.withOpacity(0.2),
          ),
          const SizedBox(height: 16),
          Text(
            searchQuery.isNotEmpty
                ? 'No se encontraron archivos'
                : 'Esta carpeta está vacía',
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurface.withOpacity(0.5),
            ),
          ),
          if (searchQuery.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Sin resultados para "$searchQuery"',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildErrorState(String error) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, size: 64, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(
              'Error al acceder',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(error, style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => _fileService.goToRoot(),
              icon: const Icon(Icons.home_rounded),
              label: const Text('Ir al inicio'),
            ),
          ],
        ),
      ),
    );
  }

  /// FAB: Pegar si hay contenido en portapapeles, si no crear carpeta.
  Widget? _buildFAB() {
    return Consumer<ClipboardService>(
      builder: (ctx, clipboard, _) {
        if (clipboard.hasContent) {
          // FAB de pegar con info del portapapeles
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FloatingActionButton.extended(
                onPressed: _pasteFromClipboard,
                icon: const Icon(Icons.content_paste_rounded),
                label: Text(clipboard.description),
                backgroundColor: clipboard.operation == ClipboardOperation.copy
                    ? const Color(0xFF30D158)
                    : const Color(0xFFFF9F0A),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => clipboard.clear(),
                child: Text(
                  'Cancelar',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          );
        }
        // FAB normal: crear carpeta
        return FloatingActionButton(
          onPressed: _createFolder,
          tooltip: 'Nueva carpeta',
          child: const Icon(Icons.create_new_folder_rounded),
        );
      },
    );
  }

  /// Contextual tool bar that slides up when files are selected.
  Widget? _buildContextualToolBar() {
    if (!_isSelectionMode) return null;

    final selectedPaths = _selectedItems.toList();
    final allItems = _fileService.items;
    final selectedItems = allItems
        .where((i) => selectedPaths.contains(i.fullPath))
        .toList();

    final hasFolder = selectedItems.any((i) => i.isDirectory);
    final hasZip = selectedItems.any(
        (i) => !i.isDirectory && i.extension.toLowerCase() == 'zip');
    final allImages = selectedItems.isNotEmpty &&
        selectedItems.every((i) =>
            !i.isDirectory &&
            ['jpg', 'jpeg', 'png', 'webp', 'bmp']
                .contains(i.extension.toLowerCase()));
    final isSingleFolder =
        selectedItems.length == 1 && selectedItems.first.isDirectory;

    return SlideTransition(
      position: _toolBarSlide,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 12,
              offset: const Offset(0, -4),
            ),
          ],
          border: Border(
            top: BorderSide(
              color: Theme.of(context).dividerColor.withOpacity(0.5),
              width: 0.5,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Favorito (archivos y carpetas)
                _buildToolButton(
                  icon: Icons.star_rounded,
                  label: 'Favorito',
                  color: Colors.amber,
                  onTap: _toggleFavoritesSelected,
                ),
                // Ocultar en bóveda (solo archivos)
                if (!hasFolder)
                  _buildToolButton(
                    icon: Icons.lock_rounded,
                    label: 'Ocultar',
                    color: const Color(0xFF5E5CE6),
                    onTap: _hideSelectedInVault,
                  ),
                // Comprimir
                _buildToolButton(
                  icon: Icons.archive_rounded,
                  label: 'Comprimir',
                  color: const Color(0xFFFF9F0A),
                  onTap: _compressSelected,
                ),
                // Extraer (solo para ZIP)
                if (hasZip && selectedItems.length == 1)
                  _buildToolButton(
                    icon: Icons.unarchive_rounded,
                    label: 'Extraer',
                    color: const Color(0xFF64D2FF),
                    onTap: _extractSelected,
                  ),
                // Convertir imágenes
                if (allImages)
                  _buildToolButton(
                    icon: Icons.image_rounded,
                    label: 'Convertir',
                    color: const Color(0xFF5E5CE6),
                    onTap: () async {
                      await showConverterSheet(context, selectedPaths);
                      _cancelSelection();
                      await _fileService.refresh();
                    },
                  ),
                // Compartir (solo no-directorios)
                if (!hasFolder)
                  _buildToolButton(
                    icon: Icons.share_rounded,
                    label: 'Compartir',
                    color: Theme.of(context).colorScheme.primary,
                    onTap: () async {
                      for (final path in selectedPaths) {
                        await _fileOps.shareFile(path);
                      }
                      _cancelSelection();
                    },
                  ),
                // Eliminar (papelera)
                _buildToolButton(
                  icon: Icons.delete_outline_rounded,
                  label: 'Papelera',
                  color: Theme.of(context).colorScheme.error,
                  onTap: _deleteSelected,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: color,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer() {
    final theme = Theme.of(context);
    return Consumer<FileService>(
      builder: (ctx, fs, _) => Drawer(
        backgroundColor: theme.colorScheme.surface,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0A84FF), Color(0xFF5E5CE6)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.lock_outlined, color: Colors.white),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('BunkerFile', style: theme.textTheme.titleLarge),
                        Text('Almacenamiento seguro', style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ],
                ),
              ),

              const Divider(),

              // Storage section
              _buildDrawerSectionLabel(ctx, 'ALMACENAMIENTO'),
              ...fs.availableStorages.map(
                (storage) => ListTile(
                  leading: Icon(
                    storage.isRemovable
                        ? Icons.sd_card_rounded
                        : Icons.phone_android_rounded,
                    color: const Color(0xFFFF9F0A),
                  ),
                  title: Text(storage.name),
                  subtitle: Text(
                    storage.path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    fs.navigateTo(storage.path);
                  },
                ),
              ),

              const Divider(),

              // Navigation section
              _buildDrawerSectionLabel(ctx, 'NAVEGACIÓN RÁPIDA'),

              _buildDrawerItem(
                ctx,
                icon: Icons.star_rounded,
                label: 'Favoritos y Recientes',
                color: Colors.amber,
                onTap: () => _navigateTo(ctx, const FavoritesScreen()),
              ),
              _buildDrawerItem(
                ctx,
                icon: Icons.cleaning_services_rounded,
                label: 'Limpiador de Archivos',
                color: const Color(0xFF30D158),
                onTap: () => _navigateTo(ctx, const CleanerScreen()),
              ),
              // Trash with item count badge
              Consumer<TrashService>(
                builder: (ctx2, trash, _) => _buildDrawerItem(
                  ctx,
                  icon: Icons.delete_rounded,
                  label: 'Papelera',
                  color: theme.colorScheme.error,
                  badge: trash.itemCount > 0 ? '${trash.itemCount}' : null,
                  onTap: () => _navigateTo(ctx, const TrashScreen()),
                ),
              ),
              _buildDrawerItem(
                ctx,
                icon: Icons.bar_chart_rounded,
                label: 'Estadísticas',
                color: const Color(0xFF5E5CE6),
                onTap: () => _navigateTo(ctx, const StorageStatsScreen()),
              ),

              const Divider(),

              // Security section
              _buildDrawerSectionLabel(ctx, 'SEGURIDAD'),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF5E5CE6).withOpacity(0.12),
                      const Color(0xFF0A84FF).withOpacity(0.12),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF5E5CE6).withOpacity(0.25),
                  ),
                ),
                child: ListTile(
                  leading: const Icon(Icons.security_rounded,
                      color: Color(0xFF5E5CE6)),
                  title: Text(
                    'Bóveda Privada',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Archivos cifrados AES-256',
                    style: theme.textTheme.bodySmall,
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openPrivateVault();
                  },
                ),
              ),

              const Spacer(),

              const Divider(),

              // Settings at the bottom
              ListTile(
                leading: const Icon(Icons.settings_rounded),
                title: const Text('Configuración'),
                onTap: () => _navigateTo(ctx, const SettingsScreen()),
              ),

              // Version
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  'FileVault Explorer v1.0.0',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withOpacity(0.2),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDrawerSectionLabel(BuildContext context, String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              letterSpacing: 1.0,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }

  Widget _buildDrawerItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    String? badge,
  }) {
    return ListTile(
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(icon, color: color),
          if (badge != null)
            Positioned(
              right: -6,
              top: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.error,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
      title: Text(label),
      onTap: onTap,
    );
  }
}

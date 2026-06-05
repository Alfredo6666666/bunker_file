import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../auth/user_service.dart';
import '../auth/login_screen.dart';
import '../shared/theme/app_theme.dart';
import '../shared/utils/file_utils.dart';
import '../favorites/favorites_service.dart';
import 'settings_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String? _userEmail;
  bool _loadingEmail = true;

  @override
  void initState() {
    super.initState();
    _loadEmail();
  }

  Future<void> _loadEmail() async {
    final email = await UserService.getEmail();
    if (mounted) {
      setState(() {
        _userEmail = email;
        _loadingEmail = false;
      });
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cerrar sesión',
            style: TextStyle(color: Colors.white)),
        content: const Text(
          '¿Estás seguro? Tendrás que iniciar sesión de nuevo la próxima vez.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child:
                const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFF453A)),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    // Limpiar datos de sesión
    await UserService.clearSession();

    if (!mounted) return;
    // Navegar al login y limpiar todo el stack
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Configuración'),
      ),
      body: Consumer2<SettingsService, FavoritesService>(
        builder: (context, settings, favs, _) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Perfil de usuario ──────────────────────────────────────
              _buildProfileCard(favs),
              const SizedBox(height: 24),

              // ── Apariencia ────────────────────────────────────────────
              _buildSectionTitle(context, 'Apariencia'),
              _buildThemeCard(context, settings),
              const SizedBox(height: 24),

              // ── Papelera ──────────────────────────────────────────────
              _buildSectionTitle(context, 'Papelera de Reciclaje'),
              _buildTrashRetentionCard(context, settings),
              const SizedBox(height: 24),

              // ── Cuenta ────────────────────────────────────────────────
              _buildSectionTitle(context, 'Cuenta'),
              _buildLogoutCard(),
            ],
          );
        },
      ),
    );
  }

  // ── Profile card ─────────────────────────────────────────────────────────

  Widget _buildProfileCard(FavoritesService favs) {
    final initials = _userEmail != null && _userEmail!.isNotEmpty
        ? _userEmail![0].toUpperCase()
        : '?';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A1A2E), Color(0xFF16213E)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF0A84FF).withOpacity(0.25)),
      ),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF0A84FF), Color(0xFF5E5CE6)],
              ),
            ),
            child: Center(
              child: Text(
                initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _loadingEmail
                    ? Container(
                        height: 14,
                        width: 120,
                        decoration: BoxDecoration(
                          color: Colors.white12,
                          borderRadius: BorderRadius.circular(7),
                        ),
                      )
                    : Text(
                        _userEmail ?? 'Usuario',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                const SizedBox(height: 6),
                // Stats row
                Row(
                  children: [
                    _buildStatBadge(
                      icon: Icons.star_rounded,
                      label:
                          '${favs.favoritePaths.length} favorito(s)',
                      color: Colors.amber,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 12),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ── Sections ──────────────────────────────────────────────────────────────

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
      ),
    );
  }

  Widget _buildThemeCard(BuildContext context, SettingsService settings) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            _buildThemeOption(
              context: context,
              settings: settings,
              mode: ThemeMode.dark,
              icon: Icons.dark_mode_rounded,
              label: 'Oscuro',
              subtitle: 'Fondo negro — ahorra batería',
            ),
            _buildThemeOption(
              context: context,
              settings: settings,
              mode: ThemeMode.light,
              icon: Icons.light_mode_rounded,
              label: 'Claro',
              subtitle: 'Fondo blanco',
            ),
            _buildThemeOption(
              context: context,
              settings: settings,
              mode: ThemeMode.system,
              icon: Icons.brightness_auto_rounded,
              label: 'Sistema',
              subtitle: 'Sigue la configuración del teléfono',
              isLast: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeOption({
    required BuildContext context,
    required SettingsService settings,
    required ThemeMode mode,
    required IconData icon,
    required String label,
    required String subtitle,
    bool isLast = false,
  }) {
    final isSelected = settings.themeMode == mode;
    final color = Theme.of(context).colorScheme.primary;
    return Column(
      children: [
        ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isSelected ? color.withOpacity(0.15) : Colors.white10,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon,
                color: isSelected ? color : Colors.white38, size: 20),
          ),
          title: Text(
            label,
            style: TextStyle(
              fontWeight:
                  isSelected ? FontWeight.w700 : FontWeight.w400,
              color: isSelected ? Colors.white : Colors.white70,
            ),
          ),
          subtitle: Text(subtitle,
              style: const TextStyle(color: Colors.white38, fontSize: 12)),
          trailing: isSelected
              ? Icon(Icons.check_circle_rounded, color: color)
              : const Icon(Icons.circle_outlined,
                  color: Colors.white24, size: 22),
          onTap: () => settings.setThemeMode(mode),
        ),
        if (!isLast)
          const Divider(height: 1, indent: 64, color: Colors.white10),
      ],
    );
  }

  // ── Trash ──────────────────────────────────────────────────────────────

  Widget _buildTrashRetentionCard(
      BuildContext context, SettingsService settings) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Text(
              'Tiempo antes de que los archivos se eliminen permanentemente.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white54,
                  ),
            ),
          ),
          RadioListTile<int>(
            title: const Text('7 días'),
            value: 7,
            groupValue: settings.defaultTrashRetentionDays,
            onChanged: (days) => settings.setDefaultTrashRetentionDays(days!),
          ),
          RadioListTile<int>(
            title: const Text('14 días'),
            value: 14,
            groupValue: settings.defaultTrashRetentionDays,
            onChanged: (days) => settings.setDefaultTrashRetentionDays(days!),
          ),
          RadioListTile<int>(
            title: const Text('30 días'),
            value: 30,
            groupValue: settings.defaultTrashRetentionDays,
            onChanged: (days) => settings.setDefaultTrashRetentionDays(days!),
          ),
        ],
      ),
    );
  }

  Widget _buildLogoutCard() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFFF453A).withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.logout_rounded,
            color: Color(0xFFFF453A),
            size: 22,
          ),
        ),
        title: const Text(
          'Cerrar sesión',
          style: TextStyle(
            color: Color(0xFFFF453A),
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: const Text(
          'Se borrará la sesión activa',
          style: TextStyle(color: Colors.white38, fontSize: 12),
        ),
        onTap: _logout,
      ),
    );
  }
}

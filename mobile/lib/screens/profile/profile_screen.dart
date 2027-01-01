import '../guided_tour.dart';
import '../../l10n/food_localization.dart';
import '../../l10n/localization.dart';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_brand.dart';
import '../../providers/auth_provider.dart';
import '../../providers/badges_provider.dart';
import '../../providers/foods_provider.dart';
import '../../providers/settings_provider.dart';
import '../../theme.dart';
import '../../updates/android_updates.dart';
import '../../updates/update_ui.dart';
import '../../widgets/agent_connections_sheet.dart';
import '../../widgets/at_table.dart';
import '../../widgets/profile_drawer.dart';
import 'general_screen.dart';
import 'profile_appearance.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _supabase = Supabase.instance.client;
  final _picker = ImagePicker();

  String? _avatarUrl;
  bool _uploading = false;
  late final _installedBuild = AndroidUpdates().installed().then<Installed?>(
        (build) => build,
        onError: (Object _) => null,
      );

  @override
  void initState() {
    super.initState();
    _loadAvatar();
  }

  // ── Load ──────────────────────────────────────────────────────────────────

  Future<void> _loadAvatar() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;
    try {
      final row = await _supabase
          .from('profiles')
          .select('avatar_url')
          .eq('id', userId)
          .maybeSingle();
      if (mounted) {
        setState(() => _avatarUrl = row?['avatar_url'] as String?);
      }
    } catch (_) {}
  }

  // ── Upload ────────────────────────────────────────────────────────────────

  Future<void> _pickAndUpload(ImageSource source) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    final XFile? file = await _picker.pickImage(
      source: source,
      imageQuality: 90,
    );
    if (file == null || !mounted) return;

    // Show crop/zoom screen — returns PNG bytes of the cropped circle
    final Uint8List? croppedBytes = await Navigator.push<Uint8List>(
      context,
      MaterialPageRoute(
        builder: (_) => _AvatarCropScreen(imageFile: file),
        fullscreenDialog: true,
      ),
    );
    if (croppedBytes == null || !mounted) return;

    setState(() => _uploading = true);
    try {
      final storagePath = '$userId/avatar';
      await _supabase.storage.from('avatars').uploadBinary(
            storagePath,
            croppedBytes,
            fileOptions:
                const FileOptions(contentType: 'image/png', upsert: true),
          );

      final publicUrl =
          _supabase.storage.from('avatars').getPublicUrl(storagePath);

      await _supabase
          .from('profiles')
          .update({'avatar_url': publicUrl}).eq('id', userId);

      if (mounted) {
        setState(() => _avatarUrl =
            '$publicUrl?v=${DateTime.now().millisecondsSinceEpoch}');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.genericSaveError)),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  // ── Remove ────────────────────────────────────────────────────────────────

  Future<void> _removeAvatar() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    setState(() => _uploading = true);
    try {
      await _supabase.storage.from('avatars').remove(['$userId/avatar']);
      await _supabase
          .from('profiles')
          .update({'avatar_url': null}).eq('id', userId);
      if (mounted) setState(() => _avatarUrl = null);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.genericSaveError)),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  // ── Bottom sheet ──────────────────────────────────────────────────────────

  void _showAvatarSheet(BuildContext context, {required bool atTable}) {
    showProfileDrawer(
      context,
      title: context.l10n.profilePhoto,
      atTable: atTable,
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 8),
        children: [
          _SheetOption(
            icon: Icons.camera_alt_outlined,
            label: context.l10n.takePhoto,
            onTap: () {
              Navigator.pop(context);
              _pickAndUpload(ImageSource.camera);
            },
          ),
          _SheetOption(
            icon: Icons.photo_library_outlined,
            label: context.l10n.chooseFromGallery,
            onTap: () {
              Navigator.pop(context);
              _pickAndUpload(ImageSource.gallery);
            },
          ),
          if (_avatarUrl != null) ...[
            const Divider(indent: 16, endIndent: 16),
            _SheetOption(
              icon: Icons.delete_outline,
              label: context.l10n.removePhoto,
              color: AppColors.danger,
              onTap: () {
                Navigator.pop(context);
                _removeAvatar();
              },
            ),
          ],
        ],
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    return ProfileAppearance(
      builder: (context, atTable) => _buildProfile(context, atTable, user),
    );
  }

  Widget _buildProfile(BuildContext context, bool atTable, User? user) {
    final cs = AppColorScheme.of(context);

    final name = (user?.userMetadata?['display_username'] as String?)?.trim();
    final displayName = name != null && name.isNotEmpty
        ? name
        : user?.email?.split('@').first ?? context.l10n.user;
    final email = user?.email ?? '';
    final initial = displayName.isEmpty
        ? 'U'
        : String.fromCharCode(displayName.runes.first).toUpperCase();

    if (atTable) {
      return Consumer(
        builder: (context, tableRef, _) =>
            _buildAtTableProfile(context, tableRef, displayName, initial),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.profile),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        children: [
          // ── Avatar + name ────────────────────────────────────────────────
          Center(
            child: Column(
              children: [
                GestureDetector(
                  onTap: _uploading
                      ? null
                      : () => _showAvatarSheet(context, atTable: atTable),
                  child: Stack(
                    children: [
                      // Avatar circle
                      Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.protein.withValues(alpha: 0.15),
                          border: Border.all(
                            color: AppColors.protein.withValues(alpha: 0.4),
                            width: 2,
                          ),
                        ),
                        child: ClipOval(
                          child: _uploading
                              ? const Center(
                                  child: SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: AppColors.protein,
                                    ),
                                  ),
                                )
                              : _avatarUrl != null
                                  ? Image.network(
                                      _avatarUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          _initialsWidget(initial),
                                    )
                                  : _initialsWidget(initial),
                        ),
                      ),
                      // Camera badge
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: AppColors.protein,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: cs.bg,
                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            size: 13,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  displayName,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: cs.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  email,
                  style: TextStyle(
                    fontSize: 13,
                    color: cs.textMuted,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          // ── Category nav rows ─────────────────────────────────────────────
          _CategoryCard(
            rows: [
              _CategoryRow(
                icon: Icons.explore_outlined,
                iconColor: AppColors.protein,
                iconBg: AppColors.protein.withValues(alpha: 0.12),
                title: context.l10n.tour,
                subtitle: context.l10n.tourAbout,
                onTap: () => showGuidedTour(context),
              ),
              _CategoryRow(
                icon: Icons.settings_outlined,
                iconColor: AppColors.protein,
                iconBg: AppColors.protein.withValues(alpha: 0.12),
                title: context.l10n.general,
                subtitle: context.l10n.accountAppearanceLanguage,
                onTap: () => context.push('/profile/general'),
              ),
              _CategoryRow(
                icon: Icons.track_changes_rounded,
                iconColor: AppColors.protein,
                iconBg: AppColors.protein.withValues(alpha: 0.12),
                title: context.l10n.dailyGoals,
                subtitle: context.l10n.goalModeMacroTargets,
                onTap: () => context.push('/profile/goals'),
              ),
              _CategoryRow(
                icon: Icons.monitor_weight_outlined,
                iconColor: AppColors.protein,
                iconBg: AppColors.protein.withValues(alpha: 0.12),
                title: context.l10n.bodyStats,
                subtitle: context.l10n.ageWeightHeightActivity,
                onTap: () => context.push('/profile/stats'),
              ),
              _CategoryRow(
                icon: Icons.emoji_events_outlined,
                iconColor: AppColors.protein,
                iconBg: AppColors.protein.withValues(alpha: 0.12),
                title: context.l10n.achievements,
                subtitle: context.l10n.badgesMilestones,
                onTap: () => context.push('/badges'),
              ),
              _CategoryRow(
                icon: Icons.bar_chart_rounded,
                iconColor: AppColors.kcal,
                iconBg: AppColors.kcal.withValues(alpha: 0.12),
                title: context.l10n.weeklyReports,
                subtitle: context.l10n.insightsHistoryFromPastWeeks,
                onTap: () => context.push('/profile/weekly-reports'),
              ),
              _CategoryRow(
                icon: Icons.link_rounded,
                iconColor: AppColors.protein,
                iconBg: AppColors.protein.withValues(alpha: 0.12),
                title: context.l10n.aiConnections,
                subtitle: context.l10n.readOnlyAccessForAiAgents,
                onTap: () => showAgentConnectionsSheet(context, atTable: false),
                isLast: true,
              ),
            ],
          ),

          const SizedBox(height: 28),

          // ── Sign out ──────────────────────────────────────────────────────
          OutlinedButton.icon(
            onPressed: () => _confirmSignOut(context),
            icon: const Icon(Icons.logout, color: AppColors.danger),
            label: Text(
              context.l10n.signOut2,
              style: TextStyle(color: AppColors.danger),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.danger),
              minimumSize: const Size.fromHeight(48),
            ),
          ),
          const SizedBox(height: 20),
          _buildFooter(
            context,
            french: ref.watch(settingsProvider).language == 'fr',
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildAtTableProfile(
    BuildContext context,
    WidgetRef tableRef,
    String name,
    String initial,
  ) {
    final colors = AppColorScheme.of(context);
    final settings = tableRef.watch(settingsProvider);
    final earnedBadges = tableRef.watch(earnedBadgeCountProvider);

    _CategoryRow row({
      required IconData icon,
      required Color ink,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
      bool isLast = false,
    }) =>
        _CategoryRow(
          icon: icon,
          iconColor: ink,
          iconBg: Color.alphaBlend(ink.withValues(alpha: 0.1), colors.bg),
          title: title,
          subtitle: subtitle,
          onTap: onTap,
          isLast: isLast,
          atTable: true,
        );

    void openAccount() {
      Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute(
          builder: (_) =>
              GeneralScreen(accountOnly: true, onSignOut: _confirmSignOut),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(appName, style: AtTable.display(context, 28)),
        titleSpacing: 20,
      ),
      body: ListView(
        key: const PageStorageKey('at-table-profile-scroll'),
        padding: EdgeInsets.fromLTRB(
            20, 7, 20, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(context.l10n.profile, style: AtTable.display(context, 54)),
          const SizedBox(height: 17),
          Material(
            color: colors.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: colors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: context.l10n.changeProfilePhoto,
                    child: InkWell(
                      onTap: _uploading
                          ? null
                          : () => _showAvatarSheet(context, atTable: true),
                      customBorder: const CircleBorder(),
                      child: SizedBox.square(
                        dimension: 68,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CircleAvatar(
                                backgroundColor: colors.bg,
                                child: ClipOval(
                                  child: _uploading
                                      ? const SizedBox.square(
                                          dimension: 22,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2),
                                        )
                                      : _avatarUrl == null
                                          ? Center(
                                              child: Text(initial,
                                                  style: AtTable.display(
                                                      context, 43)))
                                          : Image.network(
                                              _avatarUrl!,
                                              width: 68,
                                              height: 68,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  Center(
                                                child: Text(initial,
                                                    style: AtTable.display(
                                                        context, 43)),
                                              ),
                                            ),
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: CircleAvatar(
                                radius: 11,
                                backgroundColor:
                                    Theme.of(context).colorScheme.primary,
                                foregroundColor:
                                    Theme.of(context).colorScheme.onPrimary,
                                child: const Icon(Icons.camera_alt_outlined,
                                    size: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(name, style: AtTable.display(context, 34)),
                      subtitle: Text(context.l10n.manageAccount),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: openAccount,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 21),
          ProfileSectionLabel(context.l10n.nutrition, atTable: true),
          _CategoryCard(rows: [
            row(
              icon: Icons.track_changes_outlined,
              ink: colors.kcalColor,
              title: context.l10n.dailyGoals,
              subtitle: context.l10n.caloriesMacroTargets,
              onTap: () => context.push('/profile/goals'),
            ),
            row(
              icon: Icons.restaurant_menu,
              ink: colors.fatColor,
              title: context.l10n.suggestions,
              subtitle: context.l10n.mealIdeasMealCompletion,
              onTap: () => showProfileDrawer(
                context,
                title: context.l10n.suggestions,
                atTable: true,
                builder: (_) => const _Suggestions(),
              ),
              isLast: true,
            ),
          ]),
          const SizedBox(height: 21),
          ProfileSectionLabel(context.l10n.progress, atTable: true),
          _CategoryCard(rows: [
            row(
              icon: Icons.bar_chart_outlined,
              ink: colors.kcalColor,
              title: context.l10n.weeklyReports,
              subtitle: context.l10n.insightsHistoryFromPastWeeks,
              onTap: () => context.push('/profile/weekly-reports'),
            ),
            row(
              icon: Icons.monitor_weight_outlined,
              ink: colors.proteinColor,
              title: context.l10n.bodyStats,
              subtitle: context.l10n.measurementsActivity,
              onTap: () => context.push('/profile/stats'),
            ),
            row(
              icon: Icons.emoji_events_outlined,
              ink: colors.fatColor,
              title: context.l10n.achievements,
              subtitle: earnedBadges > 0
                  ? context.l10n.unlockedBadgeCount(earnedBadges)
                  : context.l10n.badgesMilestones,
              onTap: () => context.push('/badges'),
              isLast: true,
            ),
          ]),
          const SizedBox(height: 21),
          ProfileSectionLabel(context.l10n.preferences, atTable: true),
          _CategoryCard(rows: [
            row(
              icon: Icons.explore_outlined,
              ink: colors.kcalColor,
              title: context.l10n.tour,
              subtitle: context.l10n.tourAbout,
              onTap: () => showGuidedTour(context),
            ),
            row(
              icon: Icons.palette_outlined,
              ink: colors.carbsColor,
              title: context.l10n.appearance,
              subtitle: context.l10n.theme,
              onTap: () => showProfilePreference(
                context,
                atTable: true,
                appearance: true,
              ),
            ),
            row(
              icon: Icons.language,
              ink: colors.kcalColor,
              title: context.l10n.language,
              subtitle:
                  settings.language == 'fr' ? 'Français' : context.l10n.english,
              onTap: () => showProfilePreference(
                context,
                atTable: true,
                appearance: false,
              ),
            ),
            row(
              icon: Icons.link_rounded,
              ink: colors.proteinColor,
              title: context.l10n.aiConnections2,
              subtitle: context.l10n.manageReadOnlyAccessToYourJournal,
              onTap: () => showAgentConnectionsSheet(context, atTable: true),
              isLast: true,
            ),
          ]),
          const SizedBox(height: 21),
          if (supportsAppUpdates) ...[
            const ProfileSectionLabel('À Table', atTable: true),
            _CategoryCard(rows: [
              UpdateTile(french: settings.language == 'fr'),
              const Divider(height: 1),
              row(
                icon: Icons.new_releases_outlined,
                ink: colors.fatColor,
                title: settings.language == 'fr' ? 'Nouveautés' : 'What’s New',
                subtitle: context.l10n.releaseNotesForYourInstalledBuild,
                onTap: () => showInstalledReleaseNotes(
                  context,
                  french: settings.language == 'fr',
                  atTable: true,
                ),
                isLast: true,
              ),
            ]),
            const SizedBox(height: 20),
          ],
          _buildFooter(context, french: settings.language == 'fr'),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context, {required bool french}) {
    return FutureBuilder<Installed?>(
      future: supportsAppUpdates ? _installedBuild : null,
      builder: (context, snapshot) {
        final build = snapshot.data;
        final buildLabel = french ? context.l10n.version : 'Build';
        return Text(
          [
            '$appName · ${context.l10n.foodMacroJournal}',
            if (build != null) '${build.version} · $buildLabel ${build.code}',
          ].join('\n'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColorScheme.of(context).textMuted,
              ),
        );
      },
    );
  }

  Widget _initialsWidget(String initial) => Center(
        child: Text(
          initial,
          style: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w700,
            color: AppColors.protein,
          ),
        ),
      );

  Future<void> _confirmSignOut(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n.signOut3),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              context.l10n.signOut2,
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await signOutAndClearData(ref);
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.couldNotSignOutPleaseTryAgain)),
          );
        }
      }
    }
  }
}

// ── Bottom sheet option row ────────────────────────────────────────────────────

class _SheetOption extends StatelessWidget {
  const _SheetOption({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColorScheme.of(context).textPrimary;
    return ListTile(
      leading: Icon(icon, color: c),
      title:
          Text(label, style: TextStyle(color: c, fontWeight: FontWeight.w500)),
      onTap: onTap,
    );
  }
}

// ── Category card container ────────────────────────────────────────────────────

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.rows});
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: cs.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.border),
      ),
      child: Column(children: rows),
    );
  }
}

// ── Avatar crop / zoom screen ─────────────────────────────────────────────────

class _AvatarCropScreen extends StatefulWidget {
  const _AvatarCropScreen({required this.imageFile});
  final XFile imageFile;

  @override
  State<_AvatarCropScreen> createState() => _AvatarCropScreenState();
}

class _AvatarCropScreenState extends State<_AvatarCropScreen> {
  static const double _cropDiameter = 280.0;

  ui.Image? _image;
  double _scale = 1.0;
  double _minScale = 1.0;
  Offset _offset = Offset.zero;

  // Gesture tracking
  double _gestureStartScale = 1.0;
  Offset _gestureStartOffset = Offset.zero;
  Offset _gestureStartFocal = Offset.zero;

  final _cropKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    final bytes = await widget.imageFile.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final img = frame.image;

    // Scale to fill the crop circle (cover fit)
    final minS = math.max(
      _cropDiameter / img.width,
      _cropDiameter / img.height,
    );

    if (mounted) {
      setState(() {
        _image = img;
        _scale = minS;
        _minScale = minS;
        _offset = Offset.zero;
      });
    }
  }

  void _onScaleStart(ScaleStartDetails d) {
    _gestureStartScale = _scale;
    _gestureStartOffset = _offset;
    _gestureStartFocal = d.focalPoint;
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    final newScale =
        (_gestureStartScale * d.scale).clamp(_minScale, _minScale * 6);
    final translation = d.focalPoint - _gestureStartFocal;
    setState(() {
      _scale = newScale;
      _offset = _clampOffset(_gestureStartOffset + translation, newScale);
    });
  }

  Offset _clampOffset(Offset o, double scale) {
    if (_image == null) return Offset.zero;
    final maxDx = math.max(0.0, (_image!.width * scale - _cropDiameter) / 2);
    final maxDy = math.max(0.0, (_image!.height * scale - _cropDiameter) / 2);
    return Offset(
      o.dx.clamp(-maxDx, maxDx),
      o.dy.clamp(-maxDy, maxDy),
    );
  }

  Future<void> _confirm() async {
    final boundary =
        _cropKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    // Render at 2× for a 560×560 PNG
    final img = await boundary.toImage(pixelRatio: 2.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (!mounted) return;
    Navigator.pop(context, data?.buffer.asUint8List());
  }

  @override
  Widget build(BuildContext context) {
    const r = _cropDiameter / 2;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── Crop area (captured by RepaintBoundary) ─────────────────────
          Center(
            child: RepaintBoundary(
              key: _cropKey,
              child: SizedBox(
                width: _cropDiameter,
                height: _cropDiameter,
                child: ClipRect(
                  child: CustomPaint(
                    painter: _CropImagePainter(
                      image: _image,
                      offset: _offset,
                      scale: _scale,
                      cropSize: _cropDiameter,
                    ),
                    size: const Size(_cropDiameter, _cropDiameter),
                  ),
                ),
              ),
            ),
          ),

          // ── Dark scrim with circular window ─────────────────────────────
          IgnorePointer(
            child: CustomPaint(
              painter: _CropScrimPainter(cropRadius: r),
            ),
          ),

          // ── Circle border ────────────────────────────────────────────────
          IgnorePointer(
            child: Center(
              child: Container(
                width: _cropDiameter,
                height: _cropDiameter,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
          ),

          // ── Full-screen gesture layer (below buttons) ────────────────────
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            child: const SizedBox.expand(),
          ),

          // ── Cancel (top-left) ────────────────────────────────────────────
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  context.l10n.cancel,
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ),
          ),

          // ── Bottom hint + Use Photo button ────────────────────────────────
          if (_image != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 36),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.l10n.pinchToZoomDragToReposition,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: 200,
                        child: ElevatedButton(
                          onPressed: _confirm,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: Text(context.l10n.usePhoto),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}

class _CropImagePainter extends CustomPainter {
  const _CropImagePainter({
    required this.image,
    required this.offset,
    required this.scale,
    required this.cropSize,
  });

  final ui.Image? image;
  final Offset offset;
  final double scale;
  final double cropSize;

  @override
  void paint(Canvas canvas, Size size) {
    if (image == null) return;
    final imgW = image!.width * scale;
    final imgH = image!.height * scale;
    final dx = (cropSize - imgW) / 2 + offset.dx;
    final dy = (cropSize - imgH) / 2 + offset.dy;
    canvas.drawImageRect(
      image!,
      Rect.fromLTWH(0, 0, image!.width.toDouble(), image!.height.toDouble()),
      Rect.fromLTWH(dx, dy, imgW, imgH),
      Paint(),
    );
  }

  @override
  bool shouldRepaint(_CropImagePainter old) =>
      old.image != image || old.offset != offset || old.scale != scale;
}

class _CropScrimPainter extends CustomPainter {
  const _CropScrimPainter({required this.cropRadius});
  final double cropRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addOval(Rect.fromCircle(center: center, radius: cropRadius))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      path,
      Paint()..color = Colors.black.withValues(alpha: 0.6),
    );
  }

  @override
  bool shouldRepaint(_CropScrimPainter old) => old.cropRadius != cropRadius;
}

// ── Single nav row ─────────────────────────────────────────────────────────────

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isLast = false,
    this.atTable = false,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isLast;
  final bool atTable;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.vertical(
            bottom: isLast ? const Radius.circular(16) : Radius.zero,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
                horizontal: atTable ? 13 : 16, vertical: atTable ? 10 : 14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: iconColor, size: 21),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: atTable
                            ? AtTable.display(context, 27)
                            : TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColorScheme.of(context).textPrimary,
                              ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColorScheme.of(context).textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColorScheme.of(context).textMuted,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
        if (!isLast) const Divider(height: 1, indent: 72),
      ],
    );
  }
}

class _Suggestions extends ConsumerWidget {
  const _Suggestions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final editor = ref.read(settingsProvider.notifier);
    final hidden = {...settings.blockedCombos, ...settings.reducedCombos};
    final names = hidden.isEmpty
        ? <String, String>{}
        : {
            for (final food in ref.watch(foodListProvider))
              food.id: foodDisplayName(context, food),
          };
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.l10n.personalizedMealIdeas),
          subtitle: Text(
            context.l10n.useYourJournalAndDailyGoalsOnTodayTurn,
          ),
          value: settings.mealIdeas,
          onChanged: (v) => editor.setSuggestions(ideas: v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.l10n.mealCompletion),
          subtitle: Text(
            context.l10n.suggestAFoodToRoundOutAMealWhile,
          ),
          value: settings.mealCompletion,
          onChanged: (v) => editor.setSuggestions(completion: v),
        ),
        Text(
          context.l10n.suggestionsUse14OrMoreLoggedDaysInThe,
        ),
        if (hidden.isNotEmpty) ...[
          const Divider(height: 32),
          Text(context.l10n.yourFeedback, style: AtTable.display(context, 26)),
          for (final key in hidden)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                key
                    .split('::')
                    .last
                    .split('|')
                    .map((id) => names[id] ?? context.l10n.unavailableFood)
                    .join(', '),
              ),
              subtitle: Text(
                context.l10n.valueValue2(
                    (localizedMeal(context, key.split("::").first)).toString(),
                    (settings.blockedCombos.contains(key)
                            ? context.l10n.hidden
                            : context.l10n.lessOften)
                        .toString()),
              ),
              trailing: TextButton(
                onPressed: () => editor.restoreCombo(key),
                child: Text(context.l10n.restore),
              ),
            ),
        ],
      ],
    );
  }
}

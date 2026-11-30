import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math' as math;
import '../services/app_database.dart';
import '../services/workout_reminder_service.dart';
import '../utils/theme_provider.dart';
import '../utils/app_colors.dart';
import '../utils/fitness_goal_utils.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  AnimationController? _rotateController;
  Map<String, dynamic>? _userData;
  String? _avatarUrl;
  bool _isLoading = true;
  bool _isAvatarUploading = false;
  final ImagePicker _imagePicker = ImagePicker();

  final List<Color> avatarColors = [
    const Color(0xFFFF6B6B),
    const Color(0xFF4ECDC4),
    const Color(0xFFFFE66D),
    const Color(0xFF95E1D3),
    const Color(0xFFF38181),
    const Color(0xFFAA96DA),
    const Color(0xFFFCBF49),
    const Color(0xFF06FFA5),
  ];

  @override
  void initState() {
    super.initState();
    _rotateController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();

    _loadUserData();
  }

  @override
  void dispose() {
    _rotateController?.dispose();
    super.dispose();
  }

  String _getInitials(String name) {
    final names = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty);
    if (names.isEmpty) return 'U';
    final parts = names.toList();
    return parts.length == 1
        ? parts.first
              .substring(0, math.min(2, parts.first.length))
              .toUpperCase()
        : '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  Color _getAvatarColor(String name) {
    final index = name.isEmpty ? 0 : name.codeUnitAt(0) % avatarColors.length;
    return avatarColors[index];
  }

  Widget _buildAvatarInitials(String initials) {
    return Text(
      initials,
      style: const TextStyle(
        fontSize: 40,
        fontWeight: FontWeight.w900,
        color: Colors.white,
        letterSpacing: -1,
      ),
    );
  }

  Future<void> _pickAvatar() async {
    final user = AppDatabase.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to change your profile photo.')),
      );
      return;
    }

    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1024,
      );
      if (image == null || !mounted) return;

      final extension = image.name.split('.').last.toLowerCase();
      const contentTypes = {
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp',
      };
      final contentType = contentTypes[extension];
      if (contentType == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose a JPG, PNG, or WebP image.')),
        );
        return;
      }

      setState(() => _isAvatarUploading = true);
      final path = await AppDatabase.uploadProfileAvatar(
        userId: user.id,
        bytes: await image.readAsBytes(),
        extension: extension,
        contentType: contentType,
      );
      final avatarUrl = await AppDatabase.createAvatarSignedUrl(path);
      if (!mounted) return;
      setState(() {
        _avatarUrl = avatarUrl;
        _userData = {...?_userData, 'avatarPath': path};
        _isAvatarUploading = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile photo updated.')));
    } catch (error) {
      if (!mounted) return;
      setState(() => _isAvatarUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update profile photo: $error')),
      );
    }
  }

  Future<void> _loadUserData() async {
    try {
      final user = AppDatabase.currentUser;
      if (user != null) {
        final data = await AppDatabase.loadProfile(user.id);
        if (data != null) {
          final avatarPath = data['avatarPath'] as String?;
          final avatarUrl = avatarPath == null
              ? null
              : await AppDatabase.createAvatarSignedUrl(avatarPath);
          if (!mounted) return;
          setState(() {
            _userData = data;
            _avatarUrl = avatarUrl;
            _isLoading = false;
          });
        } else {
          await AppDatabase.ensureProfile(user);
          final profile = await AppDatabase.loadProfile(user.id);
          if (!mounted) return;
          setState(() {
            _userData =
                profile ??
                {
                  'name': 'User',
                  'username': AppDatabase.defaultUsername(user.id),
                  'fitnessGoal': 'maintain',
                };
            _avatarUrl = null;
            _isLoading = false;
          });
        }
      } else if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load your profile: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AppDatabase.currentUser;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.background(context),
        body: Center(
          child: CircularProgressIndicator(
            color: AppColors.primaryText(context),
          ),
        ),
      );
    }

    final userName =
        (_userData?['name'] ?? user?.userMetadata?['name'] ?? 'User')
            .toString()
            .trim();
    final username =
        (_userData?['username'] ??
                (user == null ? 'user' : AppDatabase.defaultUsername(user.id)))
            .toString();
    final userInitials = _getInitials(userName);
    final avatarColor = _getAvatarColor(userName);

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: Stack(
        children: [
          // Animated background decoration
          if (_rotateController != null)
            Positioned(
              top: -100,
              right: -100,
              child: AnimatedBuilder(
                animation: _rotateController!,
                builder: (context, child) {
                  return Transform.rotate(
                    angle: _rotateController!.value * 2 * math.pi,
                    child: Container(
                      width: 300,
                      height: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            AppColors.primaryText(
                              context,
                            ).withValues(alpha: 0.03),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

          SafeArea(
            child: RefreshIndicator(
              onRefresh: _loadUserData,
              color: AppColors.primaryText(context),
              backgroundColor: AppColors.cardBackground(context),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  children: [
                    // Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Profile',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primaryText(context),
                            letterSpacing: -1,
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            _showNotificationSettings(context);
                          },
                          icon: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.cardBackground(context),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.cardBorder(context),
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              Icons.notifications_outlined,
                              color: AppColors.secondaryText(context),
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 40),

                    // Profile Picture
                    TweenAnimationBuilder(
                      tween: Tween<double>(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.elasticOut,
                      builder: (context, double value, child) {
                        return Transform.scale(
                          scale: value,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  avatarColor.withValues(alpha: 0.8),
                                  avatarColor,
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: avatarColor.withValues(alpha: 0.4),
                                  blurRadius: 30,
                                  spreadRadius: 5,
                                ),
                              ],
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.background(context),
                              ),
                              child: GestureDetector(
                                onTap: _isAvatarUploading ? null : _pickAvatar,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    CircleAvatar(
                                      radius: 60,
                                      backgroundColor: avatarColor,
                                      child: _avatarUrl == null
                                          ? _buildAvatarInitials(userInitials)
                                          : ClipOval(
                                              child: Image.network(
                                                _avatarUrl!,
                                                width: 120,
                                                height: 120,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, _, _) =>
                                                    _buildAvatarInitials(
                                                      userInitials,
                                                    ),
                                              ),
                                            ),
                                    ),
                                    Positioned(
                                      right: 0,
                                      bottom: 0,
                                      child: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: AppColors.green,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: AppColors.background(
                                              context,
                                            ),
                                            width: 2,
                                          ),
                                        ),
                                        child: _isAvatarUploading
                                            ? const SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Colors.white,
                                                    ),
                                              )
                                            : const Icon(
                                                Icons.camera_alt_rounded,
                                                size: 16,
                                                color: Colors.white,
                                              ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 24),

                    // Name
                    Text(
                      userName,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primaryText(context),
                        letterSpacing: -0.5,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      '@$username',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.secondaryText(context),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Email
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.cardBackground(context),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.cardBorder(context),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.email_outlined,
                            color: AppColors.tertiaryText(context),
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            user?.email ?? 'email@example.com',
                            style: TextStyle(
                              fontSize: 14,
                              color: AppColors.secondaryText(context),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 40),

                    // Menu Items
                    _buildPremiumMenuItem(
                      context,
                      icon: Icons.track_changes_rounded,
                      text: 'Fitness Goal',
                      subtitle: fitnessGoalDetails(
                        _userData?['fitnessGoal'],
                        (_userData?['weeklyWorkoutGoal'] as num?)?.toInt() ?? 3,
                      ),
                      onTap: () {
                        _showSetGoalsDialog(context);
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildPremiumMenuItem(
                      context,
                      icon: Icons.edit_rounded,
                      text: 'Edit Profile',
                      subtitle: 'Update your personal information',
                      onTap: () {
                        _showEditProfileDialog(context);
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildPremiumMenuItem(
                      context,
                      icon: Icons.bar_chart_rounded,
                      text: 'Statistics',
                      subtitle: 'View your progress and history',
                      onTap: () {
                        _showStatistics(context);
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildPremiumMenuItem(
                      context,
                      icon: Icons.emoji_events_rounded,
                      text: 'Achievements',
                      subtitle: 'View your workout milestones',
                      onTap: () => _showAchievements(context),
                    ),
                    const SizedBox(height: 12),

                    // Theme Toggle - FITUR BARU!
                    _buildThemeToggle(context),

                    const SizedBox(height: 12),
                    _buildPremiumMenuItem(
                      context,
                      icon: Icons.lock_outline_rounded,
                      text: 'Privacy & Security',
                      subtitle: 'Control your privacy settings',
                      onTap: () {
                        _showPrivacySettings(context);
                      },
                    ),

                    const SizedBox(height: 40),

                    // Logout Button
                    Container(
                      width: double.infinity,
                      height: 60,
                      decoration: BoxDecoration(
                        color: AppColors.cardBackground(context),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.red.withValues(alpha: 0.3),
                          width: 1.5,
                        ),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            _showLogoutDialog(context);
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: Center(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.logout_rounded,
                                  color: Colors.red[400],
                                  size: 22,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  'Logout',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red[400],
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // App Version
                    Text(
                      'Version 1.0.0',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.tertiaryText(context),
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumMenuItem(
    BuildContext context, {
    required IconData icon,
    required String text,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder(context), width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.inputBackground(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.cardBorder(context),
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    icon,
                    color: AppColors.primaryText(context),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        text,
                        style: TextStyle(
                          color: AppColors.primaryText(context),
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: AppColors.tertiaryText(context),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: AppColors.tertiaryText(context),
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // THEME TOGGLE - FITUR BARU!
  Widget _buildThemeToggle(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        return Container(
          decoration: BoxDecoration(
            color: AppColors.cardBackground(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.cardBorder(context), width: 1),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                themeProvider.toggleTheme();
              },
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.inputBackground(context),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.cardBorder(context),
                          width: 1,
                        ),
                      ),
                      child: Icon(
                        themeProvider.isDarkMode
                            ? Icons.dark_mode_rounded
                            : Icons.light_mode_rounded,
                        color: themeProvider.isDarkMode
                            ? Colors.white
                            : Colors.amber,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            themeProvider.isDarkMode
                                ? 'Dark Mode'
                                : 'Light Mode',
                            style: TextStyle(
                              color: AppColors.primaryText(context),
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap to switch theme',
                            style: TextStyle(
                              color: AppColors.tertiaryText(context),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 50,
                      height: 28,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: themeProvider.isDarkMode
                            ? AppColors.green
                            : Colors.amber,
                      ),
                      child: Stack(
                        children: [
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                            left: themeProvider.isDarkMode ? 24 : 2,
                            top: 2,
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.2),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // Dialogs dengan theme support
  void _showEditProfileDialog(BuildContext context) {
    final nameController = TextEditingController(
      text: _userData?['name']?.toString() ?? '',
    );
    final user = AppDatabase.currentUser;
    final usernameController = TextEditingController(
      text:
          _userData?['username']?.toString() ??
          (user == null ? '' : AppDatabase.defaultUsername(user.id)),
    );
    var saving = false;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: AppColors.cardBackground(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: AppColors.cardBorder(context), width: 1),
          ),
          title: Text(
            'Edit Profile',
            style: TextStyle(
              color: AppColors.primaryText(context),
              fontWeight: FontWeight.w900,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                textCapitalization: TextCapitalization.words,
                style: TextStyle(color: AppColors.primaryText(context)),
                decoration: InputDecoration(
                  labelText: 'Display name',
                  labelStyle: TextStyle(
                    color: AppColors.secondaryText(context),
                  ),
                  filled: true,
                  fillColor: AppColors.inputBackground(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: usernameController,
                textCapitalization: TextCapitalization.none,
                autocorrect: false,
                style: TextStyle(color: AppColors.primaryText(context)),
                decoration: InputDecoration(
                  labelText: 'Username',
                  prefixText: '@',
                  helperText: '3–30 letters, numbers, dots, or underscores',
                  labelStyle: TextStyle(
                    color: AppColors.secondaryText(context),
                  ),
                  helperStyle: TextStyle(
                    color: AppColors.tertiaryText(context),
                  ),
                  filled: true,
                  fillColor: AppColors.inputBackground(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: AppColors.secondaryText(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final currentUser = AppDatabase.currentUser;
                      final name = nameController.text.trim();
                      final username = usernameController.text
                          .trim()
                          .toLowerCase();
                      if (currentUser == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Sign in to edit your profile.'),
                          ),
                        );
                        return;
                      }
                      if (name.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Display name cannot be empty.'),
                          ),
                        );
                        return;
                      }
                      if (!RegExp(r'^[a-z0-9._]{3,30}$').hasMatch(username)) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Username must be 3–30 characters using letters, numbers, dots, or underscores.',
                            ),
                          ),
                        );
                        return;
                      }

                      setDialogState(() => saving = true);
                      try {
                        await AppDatabase.updateProfile(currentUser.id, {
                          'name': name,
                          'username': username,
                        });
                        await _loadUserData();
                        if (!dialogContext.mounted) return;
                        Navigator.pop(dialogContext);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Profile updated successfully.'),
                          ),
                        );
                      } catch (error) {
                        if (!dialogContext.mounted) return;
                        setDialogState(() => saving = false);
                        final message =
                            error is PostgrestException && error.code == '23505'
                            ? 'That username is already taken.'
                            : 'Could not update profile: $error';
                        ScaffoldMessenger.of(
                          dialogContext,
                        ).showSnackBar(SnackBar(content: Text(message)));
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.isDark(context)
                    ? Colors.white
                    : Colors.black,
                foregroundColor: AppColors.isDark(context)
                    ? Colors.black
                    : Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(
                      'Save',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      nameController.dispose();
      usernameController.dispose();
    });
  }

  void _showSetGoalsDialog(BuildContext context) {
    var selectedGoal = _userData?['fitnessGoal'] as String? ?? 'maintain';
    var weeklyWorkoutGoal =
        (_userData?['weeklyWorkoutGoal'] as num?)?.toInt() ?? 3;
    var saving = false;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: AppColors.cardBackground(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: AppColors.cardBorder(context), width: 1),
          ),
          title: Text(
            'Fitness Goal',
            style: TextStyle(
              color: AppColors.primaryText(context),
              fontWeight: FontWeight.w900,
            ),
          ),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'What are you working toward?',
                    style: TextStyle(
                      color: AppColors.secondaryText(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selectedGoal,
                    decoration: InputDecoration(
                      labelText: 'Main goal',
                      filled: true,
                      fillColor: AppColors.inputBackground(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'cut',
                        child: Text('Cut - lose body fat'),
                      ),
                      DropdownMenuItem(
                        value: 'bulk',
                        child: Text('Bulk - build muscle'),
                      ),
                      DropdownMenuItem(
                        value: 'maintain',
                        child: Text('Maintain - stay consistent'),
                      ),
                    ],
                    onChanged: saving
                        ? null
                        : (goal) {
                            if (goal != null) {
                              setDialogState(() => selectedGoal = goal);
                            }
                          },
                  ),
                  const SizedBox(height: 18),
                  DropdownButtonFormField<int>(
                    initialValue: weeklyWorkoutGoal,
                    decoration: InputDecoration(
                      labelText: 'Workout days per week',
                      filled: true,
                      fillColor: AppColors.inputBackground(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: [
                      for (var days = 1; days <= 7; days++)
                        DropdownMenuItem(
                          value: days,
                          child: Text('$days days per week'),
                        ),
                    ],
                    onChanged: saving
                        ? null
                        : (days) {
                            if (days != null) {
                              setDialogState(() => weeklyWorkoutGoal = days);
                            }
                          },
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.green.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.green.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.lightbulb_outline_rounded,
                          color: AppColors.green,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            fitnessGoalDescription(selectedGoal),
                            style: TextStyle(
                              color: AppColors.primaryText(context),
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'General training guidance only; adjust for your health and experience.',
                    style: TextStyle(
                      color: AppColors.tertiaryText(context),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: AppColors.secondaryText(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final user = AppDatabase.currentUser;
                      if (user == null) {
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          const SnackBar(
                            content: Text('Sign in to update your goal.'),
                          ),
                        );
                        return;
                      }

                      setDialogState(() => saving = true);
                      try {
                        await AppDatabase.updateProfile(user.id, {
                          'fitness_goal': selectedGoal,
                          'weekly_workout_goal': weeklyWorkoutGoal,
                        });
                        await _loadUserData();
                        if (!dialogContext.mounted) return;
                        Navigator.pop(dialogContext);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Fitness goal updated.'),
                          ),
                        );
                      } catch (error) {
                        if (!dialogContext.mounted) return;
                        setDialogState(() => saving = false);
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          SnackBar(
                            content: Text('Could not update goal: $error'),
                          ),
                        );
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.isDark(context)
                    ? Colors.white
                    : Colors.black,
                foregroundColor: AppColors.isDark(context)
                    ? Colors.black
                    : Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(
                      'Save',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _showStatistics(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBackground(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Statistics',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: AppColors.primaryText(context),
              ),
            ),
            const SizedBox(height: 24),
            _buildStatRow(
              context,
              'Total Push Ups',
              '${_userData?['totalPushUps'] ?? 0}',
            ),
            _buildStatRow(
              context,
              'Fitness Goal',
              fitnessGoalLabel(_userData?['fitnessGoal']),
            ),
            _buildStatRow(
              context,
              'Workouts per Week',
              '${(_userData?['weeklyWorkoutGoal'] as num?)?.toInt() ?? 3}',
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  void _showAchievements(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBackground(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.72,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: _buildAchievementsSection(sheetContext),
          ),
        ),
      ),
    );
  }

  Widget _buildStatRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 16,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: AppColors.primaryText(context),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showNotificationSettings(BuildContext context) async {
    final preferences = await SharedPreferences.getInstance();
    final defaultReminderTime = TimeOfDay.fromDateTime(
      DateTime.now().add(const Duration(minutes: 6)),
    );
    var isEnabled = preferences.getBool('workoutReminderEnabled') ?? false;
    var hour =
        preferences.getInt('workoutReminderHour') ?? defaultReminderTime.hour;
    var minute =
        preferences.getInt('workoutReminderMinute') ??
        defaultReminderTime.minute;
    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: AppColors.cardBackground(context),
          title: Text(
            'Notification Settings',
            style: TextStyle(color: AppColors.primaryText(context)),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Workout reminder'),
                subtitle: Text(
                  'Daily at ${TimeOfDay(hour: hour, minute: minute).format(context)}',
                ),
                value: isEnabled,
                onChanged: (enabled) async {
                  try {
                    if (enabled) {
                      final permissionGranted = await WorkoutReminderService
                          .instance
                          .requestPermission();
                      if (!permissionGranted) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Allow notifications to turn on workout reminders.',
                              ),
                            ),
                          );
                        }
                        return;
                      }
                      await WorkoutReminderService.instance
                          .scheduleDailyReminder(hour: hour, minute: minute);
                    } else {
                      await WorkoutReminderService.instance
                          .cancelDailyReminder();
                    }
                    await preferences.setInt('workoutReminderHour', hour);
                    await preferences.setInt('workoutReminderMinute', minute);
                    await preferences.setBool(
                      'workoutReminderEnabled',
                      enabled,
                    );
                    if (!dialogContext.mounted) return;
                    setDialogState(() => isEnabled = enabled);
                  } catch (error) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Could not update workout reminder: $error',
                        ),
                      ),
                    );
                  }
                },
              ),
              TextButton.icon(
                onPressed: () async {
                  final selectedTime = await showTimePicker(
                    context: dialogContext,
                    initialTime: TimeOfDay(hour: hour, minute: minute),
                  );
                  if (selectedTime == null) return;

                  try {
                    if (isEnabled) {
                      await WorkoutReminderService.instance
                          .scheduleDailyReminder(
                            hour: selectedTime.hour,
                            minute: selectedTime.minute,
                          );
                    }
                    await preferences.setInt(
                      'workoutReminderHour',
                      selectedTime.hour,
                    );
                    await preferences.setInt(
                      'workoutReminderMinute',
                      selectedTime.minute,
                    );
                    if (!dialogContext.mounted) return;
                    setDialogState(() {
                      hour = selectedTime.hour;
                      minute = selectedTime.minute;
                    });
                  } catch (error) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Could not update reminder time: $error'),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.schedule),
                label: const Text('Change reminder time'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  void _showPrivacySettings(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Privacy settings coming soon!')),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardBackground(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: AppColors.cardBorder(context), width: 1),
        ),
        title: Text(
          'Logout',
          style: TextStyle(
            color: AppColors.primaryText(context),
            fontWeight: FontWeight.w900,
          ),
        ),
        content: Text(
          'Are you sure you want to logout?',
          style: TextStyle(
            color: AppColors.secondaryText(context),
            fontSize: 15,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: AppColors.secondaryText(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Supabase.instance.client.auth.signOut();
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red[400],
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Logout',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAchievementsSection(BuildContext context) {
    final totalPushUps = _userData?['totalPushUps'] ?? 0;

    final achievements = [
      {
        'icon': '🎯',
        'title': 'First Step',
        'description': 'Complete your first push-up',
        'requirement': 1,
        'unlocked': totalPushUps >= 1,
      },
      {
        'icon': '💪',
        'title': 'Getting Started',
        'description': 'Complete 50 push-ups',
        'requirement': 50,
        'unlocked': totalPushUps >= 50,
      },
      {
        'icon': '🔥',
        'title': 'On Fire',
        'description': 'Complete 100 push-ups',
        'requirement': 100,
        'unlocked': totalPushUps >= 100,
      },
      {
        'icon': '⭐',
        'title': 'Century Club',
        'description': 'Complete 500 push-ups',
        'requirement': 500,
        'unlocked': totalPushUps >= 500,
      },
      {
        'icon': '🏆',
        'title': 'Push-Up Champion',
        'description': 'Complete 1000 push-ups',
        'requirement': 1000,
        'unlocked': totalPushUps >= 1000,
      },
      {
        'icon': '👑',
        'title': 'Push-Up King',
        'description': 'Complete 5000 push-ups',
        'requirement': 5000,
        'unlocked': totalPushUps >= 5000,
      },
    ];

    final unlockedCount = achievements
        .where((a) => a['unlocked'] as bool)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Achievements',
              style: TextStyle(
                color: AppColors.primaryText(context),
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFD700), Color(0xFFFFA000)],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$unlockedCount/${achievements.length}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.85,
          ),
          itemCount: achievements.length,
          itemBuilder: (context, index) {
            final achievement = achievements[index];
            final unlocked = achievement['unlocked'] as bool;

            return GestureDetector(
              onTap: () {
                _showAchievementDetail(context, achievement);
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: unlocked
                      ? const Color(0xFFFFD700).withValues(alpha: 0.1)
                      : AppColors.cardBackground(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: unlocked
                        ? const Color(0xFFFFD700)
                        : AppColors.cardBorder(context),
                    width: unlocked ? 2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      achievement['icon'] as String,
                      style: TextStyle(
                        fontSize: 32,
                        color: unlocked ? null : Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      achievement['title'] as String,
                      style: TextStyle(
                        color: unlocked
                            ? AppColors.primaryText(context)
                            : AppColors.secondaryText(context),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (!unlocked) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${achievement['requirement']} needed',
                        style: TextStyle(
                          color: AppColors.tertiaryText(context),
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  void _showAchievementDetail(
    BuildContext context,
    Map<String, dynamic> achievement,
  ) {
    final unlocked = achievement['unlocked'] as bool;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardBackground(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        content: Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: unlocked
                  ? const Color(0xFFFFD700)
                  : AppColors.cardBorder(context),
              width: unlocked ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: unlocked
                      ? const LinearGradient(
                          colors: [Color(0xFFFFD700), Color(0xFFFFA000)],
                        )
                      : null,
                  color: unlocked ? null : AppColors.inputBackground(context),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  achievement['icon'] as String,
                  style: const TextStyle(fontSize: 48),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                achievement['title'] as String,
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                achievement['description'] as String,
                style: TextStyle(
                  color: AppColors.secondaryText(context),
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: unlocked
                      ? const Color(0xFFFFD700).withValues(alpha: 0.2)
                      : AppColors.inputBackground(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  unlocked
                      ? '✅ Unlocked!'
                      : 'Requirement: ${achievement['requirement']} push-ups',
                  style: TextStyle(
                    color: unlocked
                        ? const Color(0xFFFFD700)
                        : AppColors.secondaryText(context),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: TextStyle(
                color: AppColors.secondaryText(context),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

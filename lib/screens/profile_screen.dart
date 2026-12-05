import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math' as math;
import '../services/app_database.dart';
import '../services/workout_reminder_service.dart';
import '../services/notification_inbox.dart';
import '../utils/theme_provider.dart';
import '../utils/app_colors.dart';
import '../utils/motion.dart';
import '../utils/fitness_goal_utils.dart';
import '../utils/skeleton.dart';
import 'workout_plan_screen.dart';
import 'notifications_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.inbox});

  final NotificationInbox? inbox;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  AnimationController? _rotateController;
  Map<String, dynamic>? _userData;
  bool _isLoading = true;
  String? _avatarUrl;
  int _weeklyWorkouts = 0;
  int _weeklyReps = 0;
  bool _reminderEnabled = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 19, minute: 0);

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
    _loadReminderSettings();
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

  Future<void> _loadUserData({bool showLoading = false}) async {
    if (showLoading) setState(() => _isLoading = true);

    try {
      final user = AppDatabase.currentUser;
      if (user != null) {
        final data = await AppDatabase.loadProfile(user.id);
        if (data != null) {
          final sessions = await AppDatabase.loadSessions(user.id);
          final weekStart = DateTime.now().subtract(
            Duration(days: DateTime.now().weekday - 1),
          );
          final weekly = sessions.where((session) {
            final timestamp = DateTime.tryParse('${session['timestamp']}');
            return timestamp != null &&
                timestamp.isAfter(
                  DateTime(weekStart.year, weekStart.month, weekStart.day),
                );
          });
          final avatarPath = data['avatarPath']?.toString();
          final avatarUrl = avatarPath == null
              ? null
              : await AppDatabase.createAvatarSignedUrl(avatarPath);
          if (!mounted) return;
          setState(() {
            _userData = data;
            _avatarUrl = avatarUrl;
            _weeklyWorkouts = weekly.length;
            _weeklyReps = weekly.fold<int>(
              0,
              (sum, session) => sum + (session['reps'] as num? ?? 0).toInt(),
            );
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

  Future<void> _loadReminderSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _reminderEnabled = prefs.getBool('workoutReminderEnabled') ?? false;
      _reminderTime = TimeOfDay(
        hour: prefs.getInt('workoutReminderHour') ?? 19,
        minute: prefs.getInt('workoutReminderMinute') ?? 0,
      );
    });
  }

  Future<void> _pickAvatar() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1200,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      final extension = image.name.split('.').last.toLowerCase();
      final contentType = switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => 'image/jpeg',
      };
      final user = AppDatabase.currentUser;
      if (user == null) return;
      final path = await AppDatabase.uploadProfileAvatar(
        userId: user.id,
        bytes: bytes,
        extension: extension,
        contentType: contentType,
      );
      final url = await AppDatabase.createAvatarSignedUrl(path);
      if (mounted) setState(() => _avatarUrl = url);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Foto profil gagal diperbarui: $error')),
        );
      }
    }
  }

  Future<void> _setReminder(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      if (enabled) {
        final granted = await WorkoutReminderService.instance
            .requestPermission();
        if (!granted) {
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Izin notifikasi belum diberikan.')),
            );
          return;
        }
        await WorkoutReminderService.instance.scheduleDailyReminder(
          hour: _reminderTime.hour,
          minute: _reminderTime.minute,
        );
      } else {
        await WorkoutReminderService.instance.cancelDailyReminder();
      }
      await prefs.setBool('workoutReminderEnabled', enabled);
      if (mounted) setState(() => _reminderEnabled = enabled);
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pengingat gagal diperbarui: $error')),
        );
    }
  }

  Future<void> _chooseReminderTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (time == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('workoutReminderHour', time.hour);
    await prefs.setInt('workoutReminderMinute', time.minute);
    if (_reminderEnabled) {
      await WorkoutReminderService.instance.scheduleDailyReminder(
        hour: time.hour,
        minute: time.minute,
      );
    }
    if (mounted) setState(() => _reminderTime = time);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: AnimatedSwitcher(
        duration: _duration(context, AppMotion.medium),
        switchInCurve: AppMotion.enter,
        switchOutCurve: AppMotion.exit,
        transitionBuilder: AppMotion.fadeThrough,
        layoutBuilder: AppMotion.topLayout,
        child: _isLoading
            ? _buildProfileSkeleton()
            : KeyedSubtree(
                key: const ValueKey('profile-content'),
                child: _buildProfileContent(context),
              ),
      ),
    );
  }

  Widget _buildProfileSkeleton() {
    return SafeArea(
      key: const ValueKey('profile-loading'),
      child: SkeletonLoading(
        label: 'Loading profile',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
          children: const [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SkeletonBlock(width: 108, height: 32),
                SkeletonBlock(width: 44, height: 44, radius: 14),
              ],
            ),
            SizedBox(height: 40),
            Center(child: SkeletonBlock(width: 112, height: 112, radius: 56)),
            SizedBox(height: 24),
            Center(child: SkeletonBlock(width: 148, height: 28)),
            SizedBox(height: 8),
            Center(child: SkeletonBlock(width: 168, height: 14)),
            SizedBox(height: 24),
            SkeletonStats(count: 3),
            SizedBox(height: 40),
            SkeletonRows(count: 3),
          ],
        ),
      ),
    );
  }

  Duration _duration(BuildContext context, Duration duration) =>
      AppMotion.reduced(context) ? Duration.zero : duration;

  /// Staggered entrance for a top-level section of the profile.
  Widget _section(int index, Widget child) =>
      FadeSlideIn(delay: AppMotion.staggerDelay(index), child: child);

  Widget _buildProfileContent(BuildContext context) {
    final user = AppDatabase.currentUser;
    final workoutPlan = user == null ? null : AppDatabase.workoutPlanFor(user);
    final userName =
        (_userData?['name'] ?? user?.userMetadata?['name'] ?? 'User')
            .toString()
            .trim();
    final userInitials = _getInitials(userName);
    final avatarColor = _getAvatarColor(userName);

    return Stack(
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
          child: RefreshIndicator.noSpinner(
            onRefresh: () => _loadUserData(showLoading: true),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  // Header
                  _section(
                    0,
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Profile',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            fontFamily: 'PushXBricolage',
                            color: AppColors.primaryText(context),
                            letterSpacing: -1,
                          ),
                        ),
                        if (widget.inbox case final inbox?)
                          NotificationBell(inbox: inbox),
                      ],
                    ),
                  ),

                  const SizedBox(height: 40),

                  // Profile Picture
                  TweenAnimationBuilder(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: _duration(
                      context,
                      const Duration(milliseconds: 800),
                    ),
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
                            child: Stack(
                              children: [
                                CircleAvatar(
                                  radius: 60,
                                  backgroundColor: avatarColor,
                                  backgroundImage: _avatarUrl == null
                                      ? null
                                      : NetworkImage(_avatarUrl!),
                                  child: _avatarUrl == null
                                      ? PopSwitcher(
                                          value: userInitials,
                                          child: Text(
                                            userInitials,
                                            style: const TextStyle(
                                              fontSize: 40,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                              letterSpacing: -1,
                                            ),
                                          ),
                                        )
                                      : null,
                                ),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Material(
                                    color: AppColors.primaryText(context),
                                    shape: const CircleBorder(),
                                    child: InkWell(
                                      onTap: _pickAvatar,
                                      customBorder: const CircleBorder(),
                                      child: Padding(
                                        padding: const EdgeInsets.all(9),
                                        child: Icon(
                                          Icons.camera_alt_rounded,
                                          size: 18,
                                          color: AppColors.background(context),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 24),

                  // Name & email
                  _section(
                    1,
                    Column(
                      children: [
                        AnimatedSwitcher(
                          duration: _duration(context, AppMotion.medium),
                          transitionBuilder: AppMotion.fadeThrough,
                          child: Text(
                            userName,
                            key: ValueKey(userName),
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'PushXBricolage',
                              color: AppColors.primaryText(context),
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),

                        const SizedBox(height: 8),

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
                      ],
                    ),
                  ),

                  const SizedBox(height: 40),

                  _section(2, _buildProgressSummary(context)),

                  const SizedBox(height: 24),

                  // Menu Items
                  _section(
                    3,
                    _buildPremiumMenuItem(
                      context,
                      icon: Icons.calendar_month_rounded,
                      text: 'Workout Plan',
                      subtitle: workoutPlan == null
                          ? 'Choose a goal and build your weekly plan'
                          : '${workoutPlan.goal.label} · ${workoutPlan.days} days/week',
                      onTap: _openWorkoutPlan,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _section(
                    4,
                    _buildPremiumMenuItem(
                      context,
                      icon: Icons.track_changes_rounded,
                      text: 'Push-up Targets',
                      subtitle:
                          'Daily goal: ${_userData?['dailyGoal'] ?? 50} push ups',
                      onTap: () {
                        _showSetGoalsDialog(context);
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  _section(
                    5,
                    _buildPremiumMenuItem(
                      context,
                      icon: Icons.emoji_events_rounded,
                      text: 'Achievements',
                      subtitle: 'View your workout milestones',
                      onTap: () => _showAchievements(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _section(
                    6,
                    _buildPremiumMenuItem(
                      context,
                      icon: Icons.edit_rounded,
                      text: 'Edit Profile',
                      subtitle: 'Update your personal information',
                      onTap: () {
                        _showEditProfileDialog(context);
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  _section(
                    7,
                    _buildPremiumMenuItem(
                      context,
                      icon: Icons.bar_chart_rounded,
                      text: 'Statistics',
                      subtitle: 'View your progress and history',
                      onTap: () {
                        _showStatistics(context);
                      },
                    ),
                  ),
                  const SizedBox(height: 12),

                  _section(
                    8,
                    _buildPremiumMenuItem(
                      context,
                      icon: Icons.notifications_active_outlined,
                      text: 'Workout Reminder',
                      subtitle: _reminderEnabled
                          ? 'Setiap hari pukul ${_reminderTime.format(context)}'
                          : 'Atur jadwal pengingat latihan',
                      onTap: _showReminderSettings,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Theme Toggle - FITUR BARU!
                  _section(9, _buildThemeToggle(context)),

                  const SizedBox(height: 12),
                  _section(
                    10,
                    _buildPremiumMenuItem(
                      context,
                      icon: Icons.lock_outline_rounded,
                      text: 'Privacy & Security',
                      subtitle: 'Control your privacy settings',
                      onTap: () {
                        _showPrivacySettings(context);
                      },
                    ),
                  ),

                  const SizedBox(height: 40),

                  // Logout Button
                  _section(
                    11,
                    PressableScale(
                      child: Container(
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
                    ),
                  ),

                  const SizedBox(height: 24),

                  // App Version
                  _section(
                    12,
                    Text(
                      'Version 1.0.0',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.tertiaryText(context),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPremiumMenuItem(
    BuildContext context, {
    required IconData icon,
    required String text,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return PressableScale(
      child: Container(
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
                        AnimatedSwitcher(
                          duration: _duration(context, AppMotion.fast),
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.centerLeft,
                            children: [
                              ...previous,
                              if (current != null) current,
                            ],
                          ),
                          child: Text(
                            subtitle,
                            key: ValueKey(subtitle),
                            style: TextStyle(
                              color: AppColors.tertiaryText(context),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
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
      ),
    );
  }

  Widget _buildProgressSummary(BuildContext context) {
    final goal = (_userData?['weeklyWorkoutGoal'] as num?)?.toInt() ?? 3;
    final progress = (goal == 0 ? 0.0 : _weeklyWorkouts / goal).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Progress minggu ini',
            style: TextStyle(
              color: AppColors.primaryText(context),
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _progressMetric(
                  context,
                  'Sesi latihan',
                  '$_weeklyWorkouts / $goal',
                ),
              ),
              Expanded(
                child: _progressMetric(context, 'Repetisi', '$_weeklyReps'),
              ),
              Expanded(
                child: _progressMetric(
                  context,
                  'Total push-up',
                  '${_userData?['totalPushUps'] ?? 0}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.inputBackground(context),
              valueColor: const AlwaysStoppedAnimation(AppColors.green),
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressMetric(BuildContext context, String label, String value) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              color: AppColors.primaryText(context),
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: AppColors.tertiaryText(context),
              fontSize: 11,
            ),
          ),
        ],
      );

  void _showReminderSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBackground(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pengingat latihan',
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Pengingat harian'),
                subtitle: Text(
                  'Notifikasi lokal setiap hari pukul ${_reminderTime.format(context)}',
                ),
                value: _reminderEnabled,
                onChanged: (enabled) async {
                  await _setReminder(enabled);
                  if (mounted) Navigator.pop(sheetContext);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Waktu pengingat'),
                trailing: Text(_reminderTime.format(context)),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await _chooseReminderTime();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // THEME TOGGLE - FITUR BARU!
  Widget _buildThemeToggle(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        final isDark = themeProvider.isDarkMode;
        final toggleDuration = _duration(context, AppMotion.medium);
        return PressableScale(
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.cardBackground(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.cardBorder(context),
                width: 1,
              ),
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
                        // Sun and moon swap with a quarter turn.
                        child: AnimatedSwitcher(
                          duration: toggleDuration,
                          switchInCurve: AppMotion.bounce,
                          switchOutCurve: AppMotion.exit,
                          transitionBuilder: (child, animation) =>
                              RotationTransition(
                                turns: Tween<double>(
                                  begin: -0.25,
                                  end: 0,
                                ).animate(animation),
                                child: ScaleTransition(
                                  scale: animation,
                                  child: FadeTransition(
                                    opacity: animation,
                                    child: child,
                                  ),
                                ),
                              ),
                          child: Icon(
                            isDark
                                ? Icons.dark_mode_rounded
                                : Icons.light_mode_rounded,
                            key: ValueKey(isDark),
                            color: isDark ? Colors.white : Colors.amber,
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AnimatedSwitcher(
                              duration: toggleDuration,
                              switchInCurve: AppMotion.enter,
                              switchOutCurve: AppMotion.exit,
                              layoutBuilder: (current, previous) => Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  ...previous,
                                  if (current != null) current,
                                ],
                              ),
                              transitionBuilder: (child, animation) =>
                                  FadeTransition(
                                    opacity: animation,
                                    child: SlideTransition(
                                      position: Tween<Offset>(
                                        begin: const Offset(0, 0.35),
                                        end: Offset.zero,
                                      ).animate(animation),
                                      child: child,
                                    ),
                                  ),
                              child: Text(
                                isDark ? 'Dark Mode' : 'Light Mode',
                                key: ValueKey(isDark),
                                style: TextStyle(
                                  color: AppColors.primaryText(context),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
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
                        duration: toggleDuration,
                        curve: AppMotion.standard,
                        width: 50,
                        height: 28,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          color: isDark ? AppColors.green : Colors.amber,
                        ),
                        child: Stack(
                          children: [
                            AnimatedPositioned(
                              duration: toggleDuration,
                              curve: AppMotion.standard,
                              left: isDark ? 24 : 2,
                              top: 2,
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.2,
                                      ),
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
    final usernameController = TextEditingController(
      text: _userData?['username']?.toString() ?? '',
    );
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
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
              style: TextStyle(color: AppColors.primaryText(context)),
              decoration: InputDecoration(
                labelText: 'Name',
                labelStyle: TextStyle(color: AppColors.secondaryText(context)),
                filled: true,
                fillColor: AppColors.inputBackground(context),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: usernameController,
              style: TextStyle(color: AppColors.primaryText(context)),
              decoration: InputDecoration(
                labelText: 'Username',
                prefixText: '@',
                labelStyle: TextStyle(color: AppColors.secondaryText(context)),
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
            onPressed: () async {
              final user = AppDatabase.currentUser;
              if (user != null) {
                await AppDatabase.updateProfile(user.id, {
                  'name': nameController.text,
                  'username': usernameController.text.trim().toLowerCase(),
                });
                await Supabase.instance.client.auth.updateUser(
                  UserAttributes(
                    data: {
                      'name': nameController.text,
                      'username': usernameController.text.trim().toLowerCase(),
                    },
                  ),
                );
                await _loadUserData();
                if (context.mounted) Navigator.pop(context);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('Profile updated successfully!'),
                      backgroundColor: Colors.green[600],
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.isDark(context)
                  ? Colors.white
                  : Colors.black,
              foregroundColor: AppColors.isDark(context)
                  ? Colors.black
                  : Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Save',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openWorkoutPlan() async {
    final user = AppDatabase.currentUser;
    if (user == null) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => WorkoutPlanScreen(
          initial: AppDatabase.workoutPlanFor(user),
          inProfile: true,
          onSave: (plan) => AppDatabase.saveWorkoutPlan(user.id, plan),
        ),
      ),
    );
    if (!mounted || saved != true) return;
    setState(() {});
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

  void _showPrivacySettings(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBackground(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.lock_reset_rounded),
              title: const Text('Ganti kata sandi'),
              onTap: () {
                Navigator.pop(sheetContext);
                _showPasswordDialog();
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_forever_rounded,
                color: Colors.red,
              ),
              title: const Text(
                'Hapus akun',
                style: TextStyle(color: Colors.red),
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                _confirmDeleteAccount();
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showPasswordDialog() {
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ganti kata sandi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Kata sandi baru'),
            ),
            TextField(
              controller: confirmController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Ulangi kata sandi'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final password = passwordController.text;
              if (password.length < 8 || password != confirmController.text) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Kata sandi minimal 8 karakter dan harus sama.',
                    ),
                  ),
                );
                return;
              }
              try {
                await Supabase.instance.client.auth.updateUser(
                  UserAttributes(password: password),
                );
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Kata sandi berhasil diperbarui.'),
                    ),
                  );
              } catch (error) {
                if (mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Kata sandi gagal diperbarui: $error'),
                    ),
                  );
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus akun?'),
        content: const Text(
          'Akun dan data latihan terkait akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Hapus akun'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await Supabase.instance.client.rpc('delete_my_account');
      await Supabase.instance.client.auth.signOut();
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Akun gagal dihapus: $error. Pastikan schema Supabase sudah diperbarui.',
            ),
          ),
        );
    }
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
    final screenWidth = MediaQuery.sizeOf(context).width;
    final columnCount = screenWidth < 400 ? 2 : 3;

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
              child: AnimatedCount(
                value: unlockedCount,
                format: (value) => '$value/${achievements.length}',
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
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columnCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: columnCount == 2 ? 0.92 : 0.9,
          ),
          itemCount: achievements.length,
          itemBuilder: (context, index) {
            final achievement = achievements[index];
            final unlocked = achievement['unlocked'] as bool;

            final tile = GestureDetector(
              onTap: () {
                _showAchievementDetail(context, achievement);
              },
              child: AnimatedContainer(
                duration: _duration(context, AppMotion.medium),
                curve: AppMotion.standard,
                padding: const EdgeInsets.all(10),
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
                        fontSize: 30,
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
            return FadeSlideIn(
              delay: AppMotion.staggerDelay(3) + AppMotion.staggerDelay(index),
              offsetY: 12,
              child: PressableScale(scale: 0.94, child: tile),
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

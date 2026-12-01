import 'package:flutter/material.dart';

import '../services/app_database.dart';
import '../services/challenge_service.dart';
import '../utils/app_colors.dart';
import '../utils/motion.dart';
import '../utils/skeleton.dart';

class ChallengeScreen extends StatefulWidget {
  const ChallengeScreen({super.key});

  @override
  State<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends State<ChallengeScreen> {
  String _selectedExercise = 'pushUp';
  String _selectedPeriod = 'Weekly';
  final _periods = const ['Daily', 'Weekly', 'Monthly', 'All Time'];
  final _exercises = const {
    'pushUp': 'Push-Up',
    'pullUp': 'Pull-Up',
    'sitUp': 'Sit-Up',
    'squat': 'Squat',
    'plank': 'Plank',
  };
  late Future<List<Map<String, dynamic>>> _leaderboardFuture;

  /// Result whose rows already played their entrance animation.
  List<Map<String, dynamic>>? _staggeredUsers;

  Future<List<Map<String, dynamic>>> _getLeaderboard() {
    final now = DateTime.now();
    DateTime? startDate;
    switch (_selectedPeriod) {
      case 'Daily':
        startDate = DateTime(now.year, now.month, now.day);
        break;
      case 'Weekly':
        final monday = now.subtract(Duration(days: now.weekday - 1));
        startDate = DateTime(monday.year, monday.month, monday.day);
        break;
      case 'Monthly':
        startDate = DateTime(now.year, now.month, 1);
        break;
      case 'All Time':
        startDate = null;
        break;
    }

    return AppDatabase.getLeaderboard(startDate);
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _leaderboardFuture = _getLeaderboard();
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  Duration _duration(BuildContext context, Duration duration) =>
      AppMotion.reduced(context) ? Duration.zero : duration;

  Widget _buildPeriodSelector(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder(context), width: 1),
      ),
      child: Row(
        children: _periods.map((period) {
          final isSelected = period == _selectedPeriod;
          return Expanded(
            child: PressableScale(
              scale: 0.94,
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedPeriod = period;
                    _leaderboardFuture = _getLeaderboard();
                  });
                },
                child: AnimatedContainer(
                  duration: _duration(context, AppMotion.medium),
                  curve: AppMotion.standard,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFFFD700)
                        : const Color(0x00FFD700),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: AnimatedDefaultTextStyle(
                    duration: _duration(context, AppMotion.medium),
                    curve: AppMotion.standard,
                    style: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : AppColors.secondaryText(context),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                    child: Text(period, textAlign: TextAlign.center),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildLeaderboard(
    BuildContext context,
    AsyncSnapshot<List<Map<String, dynamic>>> snapshot,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return ListView(
        key: const ValueKey('leaderboard-loading'),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        children: const [
          SkeletonLoading(
            label: 'Loading leaderboard',
            child: SkeletonRows(count: 5),
          ),
        ],
      );
    }

    if (snapshot.hasError) {
      return Center(
        key: ValueKey('leaderboard-error-$_selectedPeriod'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Could not load leaderboard: ${snapshot.error}',
            style: TextStyle(color: AppColors.secondaryText(context)),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final users = snapshot.data ?? [];
    if (users.isEmpty) {
      return KeyedSubtree(
        key: ValueKey('leaderboard-empty-$_selectedPeriod'),
        child: _buildEmptyState(),
      );
    }

    // Rows built on the first frame of a result get a staggered entrance;
    // rows built later while scrolling appear immediately.
    if (!identical(_staggeredUsers, users)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _staggeredUsers = users;
      });
    }

    final currentUserId = AppDatabase.currentUser?.id;
    return ListView.builder(
      key: ValueKey('leaderboard-list-$_selectedPeriod'),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      physics: const BouncingScrollPhysics(),
      itemCount: users.length,
      itemBuilder: (context, index) {
        final userData = users[index];
        final userId = userData['userId'];
        final rank = index + 1;
        final isCurrentUser = userId == currentUserId;

        final item = _buildLeaderboardItem(
          context,
          rank: rank,
          name: userData['name'] ?? 'Unknown',
          pushUps: userData['pushUps'] ?? 0,
          isCurrentUser: isCurrentUser,
        );
        final stagger =
            index <= AppMotion.maxStaggerIndex &&
            !identical(_staggeredUsers, users);
        if (!stagger) return item;
        return FadeSlideIn(delay: AppMotion.staggerDelay(index), child: item);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  FadeSlideIn(
                    delay: AppMotion.staggerDelay(0),
                    child: Row(
                      children: [
                        PressableScale(
                          scale: 0.9,
                          child: IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.cardBackground(context),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.cardBorder(context),
                                  width: 1,
                                ),
                              ),
                              child: Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: AppColors.primaryText(context),
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Text(
                          'Challenge',
                          style: TextStyle(
                            color: AppColors.primaryText(context),
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFFFFD700), Color(0xFFFFA000)],
                            ),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.emoji_events_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Challenge Info Card
                  FadeSlideIn(
                    delay: AppMotion.staggerDelay(1),
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFD700), Color(0xFFFFA000)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFFFFD700,
                            ).withValues(alpha: 0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          const Text(
                            '🏆 Push-Up Challenge 🏆',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Compete with others and climb the leaderboard!',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildChallengeInfo('🥇', 'Gold', '500+ pts'),
                              _buildChallengeInfo('🥈', 'Silver', '300+ pts'),
                              _buildChallengeInfo('🥉', 'Bronze', '100+ pts'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Period Selector
                  FadeSlideIn(
                    delay: AppMotion.staggerDelay(2),
                    child: _buildPeriodSelector(context),
                  ),
                ],
              ),
            ),

            // Leaderboard
            Expanded(
              child: FadeSlideIn(
                delay: AppMotion.staggerDelay(3),
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _leaderboardFuture,
                  builder: (context, snapshot) {
                    return AnimatedSwitcher(
                      duration: _duration(context, AppMotion.medium),
                      switchInCurve: AppMotion.enter,
                      switchOutCurve: AppMotion.exit,
                      transitionBuilder: AppMotion.fadeThrough,
                      layoutBuilder: AppMotion.topLayout,
                      child: _buildLeaderboard(context, snapshot),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveChallengeCard extends StatelessWidget {
  const _ActiveChallengeCard({
    required this.challenge,
    required this.progress,
    required this.onStart,
  });

  final ChallengeDefinition challenge;
  final int progress;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final ratio = challenge.target == 0
        ? 0.0
        : (progress / challenge.target).clamp(0.0, 1.0);
    final completed = progress >= challenge.target;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFD700), Color(0xFFFFA000)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFA000).withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            completed ? '🏆 Challenge Complete' : '🔥 Active Challenge',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            challenge.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Text(
          subtitle,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildLeaderboardItem(
    BuildContext context, {
    required int rank,
    required String name,
    required int pushUps,
    required bool isCurrentUser,
  }) {
    Color? borderColor;
    Color? bgColor;
    String rankText = '$rank';

    // Top 3 special styling
    if (rank == 1) {
      borderColor = const Color(0xFFFFD700); // Gold
      bgColor = const Color(0xFFFFD700).withValues(alpha: 0.1);
      rankText = '🥇';
    } else if (rank == 2) {
      borderColor = const Color(0xFFC0C0C0); // Silver
      bgColor = const Color(0xFFC0C0C0).withValues(alpha: 0.1);
      rankText = '🥈';
    } else if (rank == 3) {
      borderColor = const Color(0xFFCD7F32); // Bronze
      bgColor = const Color(0xFFCD7F32).withValues(alpha: 0.1);
      rankText = '🥉';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isCurrentUser
            ? AppColors.green.withValues(alpha: 0.1)
            : (bgColor ?? AppColors.cardBackground(context)),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCurrentUser
              ? AppColors.green
              : (borderColor ?? AppColors.cardBorder(context)),
          width: isCurrentUser ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color:
                  borderColor?.withValues(alpha: 0.2) ??
                  AppColors.inputBackground(context),
              borderRadius: BorderRadius.circular(12),
              border: borderColor != null
                  ? Border.all(color: borderColor, width: 2)
                  : null,
            ),
            child: Center(
              child: Text(
                rankText,
                style: TextStyle(
                  color: borderColor ?? AppColors.primaryText(context),
                  fontSize: rank <= 3 ? 24 : 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),

          // Avatar with border
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: borderColor != null
                  ? LinearGradient(
                      colors: [borderColor, borderColor.withValues(alpha: 0.6)],
                    )
                  : null,
              border: borderColor == null
                  ? Border.all(color: AppColors.cardBorder(context), width: 1)
                  : null,
            ),
            child: CircleAvatar(
              radius: 22,
              backgroundColor: borderColor ?? AppColors.green,
              child: Text(
                _getInitials(name),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  challenge.title,
                  style: TextStyle(
                    color: AppColors.primaryText(context),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedCount(
                  value: pushUps,
                  format: (value) => '$value push-ups',
                  style: TextStyle(
                    color: AppColors.secondaryText(context),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 6,
                    backgroundColor: AppColors.inputBackground(context),
                    color: const Color(0xFFFFA000),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          TextButton(
            onPressed: completed ? null : onJoin,
            child: Text(completed ? 'Done' : 'Start'),
          ),
        ],
      ),
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  const _LeaderboardRow({
    required this.rank,
    required this.name,
    required this.value,
    required this.isCurrentUser,
  });

  final int rank;
  final String name;
  final String value;
  final bool isCurrentUser;

  @override
  Widget build(BuildContext context) {
    final medal = rank == 1
        ? '🥇'
        : rank == 2
        ? '🥈'
        : rank == 3
        ? '🥉'
        : '$rank';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isCurrentUser
            ? AppColors.green.withValues(alpha: 0.1)
            : AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isCurrentUser
              ? AppColors.green
              : AppColors.cardBorder(context),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 42,
            child: Text(
              medal,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.primaryText(context),
                fontWeight: FontWeight.w900,
                fontSize: rank <= 3 ? 22 : 16,
              ),
            ),
          ),
          const SizedBox(width: 10),
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.green,
            child: Text(
              name.isEmpty ? 'U' : name.trim().substring(0, 1).toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name,
              style: TextStyle(
                color: AppColors.primaryText(context),
                fontWeight: FontWeight.w800,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: AppColors.primaryText(context),
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyChallengeMessage extends StatelessWidget {
  const _EmptyChallengeMessage({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: AppColors.secondaryText(context),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

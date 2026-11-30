import 'package:flutter/material.dart';

import '../services/app_database.dart';
import '../services/challenge_service.dart';
import '../utils/app_colors.dart';
import 'pushup_screen.dart';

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
  late Future<List<Map<String, dynamic>>> _sessionsFuture;

  @override
  void initState() {
    super.initState();
    _leaderboardFuture = _loadLeaderboard();
    _sessionsFuture = _loadSessions();
  }

  Future<List<Map<String, dynamic>>> _loadSessions() async {
    final user = AppDatabase.currentUser;
    if (user == null) return [];
    return AppDatabase.loadSessions(user.id);
  }

  Future<List<Map<String, dynamic>>> _loadLeaderboard() {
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
    return AppDatabase.getLeaderboard(
      startDate,
      exerciseType: _selectedExercise,
    );
  }

  void _refresh() {
    setState(() {
      _leaderboardFuture = _loadLeaderboard();
      _sessionsFuture = _loadSessions();
    });
  }

  WorkoutType _workoutFor(String exerciseType) {
    return switch (exerciseType) {
      'pullUp' => WorkoutType.pullUp,
      'sitUp' => WorkoutType.sitUp,
      'squat' => WorkoutType.squat,
      'plank' => WorkoutType.plank,
      _ => WorkoutType.pushUp,
    };
  }

  String _formatValue(int value) {
    if (_selectedExercise == 'plank') {
      final minutes = value ~/ 60;
      final seconds = value % 60;
      return '${minutes}m ${seconds}s';
    }
    return '$value';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.cardBackground(context),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.cardBorder(context),
                        ),
                      ),
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: AppColors.primaryText(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Challenge',
                    style: TextStyle(
                      color: AppColors.primaryText(context),
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.emoji_events_rounded,
                    color: Color(0xFFFFA000),
                    size: 30,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _sessionsFuture,
                builder: (context, snapshot) {
                  final sessions = snapshot.data ?? [];
                  return _ActiveChallengeCard(
                    challenge: ChallengeService.challenges.first,
                    progress: snapshot.connectionState == ConnectionState.done
                        ? ChallengeService.calculateProgress(
                            ChallengeService.challenges.first,
                            sessions,
                          )
                        : 0,
                    onStart: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => PushupScreen(
                          initialWorkout: _workoutFor(
                            ChallengeService.challenges.first.exerciseType,
                          ),
                        ),
                      ),
                    ).then((_) => _refresh()),
                  );
                },
              ),
              const SizedBox(height: 24),
              Text(
                'Available Challenges',
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _sessionsFuture,
                builder: (context, snapshot) {
                  final sessions = snapshot.data ?? [];
                  return Column(
                    children: ChallengeService.challenges.skip(1).map((
                      challenge,
                    ) {
                      final progress =
                          snapshot.connectionState == ConnectionState.done
                          ? ChallengeService.calculateProgress(
                              challenge,
                              sessions,
                            )
                          : 0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _ChallengeListCard(
                          challenge: challenge,
                          progress: progress,
                          onJoin: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => PushupScreen(
                                initialWorkout: _workoutFor(
                                  challenge.exerciseType,
                                ),
                              ),
                            ),
                          ).then((_) => _refresh()),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 20),
              Text(
                'Leaderboard',
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: _exercises.entries.map((entry) {
                    final selected = entry.key == _selectedExercise;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(entry.value),
                        selected: selected,
                        onSelected: (_) {
                          setState(() {
                            _selectedExercise = entry.key;
                            _leaderboardFuture = _loadLeaderboard();
                          });
                        },
                        selectedColor: const Color(0xFFFFA000),
                        labelStyle: TextStyle(
                          color: selected
                              ? Colors.white
                              : AppColors.secondaryText(context),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.cardBorder(context)),
                ),
                child: Row(
                  children: _periods.map((period) {
                    final selected = period == _selectedPeriod;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedPeriod = period;
                            _leaderboardFuture = _loadLeaderboard();
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.primaryText(context)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            period,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: selected
                                  ? AppColors.background(context)
                                  : AppColors.secondaryText(context),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _leaderboardFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    return _EmptyChallengeMessage(
                      text: 'Could not load leaderboard.',
                    );
                  }
                  final users = snapshot.data ?? [];
                  if (users.isEmpty) {
                    return const _EmptyChallengeMessage(
                      text: 'No participants yet. Finish a session to lead!',
                    );
                  }
                  final currentUserId = AppDatabase.currentUser?.id;
                  return Column(
                    children: [
                      for (var index = 0; index < users.length; index++)
                        _LeaderboardRow(
                          rank: index + 1,
                          name: users[index]['name'] as String,
                          value: _formatValue(
                            (users[index]['value'] as num).toInt(),
                          ),
                          isCurrentUser:
                              users[index]['userId'] == currentUserId,
                        ),
                    ],
                  );
                },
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
          const SizedBox(height: 6),
          Text(
            challenge.description,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 10,
              backgroundColor: Colors.white.withValues(alpha: 0.35),
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$progress / ${challenge.target} ${challenge.unit}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: completed ? null : onStart,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFFFF9000),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(completed ? 'COMPLETED' : 'START WORKOUT'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChallengeListCard extends StatelessWidget {
  const _ChallengeListCard({
    required this.challenge,
    required this.progress,
    required this.onJoin,
  });

  final ChallengeDefinition challenge;
  final int progress;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final ratio = (progress / challenge.target).clamp(0.0, 1.0);
    final completed = progress >= challenge.target;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFFFA000).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.local_fire_department_rounded,
              color: Color(0xFFFFA000),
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
                Text(
                  '$progress / ${challenge.target} ${challenge.unit}',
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

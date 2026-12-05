import 'package:flutter/material.dart';

import '../services/app_database.dart';
import '../services/challenge_service.dart';
import '../utils/app_colors.dart';
import '../utils/skeleton.dart';

class ChallengeScreen extends StatefulWidget {
  const ChallengeScreen({super.key});

  @override
  State<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends State<ChallengeScreen> {
  String _selectedChallengeId = ChallengeService.challenges.first.id;
  String? _joiningChallengeId;
  late final String? _userId = AppDatabase.currentUser?.id;
  late Future<List<Map<String, dynamic>>> _membershipsFuture;
  late Future<List<Map<String, dynamic>>> _leaderboardFuture;
  late final Stream<List<Map<String, dynamic>>> _sessionsStream =
      _userId == null
      ? Stream.value(const <Map<String, dynamic>>[])
      : AppDatabase.watchSessions(_userId);

  ChallengeDefinition get _selectedChallenge => ChallengeService.challenges
      .firstWhere((challenge) => challenge.id == _selectedChallengeId);

  Map<String, dynamic>? _membershipFor(
    List<Map<String, dynamic>> memberships,
    String challengeId,
  ) {
    for (final membership in memberships) {
      if (membership['challengeId'] == challengeId) return membership;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _membershipsFuture = _loadMemberships();
    _leaderboardFuture = _loadLeaderboard(_selectedChallengeId);
  }

  Future<List<Map<String, dynamic>>> _loadMemberships() {
    final userId = _userId;
    return userId == null
        ? Future.value(const <Map<String, dynamic>>[])
        : AppDatabase.loadJoinedChallenges(userId);
  }

  Future<List<Map<String, dynamic>>> _loadLeaderboard(String challengeId) =>
      AppDatabase.getChallengeLeaderboard(challengeId);

  void _selectChallenge(String challengeId) {
    if (challengeId == _selectedChallengeId) return;
    setState(() {
      _selectedChallengeId = challengeId;
      _leaderboardFuture = _loadLeaderboard(challengeId);
    });
  }

  Future<void> _join(ChallengeDefinition challenge) async {
    if (_userId == null) {
      _showMessage('Sign in to join a challenge.');
      return;
    }
    setState(() => _joiningChallengeId = challenge.id);
    try {
      await AppDatabase.joinChallenge(challenge.id);
      if (!mounted) return;
      setState(() {
        _selectedChallengeId = challenge.id;
        _membershipsFuture = _loadMemberships();
        _leaderboardFuture = _loadLeaderboard(challenge.id);
      });
      _showMessage('You joined ${challenge.title}!');
    } catch (error) {
      _showMessage('Could not join challenge: $error');
    } finally {
      if (mounted) setState(() => _joiningChallengeId = null);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  DateTime? _joinedAt(Map<String, dynamic>? membership) {
    if (membership == null) return null;
    return parseDatabaseDate(membership['joinedAt']);
  }

  @override
  Widget build(BuildContext context) {
    if (_userId == null) {
      return Scaffold(
        backgroundColor: AppColors.background(context),
        body: Center(
          child: Text(
            'Sign in to join challenges.',
            style: TextStyle(color: AppColors.secondaryText(context)),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _membershipsFuture,
          builder: (context, membershipSnapshot) {
            if (membershipSnapshot.hasError) {
              return _errorState(
                'Could not load your challenges: ${membershipSnapshot.error}',
                onRetry: () => setState(() {
                  _membershipsFuture = _loadMemberships();
                }),
              );
            }
            if (!membershipSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final memberships = membershipSnapshot.data!;
            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: _sessionsStream,
              builder: (context, sessionSnapshot) {
                if (sessionSnapshot.hasError) {
                  return _errorState(
                    'Could not load workout progress: ${sessionSnapshot.error}',
                    onRetry: () => setState(() {}),
                  );
                }
                if (!sessionSnapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final sessions = sessionSnapshot.data!;
                return CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          _buildHeader(context),
                          const SizedBox(height: 18),
                          _buildIntro(context),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Challenges',
                                  style: TextStyle(
                                    color: AppColors.primaryText(context),
                                    fontSize: 21,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              Text(
                                '${memberships.length} joined',
                                style: TextStyle(
                                  color: AppColors.secondaryText(context),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          for (final challenge
                              in ChallengeService.challenges) ...[
                            _buildChallengeCard(
                              context,
                              challenge,
                              membership: _membershipFor(
                                memberships,
                                challenge.id,
                              ),
                              sessions: sessions,
                            ),
                            const SizedBox(height: 12),
                          ],
                          const SizedBox(height: 8),
                          _buildLeaderboardHeader(context, _selectedChallenge),
                          const SizedBox(height: 10),
                        ]),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                      sliver: SliverToBoxAdapter(
                        child: _buildLeaderboard(context, _selectedChallenge),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) => Row(
    children: [
      IconButton(
        onPressed: () => Navigator.maybePop(context),
        icon: Icon(
          Icons.arrow_back_rounded,
          color: AppColors.primaryText(context),
        ),
        tooltip: 'Back',
      ),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          'Join Challenge',
          style: TextStyle(
            color: AppColors.primaryText(context),
            fontSize: 27,
            fontWeight: FontWeight.w900,
            fontFamily: 'PushXBricolage',
            letterSpacing: -0.5,
          ),
        ),
      ),
      IconButton(
        tooltip: 'Refresh leaderboard',
        onPressed: () => setState(() {
          _membershipsFuture = _loadMemberships();
          _leaderboardFuture = _loadLeaderboard(_selectedChallengeId);
        }),
        icon: Icon(
          Icons.refresh_rounded,
          color: AppColors.secondaryText(context),
        ),
      ),
    ],
  );

  Widget _buildIntro(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF29451B), Color(0xFF426D24)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Row(
      children: [
        const Icon(Icons.emoji_events_rounded, color: Colors.white, size: 38),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Train together, progress together',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'PushXBricolage',
                  letterSpacing: -0.2,
                ),
              ),
              SizedBox(height: 5),
              Text(
                'Your 7-day challenge starts when you join. Only workouts completed during the challenge count.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _buildChallengeCard(
    BuildContext context,
    ChallengeDefinition challenge, {
    required Map<String, dynamic>? membership,
    required List<Map<String, dynamic>> sessions,
  }) {
    final joinedAt = _joinedAt(membership);
    final progress = joinedAt == null
        ? 0
        : ChallengeService.calculateProgress(
            challenge,
            sessions,
            joinedAt: joinedAt,
          );
    final now = DateTime.now();
    final endAt = joinedAt?.add(Duration(days: challenge.days));
    final isExpired = endAt != null && !now.isBefore(endAt);
    final isComplete = progress >= challenge.target;
    final isJoined = membership != null;
    final selected = challenge.id == _selectedChallengeId;
    final ratio = (progress / challenge.target).clamp(0.0, 1.0).toDouble();
    final remainingDays = endAt == null
        ? challenge.days
        : (endAt.difference(now).inHours / 24).ceil().clamp(0, challenge.days);

    return Material(
      color: AppColors.cardBackground(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _selectChallenge(challenge.id),
        child: Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.green : AppColors.cardBorder(context),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      challenge.title,
                      style: TextStyle(
                        color: AppColors.primaryText(context),
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        fontFamily: 'PushXBricolage',
                      ),
                    ),
                  ),
                  if (isComplete)
                    _statusChip(context, 'Completed', AppColors.green)
                  else if (isExpired)
                    _statusChip(
                      context,
                      'Ended',
                      AppColors.tertiaryText(context),
                    )
                  else if (isJoined)
                    _statusChip(context, 'Joined', AppColors.blue),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                challenge.description,
                style: TextStyle(
                  color: AppColors.secondaryText(context),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              if (isJoined) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$progress / ${challenge.target} ${challenge.unit}',
                        style: TextStyle(
                          color: AppColors.primaryText(context),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      isComplete
                          ? 'Goal reached'
                          : isExpired
                          ? 'Time is up'
                          : '$remainingDays day${remainingDays == 1 ? '' : 's'} left',
                      style: TextStyle(
                        color: AppColors.secondaryText(context),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 8,
                    backgroundColor: AppColors.inputBackground(context),
                    valueColor: const AlwaysStoppedAnimation(AppColors.green),
                  ),
                ),
              ] else ...[
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 16,
                      color: AppColors.tertiaryText(context),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${challenge.days} days · Target ${challenge.target} ${challenge.unit}',
                      style: TextStyle(
                        color: AppColors.secondaryText(context),
                        fontSize: 12,
                      ),
                    ),
                    const Spacer(),
                    FilledButton.tonal(
                      onPressed: _joiningChallengeId == challenge.id
                          ? null
                          : () => _join(challenge),
                      child: _joiningChallengeId == challenge.id
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Join'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusChip(BuildContext context, String label, Color color) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
      );

  Widget _buildLeaderboardHeader(
    BuildContext context,
    ChallengeDefinition challenge,
  ) => Row(
    children: [
      Expanded(
        child: Text(
          'Challenge leaderboard',
          style: TextStyle(
            color: AppColors.primaryText(context),
            fontSize: 20,
            fontWeight: FontWeight.w900,
            fontFamily: 'PushXBricolage',
          ),
        ),
      ),
      Text(
        challenge.title,
        style: TextStyle(color: AppColors.secondaryText(context), fontSize: 11),
      ),
    ],
  );

  Widget _buildLeaderboard(
    BuildContext context,
    ChallengeDefinition challenge,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _leaderboardFuture,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const SkeletonLoading(
          label: 'Loading challenge leaderboard',
          child: SkeletonRows(count: 3),
        );
      }
      if (snapshot.hasError) {
        return _errorState(
          'Could not load leaderboard: ${snapshot.error}',
          onRetry: () => setState(
            () => _leaderboardFuture = _loadLeaderboard(challenge.id),
          ),
        );
      }
      final rows = snapshot.data ?? [];
      if (rows.isEmpty) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: _cardDecoration(context),
          child: Column(
            children: [
              Icon(
                Icons.groups_2_outlined,
                size: 42,
                color: AppColors.tertiaryText(context),
              ),
              const SizedBox(height: 10),
              Text(
                'No participants yet',
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Join this challenge to be the first on the leaderboard.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.secondaryText(context),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        );
      }
      return Column(
        children: [
          for (var index = 0; index < rows.length; index++)
            _leaderboardRow(context, rows[index], index, challenge),
        ],
      );
    },
  );

  Widget _leaderboardRow(
    BuildContext context,
    Map<String, dynamic> row,
    int index,
    ChallengeDefinition challenge,
  ) {
    final rank = index + 1;
    final user = row['userId'] == _userId;
    final medal = switch (rank) {
      1 => '🥇',
      2 => '🥈',
      3 => '🥉',
      _ => '$rank',
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: user
            ? AppColors.green.withValues(alpha: 0.1)
            : AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: user ? AppColors.green : AppColors.cardBorder(context),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Text(
              medal,
              style: TextStyle(
                color: AppColors.primaryText(context),
                fontWeight: FontWeight.w900,
                fontSize: rank <= 3 ? 20 : 15,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '${row['name'] ?? '@unknown'}${user ? ' · You' : ''}',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.primaryText(context),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${row['value'] ?? 0} ${challenge.unit}',
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorState(String message, {required VoidCallback onRetry}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.secondaryText(context)),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );

  BoxDecoration _cardDecoration(BuildContext context) => BoxDecoration(
    color: AppColors.cardBackground(context),
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: AppColors.cardBorder(context)),
  );
}

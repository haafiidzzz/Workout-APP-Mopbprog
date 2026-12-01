import 'package:flutter/material.dart';

import '../services/app_database.dart';
import '../services/pose/exercise_tracker.dart';
import '../utils/app_colors.dart';
import '../utils/motion.dart';
import '../utils/skeleton.dart';
import '../utils/workout_session_summary.dart';

/// The final result of one camera session. One copy is shown on the summary
/// and sent to the database, so the screen and history always agree.
@immutable
class WorkoutResult {
  const WorkoutResult({
    required this.sessionId,
    required this.exercise,
    required this.reps,
    required this.holdSeconds,
    required this.durationSeconds,
  });

  /// Client-generated id reused on every save attempt (prevents duplicates).
  final String sessionId;
  final Exercise exercise;
  final int reps;
  final int holdSeconds;
  final int durationSeconds;

  WorkoutKind get kind => WorkoutKind.fromDb(exercise.name)!;
}

/// Persists a result; returns normally once it is stored (or already was).
typedef WorkoutSaver = Future<void> Function(WorkoutResult result);

Future<void> saveWorkoutResultToSupabase(WorkoutResult r) async {
  if (AppDatabase.currentUser == null) {
    throw StateError('Sign in to save your workout.');
  }
  await AppDatabase.recordWorkoutSession(
    sessionId: r.sessionId,
    exerciseType: r.exercise.name,
    reps: r.exercise.isHold ? 0 : r.reps,
    holdSeconds: r.exercise.isHold ? r.holdSeconds : 0,
    durationSeconds: r.durationSeconds,
  );
}

enum _SaveState { saving, saved, failed }

class WorkoutSummaryScreen extends StatefulWidget {
  const WorkoutSummaryScreen({
    super.key,
    required this.result,
    this.saver = saveWorkoutResultToSupabase,
  });

  final WorkoutResult result;
  final WorkoutSaver saver;

  @override
  State<WorkoutSummaryScreen> createState() => _WorkoutSummaryScreenState();
}

class _WorkoutSummaryScreenState extends State<WorkoutSummaryScreen> {
  _SaveState _state = _SaveState.saving;
  String? _error;
  bool _inFlight = false;

  @override
  void initState() {
    super.initState();
    _save();
  }

  Future<void> _save() async {
    if (_inFlight || _state == _SaveState.saved) return;
    _inFlight = true;
    setState(() {
      _state = _SaveState.saving;
      _error = null;
    });
    try {
      await widget.saver(widget.result);
      if (!mounted) return;
      setState(() => _state = _SaveState.saved);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _state = _SaveState.failed;
        _error = error is StateError ? error.message : '$error';
      });
    } finally {
      _inFlight = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final kind = r.kind;
    final isHold = r.exercise.isHold;

    return PopScope(
      // Leaving while the save is in flight would hide its outcome.
      canPop: _state != _SaveState.saving,
      child: Scaffold(
        backgroundColor: AppColors.background(context),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: AppMotion.staggered([
                    Center(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.6, end: 1),
                        duration: AppMotion.reduced(context)
                            ? Duration.zero
                            : AppMotion.slow,
                        curve: AppMotion.bounce,
                        builder: (context, scale, child) =>
                            Transform.scale(scale: scale, child: child),
                        child: Container(
                          width: 92,
                          height: 92,
                          decoration: const BoxDecoration(
                            color: AppColors.green,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.emoji_events_outlined,
                            color: Colors.black,
                            size: 44,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Workout complete',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.primaryText(context),
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      kind.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.secondaryText(context),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: _StatTile(
                            label: isHold ? 'Hold time' : 'Valid reps',
                            value: isHold ? r.holdSeconds : r.reps,
                            format: isHold ? formatSeconds : (v) => '$v',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _StatTile(
                            label: 'Session time',
                            value: r.durationSeconds,
                            format: formatSeconds,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _buildSaveStatus(),
                    const SizedBox(height: 24),
                    _buildActions(),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSaveStatus() {
    final (IconData icon, Color color, String text) = switch (_state) {
      _SaveState.saving => (
        Icons.cloud_upload_rounded,
        AppColors.blue,
        'Saving your workout...',
      ),
      _SaveState.saved => (
        Icons.cloud_done_rounded,
        AppColors.green,
        'Saved to your history',
      ),
      _SaveState.failed => (
        Icons.cloud_off_rounded,
        AppColors.red,
        'Not saved yet. ${_error ?? ''}'.trim(),
      ),
    };
    return AnimatedSwitcher(
      duration: AppMotion.medium,
      transitionBuilder: AppMotion.fadeThrough,
      layoutBuilder: AppMotion.topLayout,
      child: Container(
        key: ValueKey(_state),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            if (_state == _SaveState.saving)
              SkeletonBlock(
                width: 20,
                height: 20,
                color: color.withValues(alpha: 0.3),
              )
            else
              Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.primaryText(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActions() {
    final failed = _state == _SaveState.failed;
    final saving = _state == _SaveState.saving;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSize(
          duration: AppMotion.medium,
          curve: AppMotion.standard,
          child: failed
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: PressableScale(
                    child: ElevatedButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try Again'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
        PressableScale(
          enabled: !saving,
          child: FilledButton(
            onPressed: saving ? null : () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryText(context),
              foregroundColor: AppColors.background(context),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: Text(failed ? 'Discard and close' : 'Done'),
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.format,
  });

  final String label;
  final int value;
  final String Function(int) format;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: AnimatedCount(
              value: value,
              format: format,
              style: TextStyle(
                color: AppColors.isDark(context)
                    ? AppColors.green
                    : const Color(0xFF507A26),
                fontSize: 32,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

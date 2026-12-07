import 'package:flutter/material.dart';

import '../services/notification_inbox.dart';
import '../utils/app_colors.dart';
import 'history_screen.dart';
import 'pushup_screen.dart';

const _paper = Color(0xFFF3F0E8);
const _ink = Color(0xFF151515);
const _orange = Color(0xFFFF5A2C);

class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key, required this.inbox});

  final NotificationInbox inbox;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: inbox,
    builder: (context, _) {
      final unread = inbox.unread;
      return _CircleButton(
        label: 'Notifikasi',
        icon: 'bell',
        iconSize: 20,
        unread: unread > 0,
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => NotificationsScreen(inbox: inbox)),
        ),
      );
    },
  );
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.inbox});

  final NotificationInbox inbox;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _unreadOnly = false;
  bool _opening = false;

  Future<void> _open(WorkoutNotice notice) async {
    if (_opening) return;
    _opening = true;
    try {
      await widget.inbox.markRead([notice.id]);
      if (!mounted) return;
      switch (notice.kind) {
        case WorkoutNoticeKind.reminder:
          await Navigator.of(
            context,
          ).push<void>(MaterialPageRoute(builder: (_) => const PushupScreen()));
        case WorkoutNoticeKind.streak:
        case WorkoutNoticeKind.completed:
          await Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => const HistoryScreen()),
          );
        case WorkoutNoticeKind.tip:
          await showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(notice.title),
              content: Text(notice.message),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          );
      }
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final inbox = widget.inbox;
    final dark = AppColors.isDark(context);
    final foreground = dark ? AppColors.primaryText(context) : _ink;
    final secondary = dark
        ? AppColors.secondaryText(context)
        : const Color(0xFF62615D);
    final surface = AppColors.cardBackground(context);
    return Scaffold(
      backgroundColor: dark ? AppColors.background(context) : _paper,
      body: SafeArea(
        minimum: const EdgeInsets.only(top: 44),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: DefaultTextStyle.merge(
              style: TextStyle(fontFamily: 'PushXInter', color: foreground),
              child: ListenableBuilder(
                listenable: inbox,
                builder: (context, _) {
                  final items = inbox.items;
                  final unread = items.where((item) => !inbox.isRead(item.id));
                  final count = unread.length;
                  final visible = _unreadOnly ? unread : items;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                    children: [
                      Row(
                        children: [
                          _CircleButton(
                            label: 'Kembali',
                            icon: 'back',
                            iconSize: 22,
                            onTap: () => Navigator.maybePop(context),
                          ),
                          const Expanded(
                            child: Text(
                              'Notifikasi',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'PushXBricolage',
                                fontWeight: FontWeight.w700,
                                fontSize: 18,
                                height: 28 / 18,
                              ),
                            ),
                          ),
                          if (items.isNotEmpty)
                            _CircleButton(
                              label: 'Hapus semua',
                              icon: 'delete',
                              iconSize: 18,
                              onTap: () =>
                                  inbox.dismiss(items.map((item) => item.id)),
                            )
                          else
                            const SizedBox(width: 44),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Material(
                            color: surface,
                            shape: const StadiumBorder(),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Wrap(
                                spacing: 8,
                                children: [
                                  _filter(
                                    'Semua',
                                    false,
                                    foreground,
                                    secondary,
                                    dark,
                                  ),
                                  _filter(
                                    count == 0
                                        ? 'Belum dibaca'
                                        : 'Belum dibaca ($count)',
                                    true,
                                    foreground,
                                    secondary,
                                    dark,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (count > 0)
                            TextButton(
                              onPressed: () =>
                                  inbox.markRead(unread.map((item) => item.id)),
                              style: TextButton.styleFrom(
                                foregroundColor: dark
                                    ? const Color(0xFFFF8364)
                                    : const Color(0xFFBA421E),
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 40),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                textStyle: const TextStyle(
                                  fontFamily: 'PushXInter',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              child: const Text('Tandai dibaca'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (!inbox.loaded)
                        const Center(child: CircularProgressIndicator())
                      else if (visible.isEmpty)
                        _empty(surface, secondary)
                      else
                        for (final item in visible)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _noticeCard(
                              item,
                              dark,
                              surface,
                              foreground,
                              secondary,
                            ),
                          ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _filter(
    String label,
    bool unread,
    Color foreground,
    Color secondary,
    bool dark,
  ) {
    final selected = _unreadOnly == unread;
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? foreground : Colors.transparent,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => setState(() => _unreadOnly = unread),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? (dark ? _ink : Colors.white) : secondary,
                fontSize: 14,
                height: 20 / 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _noticeCard(
    WorkoutNotice notice,
    bool dark,
    Color surface,
    Color foreground,
    Color secondary,
  ) {
    final isRead = widget.inbox.isRead(notice.id);
    final (icon, circle, tint) = switch (notice.kind) {
      WorkoutNoticeKind.reminder => ('reminder', _ink, null),
      WorkoutNoticeKind.streak => (
        'streak',
        _orange.withValues(alpha: .10),
        null,
      ),
      WorkoutNoticeKind.completed => ('trophy', const Color(0xFFD7FF3C), null),
      WorkoutNoticeKind.tip => (
        'tip',
        dark ? const Color(0xFF2A2A2A) : _paper,
        dark ? foreground : null,
      ),
    };
    final border = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
    );
    return Material(
      color: isRead ? surface.withValues(alpha: dark ? .7 : .6) : surface,
      shape: border,
      child: InkWell(
        customBorder: border,
        onTap: () => _open(notice),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _IconBadge(icon: icon, color: circle, tint: tint),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notice.title,
                            style: TextStyle(
                              color: isRead ? secondary : foreground,
                              fontWeight: isRead
                                  ? FontWeight.w500
                                  : FontWeight.w600,
                              fontSize: 14,
                              height: 20 / 14,
                            ),
                          ),
                        ),
                        if (!isRead) ...[
                          const SizedBox(width: 8),
                          const _UnreadDot(),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      notice.message,
                      style: TextStyle(
                        color: secondary,
                        fontSize: 13,
                        height: 18 / 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      notice.date == null
                          ? 'Panduan WorkoutX'
                          : _dateLabel(notice.date!),
                      style: TextStyle(
                        color: secondary,
                        fontSize: 11,
                        height: 17 / 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empty(Color surface, Color secondary) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
    decoration: BoxDecoration(
      color: surface,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      children: [
        _IconBadge(
          icon: 'bell',
          color: AppColors.inputBackground(context),
          tint: secondary,
        ),
        const SizedBox(height: 16),
        const Text(
          'Semua sudah beres',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          _unreadOnly
              ? 'Tidak ada notifikasi yang belum dibaca.'
              : 'Belum ada notifikasi.',
          style: TextStyle(color: secondary, fontSize: 13),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );

  String _dateLabel(DateTime date) {
    final now = widget.inbox.currentTime;
    final today = DateTime.utc(now.year, now.month, now.day);
    final other = DateTime.utc(date.year, date.month, date.day);
    final days = today.difference(other).inDays;
    final elapsed = now.difference(date);
    if (days == 1) return 'Kemarin';
    if (days > 1) return '$days hari lalu';
    if (elapsed.inHours >= 1) return '${elapsed.inHours} jam lalu';
    if (elapsed.inMinutes >= 1) return '${elapsed.inMinutes} mnt lalu';
    return 'Baru saja';
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.label,
    required this.icon,
    required this.iconSize,
    required this.onTap,
    this.unread = false,
  });

  final String label;
  final String icon;
  final double iconSize;
  final VoidCallback onTap;
  final bool unread;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Material(
      color: AppColors.cardBackground(context),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(
          dimension: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Image.asset(
                'assets/notifications/$icon.png',
                width: iconSize,
                height: iconSize,
                color: AppColors.isDark(context)
                    ? AppColors.primaryText(context)
                    : null,
              ),
              if (unread)
                const Positioned(top: 12, right: 12, child: _UnreadDot()),
            ],
          ),
        ),
      ),
    ),
  );
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.color, this.tint});

  final String icon;
  final Color color;
  final Color? tint;

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    alignment: Alignment.center,
    child: Image.asset(
      'assets/notifications/$icon.png',
      width: 19,
      height: 19,
      color: tint,
    ),
  );
}

class _UnreadDot extends StatelessWidget {
  const _UnreadDot();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(color: _orange, shape: BoxShape.circle),
    child: SizedBox.square(dimension: 8),
  );
}

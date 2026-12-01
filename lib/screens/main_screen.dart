import 'package:flutter/material.dart';
import 'package:pushup/screens/home_screen.dart';
import 'package:pushup/screens/progress_screen.dart';
import 'package:pushup/screens/profile_screen.dart';
import 'package:pushup/screens/pushup_screen.dart';
import '../services/app_database.dart';
import '../services/notification_inbox.dart';
import '../utils/app_colors.dart';
import '../utils/motion.dart';
import '../utils/workout_plan.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key, required this.userId, required this.plan});

  final String userId;
  final WorkoutPlan plan;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;

  late final _inbox = NotificationInbox(
    accountId: widget.userId,
    plan: widget.plan,
    sessions: AppDatabase.watchSessions(widget.userId, limit: 100),
  );
  late final List<Widget> _pages = [
    HomeScreen(inbox: _inbox),
    const PushupScreen(),
    const ProgressScreen(),
    ProfileScreen(inbox: _inbox),
  ];

  @override
  void didUpdateWidget(covariant MainScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.plan.days != widget.plan.days ||
        oldWidget.plan.time != widget.plan.time) {
      _inbox.updatePlan(widget.plan);
    }
  }

  @override
  void dispose() {
    _inbox.dispose();
    super.dispose();
  }

  void _onItemTapped(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);

    return Scaffold(
      backgroundColor: AppColors.background(context),
      // Fade-through between tabs so switching never cuts abruptly.
      body: AnimatedSwitcher(
        duration: AppMotion.medium,
        switchInCurve: AppMotion.enter,
        switchOutCurve: AppMotion.exit,
        transitionBuilder: AppMotion.fadeThrough,
        layoutBuilder: AppMotion.topLayout,
        child: KeyedSubtree(
          key: ValueKey<int>(_selectedIndex),
          child: _pages[_selectedIndex],
        ),
      ),
      extendBody: true,
      bottomNavigationBar: Container(
        margin: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.cardBackground(context),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: AppColors.cardBorder(context), width: 1),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.5)
                  : Colors.black.withValues(alpha: 0.1),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: BottomNavigationBar(
            items: [
              _buildNavItem(
                context: context,
                icon: Icons.home_outlined,
                activeIcon: Icons.home_rounded,
                label: 'Home',
                index: 0,
              ),
              _buildNavItem(
                context: context,
                icon: Icons.fitness_center_outlined,
                activeIcon: Icons.fitness_center_rounded,
                label: 'Workout',
                index: 1,
              ),
              _buildNavItem(
                context: context,
                icon: Icons.insights_outlined,
                activeIcon: Icons.insights_rounded,
                label: 'Progress',
                index: 2,
              ),
              _buildNavItem(
                context: context,
                icon: Icons.person_outline_rounded,
                activeIcon: Icons.person_rounded,
                label: 'Profile',
                index: 3,
              ),
            ],
            currentIndex: _selectedIndex,
            onTap: _onItemTapped,
            backgroundColor: Colors.transparent,
            type: BottomNavigationBarType.fixed,
            selectedItemColor: isDark ? Colors.white : Colors.black,
            unselectedItemColor: AppColors.secondaryText(context),
            showSelectedLabels: true,
            showUnselectedLabels: true,
            selectedFontSize: 12,
            unselectedFontSize: 11,
            selectedLabelStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500),
            elevation: 0,
          ),
        ),
      ),
    );
  }

  BottomNavigationBarItem _buildNavItem({
    required BuildContext context,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required int index,
  }) {
    final isSelected = _selectedIndex == index;
    final isDark = AppColors.isDark(context);

    return BottomNavigationBarItem(
      icon: AnimatedContainer(
        duration: AppMotion.medium,
        curve: AppMotion.standard,
        padding: EdgeInsets.all(isSelected ? 12 : 8),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? Colors.white : Colors.black)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.3)
                        : Colors.black.withValues(alpha: 0.2),
                    blurRadius: 15,
                    spreadRadius: 2,
                  ),
                ]
              : [],
        ),
        child: AnimatedScale(
          scale: isSelected ? 1.08 : 1,
          duration: AppMotion.medium,
          curve: AppMotion.bounce,
          child: AnimatedSwitcher(
            duration: AppMotion.fast,
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            child: Icon(
              isSelected ? activeIcon : icon,
              key: ValueKey<bool>(isSelected),
              size: 24,
              color: isSelected
                  ? (isDark ? Colors.black : Colors.white)
                  : AppColors.secondaryText(context),
            ),
          ),
        ),
      ),
      label: label,
    );
  }
}

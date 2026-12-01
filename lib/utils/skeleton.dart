import 'package:flutter/material.dart';

import 'app_colors.dart';

class SkeletonLoading extends StatelessWidget {
  const SkeletonLoading({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(label: label, child: child);
  }
}

class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({
    super.key,
    required this.height,
    this.width = double.infinity,
    this.radius = 8,
    this.color,
  });

  final double height;
  final double width;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: width,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color ?? AppColors.cardBorder(context),
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: child,
    );
  }
}

class SkeletonRows extends StatelessWidget {
  const SkeletonRows({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var index = 0; index < count; index++) ...[
          if (index > 0) const SizedBox(height: 12),
          const SkeletonCard(
            child: Row(
              children: [
                SkeletonBlock(width: 40, height: 40, radius: 14),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FractionallySizedBox(
                        widthFactor: 0.72,
                        child: SkeletonBlock(height: 14),
                      ),
                      SizedBox(height: 8),
                      FractionallySizedBox(
                        widthFactor: 0.48,
                        child: SkeletonBlock(height: 10),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 12),
                SkeletonBlock(width: 32, height: 14),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class SkeletonStats extends StatelessWidget {
  const SkeletonStats({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var index = 0; index < count; index++) ...[
          if (index > 0) const SizedBox(width: 12),
          const Expanded(
            child: SkeletonCard(
              child: Column(
                children: [
                  SkeletonBlock(width: 30, height: 30, radius: 10),
                  SizedBox(height: 12),
                  SkeletonBlock(width: 44, height: 20),
                  SizedBox(height: 8),
                  SkeletonBlock(width: 54, height: 10),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class SkeletonChart extends StatelessWidget {
  const SkeletonChart({super.key, this.height = 130});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final fraction in [0.35, 0.6, 0.48, 0.8, 0.63, 0.92, 0.74])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FractionallySizedBox(
                  heightFactor: fraction,
                  alignment: Alignment.bottomCenter,
                  child: const SkeletonBlock(
                    height: double.infinity,
                    radius: 5,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

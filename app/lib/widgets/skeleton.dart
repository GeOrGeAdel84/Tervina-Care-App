import 'package:flutter/material.dart';

/// Shimmer loading placeholders. They replace spinners on the main screens:
/// the page shape shows at once and a soft light sweeps across it until data arrives.
class Shimmer extends StatefulWidget {
  final Widget child;
  const Shimmer({super.key, required this.child});
  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? const Color(0xFF1E2A44) : const Color(0xFFE3EAF3);
    final glow = dark ? const Color(0xFF2E3E62) : const Color(0xFFF4F8FC);
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (r) => LinearGradient(
            colors: [base, glow, base],
            stops: const [0.25, 0.5, 0.75],
            begin: Alignment(-1.5 + _c.value * 3, -0.3),
            end: Alignment(-0.5 + _c.value * 3, 0.3),
          ).createShader(r),
          child: child,
        ),
      ),
    );
  }
}

/// A plain rounded block. Always place it inside a [Shimmer] (or [SkeletonList]).
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  const SkeletonBox({super.key, this.width, this.height = 16, this.radius = 8});
  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius)),
      );
}

/// Card-shaped rows, used for lists (orders, customers, prices).
class SkeletonList extends StatelessWidget {
  final int count;
  final double itemHeight;
  const SkeletonList({super.key, this.count = 6, this.itemHeight = 84});
  @override
  Widget build(BuildContext context) => Shimmer(
        child: ListView.separated(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          itemCount: count,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (_, __) => SkeletonBox(height: itemHeight, radius: 18),
        ),
      );
}

/// Two-column grid of blocks (the home service cards).
class SkeletonGrid extends StatelessWidget {
  final int rows;
  const SkeletonGrid({super.key, this.rows = 3});
  @override
  Widget build(BuildContext context) => Shimmer(
        child: Column(children: [
          for (var i = 0; i < rows; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(children: [
              const Expanded(child: AspectRatio(aspectRatio: 1.05, child: SkeletonBox(height: double.infinity, radius: 18))),
              const SizedBox(width: 12),
              const Expanded(child: AspectRatio(aspectRatio: 1.05, child: SkeletonBox(height: double.infinity, radius: 18))),
            ]),
          ],
        ]),
      );
}

/// Wide image-card rows (a category's services).
class SkeletonCards extends StatelessWidget {
  final int count;
  const SkeletonCards({super.key, this.count = 3});
  @override
  Widget build(BuildContext context) => Shimmer(
        child: Column(children: [
          for (var i = 0; i < count; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: AspectRatio(aspectRatio: 1.6, child: SkeletonBox(height: double.infinity, radius: 18)),
            ),
        ]),
      );
}

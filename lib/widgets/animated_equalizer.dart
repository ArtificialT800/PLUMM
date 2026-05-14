import 'package:plumm/theme.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class AnimatedEqualizer extends StatefulWidget {
  const AnimatedEqualizer({super.key});

  @override
  State<AnimatedEqualizer> createState() => _AnimatedEqualizerState();
}

class _AnimatedEqualizerState extends State<AnimatedEqualizer> with TickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _bar1;
  late Animation<double> _bar2;
  late Animation<double> _bar3;
  PlayerController? _playerController;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _bar1 = Tween(begin: 0.3, end: 1.0).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
    _bar2 = Tween(begin: 1.0, end: 0.3).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine));
    _bar3 = Tween(begin: 0.6, end: 0.9).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOutCubic));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = context.read<PlayerController>();
    if (controller != _playerController) {
      _playerController?.removeListener(_onPlaybackChanged);
      _playerController = controller;
      _playerController!.addListener(_onPlaybackChanged);
      _onPlaybackChanged();
    }
  }

  void _onPlaybackChanged() {
    if (!mounted) return;
    final isPlaying = _playerController?.isPlaying ?? false;
    if (isPlaying) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
    } else {
      if (_controller.isAnimating) _controller.stop();
    }
  }

  @override
  void dispose() {
    _playerController?.removeListener(_onPlaybackChanged);
    _controller.dispose();
    super.dispose();
  }

  Widget _bar(Animation<double> anim) {
    return AnimatedBuilder(
      animation: anim,
      builder: (context, _) => Container(
        width: 3,
        height: 16 * anim.value,
        decoration: BoxDecoration(
          color: AppTheme.primary,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _bar(_bar1),
        const SizedBox(width: 2),
        _bar(_bar2),
        const SizedBox(width: 2),
        _bar(_bar3),
      ],
    );
  }
}
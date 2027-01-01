import 'package:plumm/theme.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// Playback position slider. It seeks once, when the drag ends.
class SeekBar extends StatefulWidget {
  final bool showTimes;

  const SeekBar({super.key, this.showTimes = true});

  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final position = context.select<PlayerController, int>((c) => c.position.inSeconds);
    final duration = context.select<PlayerController, int>((c) => c.duration.inSeconds);
    final controller = context.read<PlayerController>();
    final max = duration < 1 ? 1.0 : duration.toDouble();
    final value = (_dragValue ?? position.toDouble()).clamp(0.0, max);
    const timeStyle = TextStyle(fontSize: 12, color: Colors.white38);

    // Kept out of keyboard focus so the arrow keys always seek and never move a slider.
    final slider = ExcludeFocus(
      child: SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 4,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
          activeTrackColor: AppTheme.primary,
          inactiveTrackColor: Colors.white12,
          thumbColor: AppTheme.secondary,
        ),
        child: Slider(
          value: value,
          max: max,
          onChanged: duration > 0 ? (v) => setState(() => _dragValue = v) : null,
          onChangeEnd: (v) async {
            await controller.seekTo(Duration(seconds: v.toInt()));
            if (mounted) setState(() => _dragValue = null);
          },
        ),
      ),
    );

    if (!widget.showTimes) return SizedBox(height: 24, child: slider);

    return Row(
      children: [
        SizedBox(width: 44, child: Text(controller.format(Duration(seconds: value.toInt())), style: timeStyle, textAlign: TextAlign.right)),
        Expanded(child: SizedBox(height: 24, child: slider)),
        SizedBox(width: 44, child: Text(controller.format(Duration(seconds: duration)), style: timeStyle)),
      ],
    );
  }
}
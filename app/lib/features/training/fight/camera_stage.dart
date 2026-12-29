import 'package:material_ui/material_ui.dart';

import '../camera/pose_source.dart';
import '../motion/exercise.dart';
import '../motion/phone_turn.dart';
import '../motion/pose.dart';
import 'fight_colors.dart';
import 'fight_painters.dart';

/// Hochkant oder quer: merkt sich die Lage des Handys und dreht die Oberfläche.
///
/// Die App bleibt für das System hochkant und dreht Bild und Anzeige selbst. So
/// klappt es auch mit gesperrter Bildschirmdrehung. Hat der Browser schon ins
/// Querformat gedreht, bleibt nichts zu tun.
mixin PhoneTurn<T extends StatefulWidget> on State<T> {
  PoseSource get source;
  Exercise get exercise;

  late int _wanted = exercise.landscape ? 90 : 0;
  late bool _auto = exercise.landscape;
  final _finder = PhoneTurnFinder();

  int _turn = 0;
  bool canTurn = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    canTurn = size.height > size.width;
    _apply();
  }

  void _apply() {
    _turn = canTurn ? _wanted : 0;
    source.turn(_turn);
  }

  /// Mitten im Kampf ist eine andere Übung dran: Lage neu vorgeben.
  void turnForExercise() {
    _wanted = exercise.landscape ? 90 : 0;
    _auto = exercise.landscape;
    _apply();
  }

  /// Von Hand weiterdrehen: hochkant, quer, andersherum quer.
  void turnPhone() => setState(() {
    _auto = false;
    _wanted = switch (_wanted) {
      0 => 90,
      90 => 270,
      _ => 0,
    };
    _apply();
  });

  /// Dreht von selbst, wenn die Haltung zeigt, dass das Bild falsch herum liegt.
  void checkTurn(PoseFrame frame) {
    if (!_auto || !canTurn) return;
    final next = _finder.onFrame(frame, _turn, exercise.missingTurn);
    if (next == null) return;
    _wanted = next;
    _apply();
  }

  Widget turned(Widget child) => _turn == 0
      ? child
      : RotatedBox(
          quarterTurns: _turn ~/ 90,
          child: Builder(
            builder: (context) => MediaQuery(
              data: _rotate(MediaQuery.of(context), _turn),
              child: child,
            ),
          ),
        );

  static MediaQueryData _rotate(MediaQueryData data, int turn) {
    EdgeInsets side(EdgeInsets e) => turn == 90
        ? EdgeInsets.fromLTRB(e.top, e.right, e.bottom, e.left)
        : EdgeInsets.fromLTRB(e.bottom, e.left, e.top, e.right);
    return data.copyWith(
      size: data.size.flipped,
      padding: side(data.padding),
      viewPadding: side(data.viewPadding),
      viewInsets: side(data.viewInsets),
    );
  }
}

/// Kamerabild mit Skelett, darüber [overlay] und daneben oder darunter [track].
class CameraStage extends StatelessWidget {
  const CameraStage({
    super.key,
    required this.source,
    required this.exercise,
    required this.pose,
    required this.depth,
    required this.outline,
    required this.overlay,
    required this.track,
    this.duel = false,
  });

  final PoseSource source;
  final Exercise exercise;
  final Pose? pose;
  final double depth;

  /// Aufstellhilfe: `true` steht richtig, `null` blendet sie aus.
  final bool? outline;
  final Widget overlay;
  final TrackPainter track;

  /// Kleines Kamerabild, damit daneben Platz für den Gegner ist. Die Erkennung
  /// rechnet immer mit dem ganzen Bild.
  final bool duel;

  static const edge = 12.0, heroHeight = 64.0, topHeight = 52.0;

  /// Lage des kleinen Kamerabilds: quer rechts unter der Uhr, hochkant unter
  /// dem Gegner.
  static Rect duelPicture(Size area, EdgeInsets padding, double aspect) {
    final wide = area.width > area.height;
    final inner = padding.deflateRect(Offset.zero & area).deflate(edge);
    final room = wide
        ? Rect.fromLTRB(
            inner.left + inner.width * .4,
            padding.top + topHeight,
            inner.right,
            inner.bottom - heroHeight,
          )
        : Rect.fromLTRB(
            inner.left,
            padding.top + (area.height * .33).clamp(130, 230),
            inner.right,
            inner.bottom - heroHeight,
          );
    return (wide ? Alignment.topRight : Alignment.topCenter).inscribe(
      applyBoxFit(BoxFit.contain, Size(aspect, 1), room.size).destination,
      room,
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width > size.height;
    final picture = Stack(
      fit: StackFit.expand,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final area = box.biggest;
            return Stack(
              children: [
                AnimatedPositioned.fromRect(
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeInOut,
                  rect: duel
                      ? duelPicture(
                          area,
                          MediaQuery.paddingOf(context),
                          source.aspect,
                        )
                      : Alignment.center.inscribe(
                          applyBoxFit(
                            BoxFit.contain,
                            Size(source.aspect, 1),
                            area,
                          ).destination,
                          Offset.zero & area,
                        ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      source.buildPreview(),
                      if (outline case final good?)
                        CustomPaint(
                          painter: switch (exercise) {
                            Pushup() => PlankPainter(good: good),
                            Situp() => PlankPainter.lying(good: good),
                            _ => OutlinePainter(good: good),
                          },
                        ),
                      CustomPaint(
                        painter: SkeletonPainter(pose: pose, depth: depth),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        overlay,
      ],
    );
    final panel = ColoredBox(
      color: FightColors.panel,
      child: SafeArea(
        top: wide,
        left: !wide,
        child: SizedBox(
          // Quer liegt das Handy meist am Boden und wird von dort aus gelesen.
          width: wide
              ? (size.width * .36).clamp(230.0, 340.0)
              : double.infinity,
          height: wide
              ? double.infinity
              : size.height < 720
              ? 130
              : 170,
          child: CustomPaint(painter: wide ? track.enlarged : track),
        ),
      ),
    );
    return Flex(
      direction: wide ? Axis.horizontal : Axis.vertical,
      children: [
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeRight: wide,
            child: picture,
          ),
        ),
        panel,
      ],
    );
  }
}

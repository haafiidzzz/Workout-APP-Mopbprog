import 'package:flutter_test/flutter_test.dart';
import 'package:pushup/services/pose/body_pose.dart';
import 'package:pushup/services/pose/pose_overlay.dart';

const _wrist = BodyLandmark.leftWrist;

BodyPose _pose(double x, int time, {bool visible = true, double aspect = 1}) =>
    BodyPose.fromMap(
      {_wrist: PosePoint(x: x, y: .4, visibility: visible ? 1 : .3)},
      timestampMs: time,
      aspectRatio: aspect,
    );

void main() {
  test('the overlay settles small jitter and follows a fast movement', () {
    final overlay = PoseOverlay();
    addTearDown(overlay.dispose);
    for (var i = 0; i < 8; i++) {
      overlay.update(_pose(.5, 33 * i));
    }
    final raw = _pose(.51, 264);
    overlay.update(raw);
    expect(overlay.value![_wrist].x, inExclusiveRange(.5, .505));
    expect(raw[_wrist].x, .51);

    overlay.update(_pose(.8, 297));
    final first = overlay.value![_wrist].x;
    expect(first, inExclusiveRange(.68, .8));
    overlay.update(_pose(.8, 330));
    expect(overlay.value![_wrist].x, greaterThan(first));
  });

  test('a hidden joint is removed and returns at its new position', () {
    final overlay = PoseOverlay();
    addTearDown(overlay.dispose);
    overlay.update(_pose(.3, 0));
    overlay.update(_pose(.9, 33, visible: false));
    expect(overlay.value!.isVisible(_wrist), isFalse);
    overlay.update(_pose(.7, 66));
    expect(overlay.value!.isVisible(_wrist), isTrue);
    expect(overlay.value![_wrist].x, .7);
  });

  test('pose loss, a long gap, or rotation resets overlay smoothing', () {
    final overlay = PoseOverlay();
    addTearDown(overlay.dispose);
    overlay.update(_pose(.25, 0));
    overlay.update(null);
    expect(overlay.value, isNull);
    overlay.update(_pose(.6, 66));
    expect(overlay.value![_wrist].x, .6);
    overlay.update(_pose(.4, 700));
    expect(overlay.value![_wrist].x, .4);
    overlay.update(_pose(.8, 733, aspect: 1.5));
    expect(overlay.value![_wrist].x, .8);
  });
}

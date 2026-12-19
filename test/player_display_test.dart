import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karaoke_app/core/services/karaoke_media_controller.dart';
import 'package:karaoke_app/models/song_model.dart';
import 'package:karaoke_app/screens/user/widgets/player_display.dart';

class _FixedRatioController extends KaraokeMediaController {
  _FixedRatioController(this.ratio) : super(isTestMode: true);

  final double ratio;

  @override
  double? get videoAspectRatio => ratio;
}

void main() {
  const song = SongModel(
    songid: 1,
    songtitle: 'Lagu Uji',
    songsinger: '1',
    songurl: '',
    songcategory: 1,
  );

  testWidgets('ukuran player tetap 4:3 untuk berbagai rasio video', (
    tester,
  ) async {
    for (final ratio in [16 / 9, 4 / 3, 9 / 16]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 320,
                child: PlayerDisplay(
                  song: song,
                  isPlaying: false,
                  mediaController: _FixedRatioController(ratio),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final size = tester.getSize(find.byType(PlayerDisplay));
      expect(size.width, 320);
      expect(size.height, closeTo(320 * 3 / 4, 0.01));
    }
  });
}

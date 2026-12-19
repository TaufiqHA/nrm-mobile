import 'package:flutter_test/flutter_test.dart';
import 'package:karaoke_app/models/song_model.dart';

void main() {
  test('song model parses separate Musik Lirik Not media', () {
    final song = SongModel.fromJson({
      'songid': 10,
      'songtitle': 'Lagu Buku Merah',
      'songsinger': '1',
      'songurl': 'https://cdn.example/audio.mp3',
      'songvideourl': 'https://cdn.example/video.mp4',
      'songyoutubeurl': 'https://www.youtube.com/watch?v=main1234567',
      'songyoutubeurl_not': 'https://www.youtube.com/watch?v=not12345678',
      'songurl_not': 'https://cdn.example/not/audio.mp3',
      'songvideourl_not': 'https://cdn.example/not/video.mp4',
      'songcategory': 1,
    });

    expect(
      song.songyoutubeurlNot,
      'https://www.youtube.com/watch?v=not12345678',
    );
    expect(song.songurlNot, 'https://cdn.example/not/audio.mp3');
    expect(song.songvideourlNot, 'https://cdn.example/not/video.mp4');
    expect(song.hasMusikLirikNotMedia, isTrue);

    final notVersion = song.asMusikLirikNotVersion();
    expect(notVersion.songyoutubeurl, song.songyoutubeurlNot);
    expect(notVersion.songurl, song.songurlNot);
    expect(notVersion.songvideourl, song.songvideourlNot);
    expect(song.songyoutubeurl, 'https://www.youtube.com/watch?v=main1234567');
  });
}

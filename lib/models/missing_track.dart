class MissingTrack {
  final int? id;
  final String title;
  final String artist;
  // Where the track sat in the imported list, so a later match lands there.
  final int addedAt;

  const MissingTrack({this.id, required this.title, required this.artist, required this.addedAt});
}
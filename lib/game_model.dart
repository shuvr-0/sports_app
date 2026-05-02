class Game {
  final String id;
  final String homeTeam;
  final String awayTeam;
  final int homeScore;
  final int awayScore;
  final String status; // e.g., 'LIVE', 'SCHEDULED', 'FINISHED'
  final String gameTime;
  final String? videoUrl;

  Game({
    required this.id,
    required this.homeTeam,
    required this.awayTeam,
    required this.homeScore,
    required this.awayScore,
    required this.status,
    required this.gameTime,
    this.videoUrl,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'homeTeam': homeTeam,
      'awayTeam': awayTeam,
      'homeScore': homeScore,
      'awayScore': awayScore,
      'status': status,
      'gameTime': gameTime,
      'videoUrl': videoUrl,
    };
  }

  factory Game.fromJson(Map<String, dynamic> json) {
    return Game(
      id: json['id'] ?? '',
      homeTeam: json['homeTeam'],
      awayTeam: json['awayTeam'],
      homeScore: json['homeScore'],
      awayScore: json['awayScore'],
      status: json['status'],
      gameTime: json['gameTime'],
      videoUrl: json['videoUrl'],
    );
  }
}

class TeamRanking {
  final int rank;
  final String teamName;
  final int wins;
  final int losses;
  final double winPercentage;
  final String streak;
  final String? city;
  final String? arena;
  final String? founded;
  final String? coach;

  TeamRanking({
    required this.rank,
    required this.teamName,
    this.city,
    this.arena,
    this.founded,
    this.coach,
    required this.wins,
    required this.losses,
    required this.winPercentage,
    required this.streak,
  });

  factory TeamRanking.fromJson(Map<String, dynamic> json) {
    return TeamRanking(
      rank: json['rank'],
      teamName: json['teamName'],
      city: json['city'],
      arena: json['arena'],
      founded: json['founded'],
      coach: json['coach'],
      wins: json['wins'],
      losses: json['losses'],
      winPercentage: json['winPercentage'].toDouble(),
      streak: json['streak'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'rank': rank,
      'teamName': teamName,
      'wins': wins,
      'losses': losses,
      'winPercentage': winPercentage,
      'streak': streak,
    };
  }
}

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:untitled/game_model.dart';
import 'package:untitled/rankings_model.dart';

class ApiNetworkService {
  Future<List<TeamRanking>> fetchRankings() async {
    try {
      await Future.delayed(const Duration(milliseconds: 800));
      
      final List<TeamRanking> rankings = [
        TeamRanking(
            rank: 1,
            teamName: 'Celtics',
            wins: 45,
            losses: 12,
            winPercentage: 0.789,
            streak: 'W8',
            city: 'Boston',
            arena: 'TD Garden',
            founded: '1946',
            coach: 'Joe Mazzulla'),
        TeamRanking(
            rank: 2,
            teamName: 'Nuggets',
            wins: 42,
            losses: 15,
            winPercentage: 0.737,
            streak: 'W3',
            city: 'Denver',
            arena: 'Ball Arena',
            founded: '1967',
            coach: 'Michael Malone'),
        TeamRanking(
            rank: 3,
            teamName: 'Thunder',
            wins: 41,
            losses: 17,
            winPercentage: 0.707,
            streak: 'L1',
            city: 'Oklahoma City',
            arena: 'Paycom Center',
            founded: '1967',
            coach: 'Mark Daigneault'),
        TeamRanking(
            rank: 4,
            teamName: 'Bucks',
            wins: 39,
            losses: 21,
            winPercentage: 0.650,
            streak: 'W2',
            city: 'Milwaukee',
            arena: 'Fiserv Forum',
            founded: '1968',
            coach: 'Doc Rivers'),
        TeamRanking(
            rank: 5,
            teamName: 'Clippers',
            wins: 37,
            losses: 20,
            winPercentage: 0.649,
            streak: 'L2',
            city: 'Los Angeles',
            arena: 'Crypto.com Arena',
            founded: '1970',
            coach: 'Tyronn Lue'),
      ];

      return rankings;
    } catch (e) {
      debugPrint('[API_ERROR] Rankings fetch failed: $e');
      rethrow;
    }
  }

  Future<List<Game>> fetchLiveGames() async {
    try {
      await Future.delayed(const Duration(seconds: 1));

      final List<Game> games = [
        Game(
          id: '1',
          homeTeam: 'Lakers',
          awayTeam: 'Warriors',
          homeScore: 102,
          awayScore: 98,
          status: 'LIVE',
          gameTime: 'Q4 2:30',
          videoUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ', // Sample highlight
        ),
        Game(
          id: '2',
          homeTeam: 'Bulls',
          awayTeam: 'Celtics',
          homeScore: 85,
          awayScore: 92,
          status: 'LIVE',
          gameTime: 'Q3 5:15',
        ),
        Game(
          id: '3',
          homeTeam: 'Suns',
          awayTeam: 'Nets',
          homeScore: 0,
          awayScore: 0,
          status: 'SCHEDULED',
          gameTime: '8:00 PM',
        ),
      ];

      debugPrint('[API_SUCCESS] Fetched ${games.length} games');
      return games;
    } catch (e) {
      debugPrint('[API_ERROR] $e');
      rethrow;
    }
  }

  Future<List<Game>> fetchGamesByWeek(String week) async {
    try {
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (week == 'WEEK 3') {
        return [];
      }

      return [
        Game(
          id: '4',
          homeTeam: 'Heat',
          awayTeam: 'Bucks',
          homeScore: 0,
          awayScore: 0,
          status: 'SCHEDULED',
          gameTime: 'Monday, 7:00 PM',
        ),
        Game(
          id: '5',
          homeTeam: 'Clippers',
          awayTeam: 'Nuggets',
          homeScore: 0,
          awayScore: 0,
          status: 'SCHEDULED',
          gameTime: 'Tuesday, 8:30 PM',
        ),
      ];
    } catch (e) {
      debugPrint('[API_ERROR] $e');
      rethrow;
    }
  }

  Future<void> testApiOutput() async {
    try {
      final games = await fetchLiveGames();
      final jsonOutput = jsonEncode(games.map((g) => g.toJson()).toList());
      debugPrint('--- RAW JSON OUTPUT ---');
      debugPrint(jsonOutput);
      debugPrint('-----------------------');
    } catch (e) {
      debugPrint('[API_TEST_ERROR] $e');
    }
  }
}

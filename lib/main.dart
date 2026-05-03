import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:untitled/theme.dart';
import 'package:untitled/api_service.dart';
import 'package:untitled/game_model.dart';
import 'package:untitled/notification_service.dart';
import 'package:untitled/chat_room_view.dart';
import 'package:untitled/role_selection_view.dart';
import 'package:untitled/admin_login_view.dart';
import 'package:untitled/admin_dashboard_view.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

import 'package:untitled/firebase_options.dart';

/// ---------------------------------------------------------------------------
/// ENTRY POINT
/// ---------------------------------------------------------------------------
void main() async {
  try {
    WidgetsFlutterBinding.ensureInitialized();
    
    // Initialize Firebase with platform-specific options
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      // Enable offline persistence for Cloud Firestore
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
    }
    
    // Initialize Local & Push Notifications
    final notificationService = NotificationService();
    await notificationService.initialize();

    runApp(const MyApp());
  } catch (e, stackTrace) {
    debugPrint('********************************');
    debugPrint('[APP_INIT_ERROR] $e');
    debugPrint('Note: If this is [core/no-app], ensure your Firebase keys in firebase_options.dart are valid.');
    debugPrint('********************************');
    debugPrint(stackTrace.toString());

    // Fallback to run app even if Firebase fails for now (prevents black screen)
    runApp(const MyApp());
  }
}

/// ---------------------------------------------------------------------------
/// APP CONFIGURATION & ROUTING
/// ---------------------------------------------------------------------------
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Geometric Dark Sports',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      initialRoute: '/',
      routes: {
        '/': (context) => const RoleSelectionView(),
        '/main': (context) => const MainScreen(),
        '/admin_login': (context) => const AdminLoginView(),
        '/admin_dashboard': (context) => const AdminDashboardView(),
      },
    );
  }
}

/// ---------------------------------------------------------------------------
/// MAIN NAVIGATION SCREEN (Bottom Navigation Container)
/// ---------------------------------------------------------------------------
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  final ApiNetworkService _apiService = ApiNetworkService();

  @override
  void initState() {
    super.initState();
    _apiService.testApiOutput();
  }

  // List of views accessible via BottomNavigationBar
  final List<Widget> _pages = [
    const HomeView(),
    const ScheduleView(),
    const ForumsView(),
    const RankingsView(),
    const ProfilesView(),
  ];

  void _onTap(int index) {
    debugPrint('[NAV_TRACE] User navigated to index: $index');
    setState(() {
      _currentIndex = index;
    });
  }

  // Custom Geometric Bottom Navigation Bar
  Widget _buildBottomNavigationBar() {
    return Container(
      height: 80,
      color: AppColors.background,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(5, (index) {
          final isSelected = _currentIndex == index;
          final icons = [Icons.home, Icons.calendar_today, Icons.forum, Icons.leaderboard, Icons.person];
          return GestureDetector(
            onTap: () => _onTap(index),
            child: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.highlightGreen : AppColors.surface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icons[index],
                color: isSelected ? Colors.black : Colors.white24,
              ),
            ),
          );
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_currentIndex],
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }
}

/// ---------------------------------------------------------------------------
/// HOME VIEW: Live Score Feed & Upcoming Games
/// ---------------------------------------------------------------------------
class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('COURT SIDE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 16)),
        // Connectivity Status Indicator in AppBar bottom
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: StreamBuilder<Object>(
            stream: Stream.periodic(const Duration(seconds: 5)).asyncMap((_) async {
              try {
                await FirebaseFirestore.instance.collection('live_game').doc('current').get(const GetOptions(source: Source.server));
                return true;
              } catch (e) {
                return e.toString();
              }
            }),
            builder: (context, snapshot) {
              final status = snapshot.data;
              if (status == true) return const SizedBox.shrink();
              
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LinearProgressIndicator(
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.redAccent.withValues(alpha: 0.5)),
                    minHeight: 2,
                  ),
                  if (status is String)
                    Container(
                      color: Colors.redAccent.withValues(alpha: 0.1),
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      width: double.infinity,
                      child: Text(
                        'Connection: $status',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent, fontSize: 8),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              children: const [
                Icon(Icons.notifications_none, color: Colors.white54),
                SizedBox(width: 16),
                CircleAvatar(radius: 14, backgroundColor: Colors.white10, child: Icon(Icons.person, size: 16, color: Colors.white24)),
              ],
            ),
          )
        ],
      ),
      body: _buildHomeContent(context),
    );
  }

  // Real-time Firestore stream for the current featured live game
  Widget _buildHomeContent(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('live_game').doc('current').snapshots(),
      builder: (context, liveSnapshot) {
        if (liveSnapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, color: Colors.redAccent, size: 40),
                  const SizedBox(height: 16),
                  Text('Database Connection Error:\n${liveSnapshot.error}', 
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 20),
                  const Text('Ensure "Firestore Database" is enabled in Firebase Console.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.highlightGreen, fontSize: 11, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          );
        }
        
        if (liveSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: AppColors.highlightGreen));
        }

        Game? featuredGame;
        if (liveSnapshot.hasData && liveSnapshot.data!.exists) {
          final data = liveSnapshot.data!.data() as Map<String, dynamic>;
          featuredGame = Game(
            id: 'current',
            homeTeam: data['homeTeam'] ?? 'TBD',
            awayTeam: data['awayTeam'] ?? 'TBD',
            homeScore: data['homeScore'] ?? 0,
            awayScore: data['awayScore'] ?? 0,
            status: (data['clock'] == 'FINAL') ? 'FINISHED' : 'LIVE',
            gameTime: data['clock'] ?? 'LIVE',
          );
        }

        return SingleChildScrollView(
          child: Column(
            children: [
              if (featuredGame != null) _buildMatchSummaryHeader(context, featuredGame),
              const SizedBox(height: 16),
              _buildSectionHeader('LIVE MATCHES'),
              if (featuredGame != null) 
                _buildGeometricMatchList([featuredGame], featuredGame)
              else 
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Text('Waiting for Admin to start game...', style: TextStyle(color: Colors.white24)),
                ),
              const SizedBox(height: 16),
              _buildSectionHeader('UPCOMING'),
              _buildUpcomingDynamicList(),
              const SizedBox(height: 16),
              _buildBottomActionButton(),
            ],
          ),
        );
      },
    );
  }

  // Fetches next 3 scheduled games from Firestore
  Widget _buildUpcomingDynamicList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('schedule').orderBy('timestamp', descending: true).limit(3).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError || !snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text('No upcoming games', style: TextStyle(color: Colors.white24, fontSize: 12)),
          );
        }

        return Column(
          children: snapshot.data!.docs.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today, color: AppColors.accentOrange, size: 16),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${data['homeTeam']} vs ${data['awayTeam']}',
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                  ),
                  Text(
                    data['dateTime'] ?? '',
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }

  // Hero section for the live game with geometric background and score animations
  Widget _buildMatchSummaryHeader(BuildContext context, Game game) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatRoomView(title: '${game.homeTeam} vs ${game.awayTeam}', matchId: game.id),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.all(16),
        height: 220,
        child: Stack(
          children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  color: AppColors.surface,
                  child: CustomPaint(painter: _GeometricPainter()),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.highlightGreen.withValues(alpha: 0.2), width: 2),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black.withValues(alpha: 0.4)],
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withValues(alpha: 0.1),
                          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
                        ),
                        child: Row(
                          children: [
                            Container(width: 6, height: 6, decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle)),
                            const SizedBox(width: 8),
                            Text(game.status, style: const TextStyle(color: Colors.redAccent, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 2)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildTeamBox(game.homeTeam),
                      _buildAnimatedScore(game.homeScore, game.awayScore),
                      _buildTeamBox(game.awayTeam),
                    ],
                  ),
                  const Spacer(),
                  Text(game.gameTime.toUpperCase(), style: const TextStyle(color: AppColors.highlightGreen, fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Score digits that pop/fade when they change
  Widget _buildAnimatedScore(int home, int away) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: FadeTransition(opacity: animation, child: child)),
              child: Text('$home', key: ValueKey(home), style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -2)),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(':', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w300, color: AppColors.highlightGreen)),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: FadeTransition(opacity: animation, child: child)),
              child: Text('$away', key: ValueKey(away), style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -2)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTeamBox(String teamName) {
    return Column(
      children: [
        Container(
          width: 60, height: 60,
          decoration: BoxDecoration(color: AppColors.accentBlue.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(12)),
          child: Center(child: Text(teamName.isNotEmpty ? teamName.substring(0, 1) : '?', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold))),
        ),
        const SizedBox(height: 8),
        Text(teamName, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Container(height: 16, width: 4, decoration: BoxDecoration(color: AppColors.highlightGreen, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        ],
      ),
    );
  }

  Widget _buildGeometricMatchList(List<Game> games, Game featuredOverride) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: games.length,
      itemBuilder: (context, index) {
        final game = (index == 0) ? featuredOverride : games[index];
        return GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => ChatRoomView(title: '${game.homeTeam} vs ${game.awayTeam}', matchId: game.id))),
          child: Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
            ),
            child: Row(
              children: [
                CircleAvatar(radius: 20, backgroundColor: AppColors.accentBlue.withValues(alpha: 0.2), child: Text(game.homeTeam.isNotEmpty ? game.homeTeam.substring(0, 1) : '?', style: const TextStyle(color: Colors.white, fontSize: 12))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${game.homeTeam} vs ${game.awayTeam}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(game.status == 'LIVE' ? '${game.homeScore} - ${game.awayScore} (${game.gameTime})' : game.gameTime, style: TextStyle(color: game.status == 'LIVE' ? AppColors.highlightGreen : Colors.white38, fontSize: 12)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white24),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomActionButton() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      height: 56, width: double.infinity,
      decoration: BoxDecoration(color: AppColors.highlightGreen, borderRadius: BorderRadius.circular(12)),
      child: const Center(child: Text('EXPLORE ALL STATS', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, letterSpacing: 1.2))),
    );
  }
}

/// ---------------------------------------------------------------------------
/// SCHEDULE VIEW: League Calendar
/// ---------------------------------------------------------------------------
class ScheduleView extends StatefulWidget {
  const ScheduleView({super.key});

  @override
  State<ScheduleView> createState() => _ScheduleViewState();
}

class _ScheduleViewState extends State<ScheduleView> {
  final List<String> _weeks = ['WEEK 1', 'WEEK 2', 'WEEK 3'];
  String _selectedWeek = 'WEEK 1';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SCHEDULE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 16))),
      body: Column(
        children: [
          _buildHorizontalFilter(),
          Expanded(child: _buildScheduleList()),
        ],
      ),
    );
  }

  Widget _buildHorizontalFilter() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: _weeks.map((week) {
          final isSelected = week == _selectedWeek;
          return GestureDetector(
            onTap: () => setState(() => _selectedWeek = week),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.accentBlue : AppColors.surface.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: isSelected ? Colors.white24 : Colors.transparent),
              ),
              child: Text(week, style: TextStyle(color: isSelected ? Colors.white : Colors.white24, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
            ),
          );
        }).toList(),
      ),
    );
  }

  // List of all scheduled games from Firestore
  Widget _buildScheduleList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('schedule').orderBy('timestamp', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('Schedule Error', style: TextStyle(color: Colors.redAccent)));
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: AppColors.highlightGreen));

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) return const Center(child: Text('No games scheduled', style: TextStyle(color: Colors.white24)));

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final homeTeam = data['homeTeam'] ?? 'TBD';
            final awayTeam = data['awayTeam'] ?? 'TBD';
            final gameTime = data['dateTime'] ?? 'N/A';

            return Container(
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: Colors.white.withValues(alpha: 0.05))),
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    Container(width: 6, color: AppColors.highlightGreen),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(homeTeam.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1)),
                            const SizedBox(height: 2),
                            Text('VS', style: TextStyle(color: AppColors.highlightGreen.withValues(alpha: 0.5), fontSize: 10, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text(awayTeam.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1)),
                          ],
                        ),
                      ),
                    ),
                    Container(width: 1, color: Colors.white.withValues(alpha: 0.05)),
                    Container(
                      width: 100, padding: const EdgeInsets.all(16),
                      color: Colors.black.withValues(alpha: 0.2),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(gameTime.split(',')[0].toUpperCase(), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text(gameTime.contains(',') ? gameTime.split(',')[1].trim() : '', style: const TextStyle(color: AppColors.highlightGreen, fontSize: 10, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// ---------------------------------------------------------------------------
/// FORUMS VIEW: Global Chat Integration
/// ---------------------------------------------------------------------------
class ForumsView extends StatelessWidget {
  const ForumsView({super.key});

  @override
  Widget build(BuildContext context) {
    return const ChatRoomView(title: 'Global Discussion', matchId: 'global');
  }
}

/// ---------------------------------------------------------------------------
/// RANKINGS VIEW: Dynamic Standings Table
/// ---------------------------------------------------------------------------
class RankingsView extends StatefulWidget {
  const RankingsView({super.key});

  @override
  State<RankingsView> createState() => _RankingsViewState();
}

class _RankingsViewState extends State<RankingsView> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('RANKINGS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 16))),
      body: _buildRankingsList(),
    );
  }

  // Displays an auto-expanding table of team wins/losses/pct
  Widget _buildRankingsList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('rankings').orderBy('wins', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('Rankings Error', style: TextStyle(color: Colors.redAccent)));
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: AppColors.highlightGreen));

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) return const Center(child: Text('No rankings data.', style: TextStyle(color: Colors.white24)));

        return ListView.builder(
          padding: const EdgeInsets.all(16.0),
          itemCount: docs.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Container(
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                decoration: BoxDecoration(color: AppColors.surface, border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05)))),
                child: Row(
                  children: const [
                    SizedBox(width: 40, child: Text('RK', style: TextStyle(color: AppColors.highlightGreen, fontWeight: FontWeight.bold, fontSize: 11))),
                    Expanded(child: Text('TEAM', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 11))),
                    SizedBox(width: 30, child: Text('W', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 11))),
                    SizedBox(width: 30, child: Text('L', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 11))),
                    SizedBox(width: 60, child: Text('PCT', textAlign: TextAlign.right, style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 11))),
                  ],
                ),
              );
            }

            final data = docs[index - 1].data() as Map<String, dynamic>;
            final name = data['teamName']?.toString().toUpperCase() ?? 'UNKNOWN';
            final wins = data['wins'] ?? 0;
            final losses = data['losses'] ?? 0;
            final pct = (wins + losses) > 0 ? (wins / (wins + losses)).toStringAsFixed(3) : '.000';

            return Container(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.02)))),
              child: Row(
                children: [
                  SizedBox(width: 40, child: Text('$index', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14))),
                  Expanded(child: Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14))),
                  SizedBox(width: 30, child: Text('$wins', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 14))),
                  SizedBox(width: 30, child: Text('$losses', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 14))),
                  SizedBox(width: 60, child: Text(pct, textAlign: TextAlign.right, style: const TextStyle(color: AppColors.highlightGreen, fontSize: 12, fontFamily: 'monospace', fontWeight: FontWeight.bold))),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// ---------------------------------------------------------------------------
/// PROFILES VIEW: User Profile & Personal Stats
/// ---------------------------------------------------------------------------
class ProfilesView extends StatefulWidget {
  const ProfilesView({super.key});

  @override
  State<ProfilesView> createState() => _ProfilesViewState();
}

class _ProfilesViewState extends State<ProfilesView> {
  String _name = 'ALEX RIVERA';
  File? _image;
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickImage() async {
    final XFile? pickedFile = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 512, maxHeight: 512);
    if (pickedFile != null) setState(() => _image = File(pickedFile.path));
  }

  void _editName() {
    final controller = TextEditingController(text: _name);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Edit Name', style: TextStyle(color: Colors.white)),
        content: TextField(controller: controller, style: const TextStyle(color: Colors.white)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL', style: TextStyle(color: Colors.white54))),
          TextButton(onPressed: () { setState(() => _name = controller.text); Navigator.pop(context); }, child: const Text('SAVE', style: TextStyle(color: AppColors.highlightGreen))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('MY PROFILE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 16))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            _buildProfileHeader(),
            const SizedBox(height: 40),
            _buildGeometricStats(),
            const SizedBox(height: 40),
            _buildGeometricOptions(),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader() {
    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            GestureDetector(
              onTap: _pickImage,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.highlightGreen, width: 2)),
                child: CircleAvatar(radius: 60, backgroundColor: AppColors.surface, backgroundImage: _image != null ? FileImage(_image!) : null, child: _image == null ? const Icon(Icons.person, size: 60, color: Colors.white24) : null),
              ),
            ),
            Container(padding: const EdgeInsets.all(8), decoration: const BoxDecoration(color: AppColors.highlightGreen, shape: BoxShape.circle), child: const Icon(Icons.camera_alt, size: 16, color: Colors.black)),
          ],
        ),
        const SizedBox(height: 24),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(_name.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
          const SizedBox(width: 8),
          IconButton(icon: const Icon(Icons.edit, size: 18, color: Colors.white54), onPressed: _editName),
        ]),
      ],
    );
  }

  Widget _buildGeometricStats() {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
      Column(children: const [Text('124', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)), Text('POSTS', style: TextStyle(color: Colors.white24, fontSize: 10))]),
      Column(children: const [Text('18', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)), Text('FOLLOWS', style: TextStyle(color: Colors.white24, fontSize: 10))]),
      Column(children: const [Text('42', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)), Text('LEVEL', style: TextStyle(color: Colors.white24, fontSize: 10))]),
    ]);
  }

  Widget _buildGeometricOptions() {
    final opts = ['Favorite Teams', 'Activity History', 'Settings'];
    return Column(children: opts.map((o) => Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.surface.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [Text(o, style: const TextStyle(color: Colors.white)), const Spacer(), const Icon(Icons.chevron_right, color: Colors.white24)]),
    )).toList());
  }
}

/// ---------------------------------------------------------------------------
/// GEOMETRIC DECORATION PAINTER
/// ---------------------------------------------------------------------------
class _GeometricPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.03)..style = PaintingStyle.fill;
    canvas.drawPath(Path()..moveTo(0, 0)..lineTo(size.width * 0.3, 0)..lineTo(0, size.height * 0.6)..close(), paint);
    canvas.drawPath(Path()..moveTo(size.width, size.height)..lineTo(size.width * 0.7, size.height)..lineTo(size.width, size.height * 0.4)..close(), paint);
    canvas.drawPath(Path()..moveTo(size.width, 0)..lineTo(size.width * 0.8, 0)..lineTo(size.width, size.height * 0.2)..close(), paint);
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

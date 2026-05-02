import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:untitled/theme.dart';
import 'package:untitled/api_service.dart';
import 'package:untitled/game_model.dart';
import 'package:untitled/rankings_model.dart';
import 'package:untitled/notification_service.dart';
import 'package:untitled/team_profile_view.dart';
import 'package:untitled/chat_room_view.dart';
import 'package:untitled/role_selection_view.dart';
import 'package:untitled/admin_login_view.dart';
import 'package:untitled/admin_dashboard_view.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

import 'package:untitled/firebase_options.dart';

void main() async {
  try {
    WidgetsFlutterBinding.ensureInitialized();
    
    // Initialize Firebase only if no apps exist
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    
    // Initialize Notifications
    final notificationService = NotificationService();
    await notificationService.initialize();

    runApp(const MyApp());
  } catch (e, stackTrace) {
    debugPrint('********************************');
    debugPrint('[APP_INIT_ERROR] $e');
    debugPrint('Note: If this is [core/no-app], ensure your Firebase keys in firebase_options.dart are valid.');
    debugPrint('********************************');
    debugPrint(stackTrace.toString());

    // Fallback to run app even if Firebase fails for now (to avoid black screen in dev)
    runApp(const MyApp());
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sports App',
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

  final List<Widget> _pages = [
    const HomeView(),
    const ScheduleView(),
    const ForumsView(),
    const RankingsView(),
    const ProfilesView(),
  ];

  void _onTap(int index) {
    debugPrint('[NAV_TRACE] User navigated to index: $index');
    
    if (index < 0 || index >= _pages.length) {
      throw StateError('Unknown navigation index: $index');
    }

    setState(() {
      _currentIndex = index;
    });
  }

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

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final ApiNetworkService _apiService = ApiNetworkService();
  late Future<List<Game>> _liveGamesFuture;

  @override
  void initState() {
    super.initState();
    // Initialize the future once to prevent flickering on stream updates
    _liveGamesFuture = _apiService.fetchLiveGames();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('COURT SIDE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 16)),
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

  Widget _buildHomeContent(BuildContext context) {
    return FutureBuilder<List<Game>>(
      future: _liveGamesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: AppColors.highlightGreen));
        }
        
        final games = snapshot.data ?? [];

        // Wrap the dynamic part in StreamBuilder for real-time score/clock
        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('live_game').doc('current').snapshots(),
          builder: (context, liveSnapshot) {
            Game featuredGame;
            if (liveSnapshot.hasData && liveSnapshot.data!.exists) {
              final data = liveSnapshot.data!.data() as Map<String, dynamic>;
              featuredGame = Game(
                id: 'current',
                homeTeam: data['homeTeam'] ?? 'Lakers',
                awayTeam: data['awayTeam'] ?? 'Warriors',
                homeScore: data['homeScore'] ?? 0,
                awayScore: data['awayScore'] ?? 0,
                status: 'LIVE',
                gameTime: data['clock'] ?? 'Q1 12:00',
              );
            } else {
              featuredGame = games.isNotEmpty ? games.first : Game(id: '0', homeTeam: 'N/A', awayTeam: 'N/A', homeScore: 0, awayScore: 0, status: 'N/A', gameTime: 'N/A');
            }

            return SingleChildScrollView(
              child: Column(
                children: [
                  _buildMatchSummaryHeader(context, featuredGame),
                  const SizedBox(height: 16),
                  _buildSectionHeader('LIVE MATCHES'),
                  _buildGeometricMatchList(games, featuredGame),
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
      },
    );
  }

  Widget _buildUpcomingDynamicList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('schedule').orderBy('timestamp', descending: true).limit(3).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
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
                color: AppColors.surface.withOpacity(0.3),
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
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
        ),
        child: Column(
          children: [
            Text(game.status, style: const TextStyle(color: AppColors.highlightGreen, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 2)),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildTeamBox(game.homeTeam),
                Text('${game.homeScore} - ${game.awayScore}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white)),
                _buildTeamBox(game.awayTeam),
              ],
            ),
            const SizedBox(height: 16),
            Text(game.gameTime, style: const TextStyle(color: Colors.white38, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamBox(String teamName) {
    return Column(
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: AppColors.accentBlue.withOpacity(0.5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              teamName.isNotEmpty ? teamName.substring(0, 1) : '?',
              style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
            ),
          ),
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
          Container(
            height: 16,
            width: 4,
            decoration: BoxDecoration(
              color: AppColors.highlightGreen,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1.1),
          ),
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
        // If it's the first item and we have a featured override, use that
        final game = (index == 0) ? featuredOverride : games[index];
        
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
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface.withOpacity(0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.05)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.accentBlue.withOpacity(0.2),
                  child: Text(game.homeTeam.isNotEmpty ? game.homeTeam.substring(0, 1) : '?', style: const TextStyle(color: Colors.white, fontSize: 12)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${game.homeTeam} vs ${game.awayTeam}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        game.status == 'LIVE' ? '${game.homeScore} - ${game.awayScore} (${game.gameTime})' : game.gameTime,
                        style: TextStyle(color: game.status == 'LIVE' ? AppColors.highlightGreen : Colors.white38, fontSize: 12),
                      ),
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
      height: 56,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.highlightGreen,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Center(
        child: Text(
          'EXPLORE ALL STATS',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, letterSpacing: 1.2),
        ),
      ),
    );
  }
}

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
      appBar: AppBar(
        title: const Text('SCHEDULE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 16)),
      ),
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
            onTap: () {
              setState(() {
                _selectedWeek = week;
              });
            },
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.accentBlue : AppColors.surface.withOpacity(0.5),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: isSelected ? Colors.white24 : Colors.transparent),
              ),
              child: Text(
                week,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.white24,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.1,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildScheduleList() {
    return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('schedule').orderBy('timestamp', descending: true).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(child: Text('Error: ${snapshot.error}', style: const TextStyle(color: Colors.white54)));
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: AppColors.highlightGreen));
            }
            
            final docs = snapshot.data?.docs ?? [];
            if (docs.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.event_busy, color: Colors.white10, size: 64),
                    SizedBox(height: 16),
                    Text('No games scheduled', style: TextStyle(color: Colors.white24)),
                  ],
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: docs.length,
              itemBuilder: (context, index) {
                final data = docs[index].data() as Map<String, dynamic>;
                final homeTeam = data['homeTeam'] ?? 'TBD';
                final awayTeam = data['awayTeam'] ?? 'TBD';
                final gameTime = data['dateTime'] ?? 'N/A';

                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.05)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              homeTeam,
                              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                              textAlign: TextAlign.start,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.accentOrange.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              gameTime,
                              style: const TextStyle(color: AppColors.accentOrange, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              awayTeam,
                              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                              textAlign: TextAlign.end,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        height: 2,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.transparent, AppColors.accentBlue.withOpacity(0.5), Colors.transparent],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
  }
}

class ForumsView extends StatelessWidget {
  const ForumsView({super.key});

  @override
  Widget build(BuildContext context) {
    return const ChatRoomView(title: 'Global Discussion', matchId: 'global');
  }
}

class RankingsView extends StatefulWidget {
  const RankingsView({super.key});

  @override
  State<RankingsView> createState() => _RankingsViewState();
}

class _RankingsViewState extends State<RankingsView> {
  String _selectedTab = 'WEST';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('RANKINGS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 16)),
      ),
      body: _buildRankingsList(),
    );
  }

  Widget _buildFilterTabs() {
    final tabs = ['WEST', 'EAST', 'OVERALL'];
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: tabs.map((tab) {
          final isSelected = tab == _selectedTab;
          return GestureDetector(
            onTap: () => setState(() => _selectedTab = tab),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.accentBlue : AppColors.surface.withOpacity(0.5),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isSelected ? Colors.white24 : Colors.transparent),
              ),
              child: Text(
                tab,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.white24,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRankingsList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('rankings').orderBy('wins', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}', style: const TextStyle(color: Colors.white54)));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: AppColors.highlightGreen));
        }

        final docs = snapshot.data?.docs ?? [];
        
        if (docs.isEmpty) {
          return const Center(child: Text('No rankings data available', style: TextStyle(color: Colors.white24)));
        }

        return SingleChildScrollView(
          scrollDirection: Axis.vertical,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
              ),
              child: DataTable(
                columnSpacing: 20,
                headingRowHeight: 45,
                dataRowMinHeight: 45,
                dataRowMaxHeight: 60,
                columns: const [
                  DataColumn(label: Text('RANK', style: TextStyle(color: AppColors.highlightGreen, fontWeight: FontWeight.bold, fontSize: 12))),
                  DataColumn(label: Text('TEAM', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 12))),
                  DataColumn(label: Text('W', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 12))),
                  DataColumn(label: Text('L', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 12))),
                  DataColumn(label: Text('PCT', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 12))),
                ],
                rows: docs.asMap().entries.map((entry) {
                  final index = entry.key;
                  final data = entry.value.data() as Map<String, dynamic>;
                  final name = data['teamName'] ?? 'Unknown';
                  final wins = data['wins'] ?? 0;
                  final losses = data['losses'] ?? 0;
                  final total = wins + losses;
                  final pct = total > 0 ? (wins / total).toStringAsFixed(3) : '.000';

                  return DataRow(cells: [
                    DataCell(Text('${index + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                    DataCell(Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500))),
                    DataCell(Text('$wins', style: const TextStyle(color: Colors.white))),
                    DataCell(Text('$losses', style: const TextStyle(color: Colors.white))),
                    DataCell(Text(pct, style: const TextStyle(color: Colors.white70, fontSize: 12))),
                  ]);
                }).toList(),
              ),
            ),
          ),
        );
      },
    );
  }
}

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
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 75,
      );
      if (pickedFile != null && mounted) {
        setState(() {
          _image = File(pickedFile.path);
        });
      }
    } catch (e) {
      debugPrint('[PROFILE] Error picking image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to pick image. Please ensure permissions are granted.')),
        );
      }
    }
  }

  void _editName() {
    final controller = TextEditingController(text: _name);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Edit Name', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.highlightGreen)),
            focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.highlightGreen)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _name = controller.text;
              });
              Navigator.pop(context);
            },
            child: const Text('SAVE', style: TextStyle(color: AppColors.highlightGreen)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MY PROFILE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 16)),
        actions: [
          IconButton(icon: const Icon(Icons.settings, color: Colors.white54), onPressed: () {}),
        ],
      ),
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
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.highlightGreen, width: 2),
                ),
                child: CircleAvatar(
                  radius: 60,
                  backgroundColor: AppColors.surface,
                  backgroundImage: _image != null ? FileImage(_image!) : null,
                  child: _image == null ? const Icon(Icons.person, size: 60, color: Colors.white24) : null,
                ),
              ),
            ),
            GestureDetector(
              onTap: _pickImage,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(color: AppColors.highlightGreen, shape: BoxShape.circle),
                child: const Icon(Icons.camera_alt, size: 16, color: Colors.black),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _name.toUpperCase(),
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 1.5),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.edit, size: 18, color: Colors.white54),
              onPressed: _editName,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.accentBlue.withOpacity(0.2),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text(
            'MVP CONTRIBUTOR',
            style: TextStyle(color: AppColors.accentBlue, fontSize: 10, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Widget _buildGeometricStats() {
    final stats = [
      {'label': 'POSTS', 'value': '124'},
      {'label': 'FOLLOWS', 'value': '18'},
      {'label': 'LEVEL', 'value': '42'},
    ];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: stats.map((stat) => Column(
        children: [
          Text(
            stat['value']!,
            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            stat['label']!,
            style: const TextStyle(color: Colors.white24, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1),
          ),
        ],
      )).toList(),
    );
  }

  Widget _buildGeometricOptions() {
    final options = [
      {'icon': Icons.favorite_border, 'title': 'Favorite Teams'},
      {'icon': Icons.history, 'title': 'Activity History'},
      {'icon': Icons.notifications_active_outlined, 'title': 'Push Notifications'},
    ];

    return Column(
      children: options.map((opt) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: AppColors.surface.withOpacity(0.3),
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              debugPrint('[PROFILE] Tapped: ${opt['title']}');
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Opening ${opt['title']}...'), duration: const Duration(milliseconds: 800)),
              );
            },
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white.withOpacity(0.05)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(opt['icon'] as IconData, color: AppColors.highlightGreen, size: 20),
                  const SizedBox(width: 16),
                  Text(opt['title'] as String, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500)),
                  const Spacer(),
                  const Icon(Icons.chevron_right, color: Colors.white24, size: 20),
                ],
              ),
            ),
          ),
        ),
      )).toList(),
    );
  }
}

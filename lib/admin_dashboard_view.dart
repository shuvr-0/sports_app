import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:untitled/theme.dart';
import 'package:intl/intl.dart';

class AdminDashboardView extends StatefulWidget {
  const AdminDashboardView({super.key});

  @override
  State<AdminDashboardView> createState() => _AdminDashboardViewState();
}

class _AdminDashboardViewState extends State<AdminDashboardView> {
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;

  // Live Game Controllers
  final _homeTeamController = TextEditingController();
  final _awayTeamController = TextEditingController();
  final _homeScoreController = TextEditingController();
  final _awayScoreController = TextEditingController();
  final _gameClockController = TextEditingController();

  // Schedule Controllers
  final _dateTimeController = TextEditingController();
  final _schedHomeTeamController = TextEditingController();
  final _schedAwayTeamController = TextEditingController();

  // Team Controllers
  final _teamNameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (_auth.currentUser == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.pushReplacementNamed(context, '/admin_login');
      });
    } else {
      _listenToCurrentGame();
    }
  }

  void _listenToCurrentGame() {
    _firestore.collection('live_game').doc('current').snapshots().listen((doc) {
      if (doc.exists && mounted) {
        final data = doc.data()!;
        // Only update if the user isn't currently typing (to avoid cursor jumping)
        if (_homeTeamController.text.isEmpty) _homeTeamController.text = data['homeTeam'] ?? '';
        if (_awayTeamController.text.isEmpty) _awayTeamController.text = data['awayTeam'] ?? '';
        if (_homeScoreController.text.isEmpty) _homeScoreController.text = (data['homeScore'] ?? 0).toString();
        if (_awayScoreController.text.isEmpty) _awayScoreController.text = (data['awayScore'] ?? 0).toString();
        if (_gameClockController.text.isEmpty) _gameClockController.text = data['clock'] ?? '';
      }
    });
  }

  Future<void> _logout() async {
    await _auth.signOut();
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
    }
  }

  Future<void> _selectDateTime(BuildContext context) async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2101),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.highlightGreen,
              onPrimary: Colors.black,
              surface: AppColors.surface,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDate != null && mounted) {
      final TimeOfDay? pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.dark(
                primary: AppColors.highlightGreen,
                onPrimary: Colors.black,
                surface: AppColors.surface,
                onSurface: Colors.white,
              ),
            ),
            child: child!,
          );
        },
      );

      if (pickedTime != null) {
        final DateTime fullDateTime = DateTime(
          pickedDate.year,
          pickedDate.month,
          pickedDate.day,
          pickedTime.hour,
          pickedTime.minute,
        );
        setState(() {
          _dateTimeController.text = DateFormat('MMM dd, h:mm a').format(fullDateTime);
        });
      }
    }
  }

  Future<void> _updateLiveGame() async {
    try {
      final batch = _firestore.batch();
      
      final gameRef = _firestore.collection('live_game').doc('current');
      batch.set(gameRef, {
        'homeTeam': _homeTeamController.text,
        'awayTeam': _awayTeamController.text,
        'homeScore': int.tryParse(_homeScoreController.text) ?? 0,
        'awayScore': int.tryParse(_awayScoreController.text) ?? 0,
        'clock': _gameClockController.text,
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // Also trigger a notification in Firestore for fans to see
      final notifRef = _firestore.collection('notifications').doc();
      batch.set(notifRef, {
        'title': 'Score Update!',
        'body': '${_homeTeamController.text} ${_homeScoreController.text} - ${_awayScoreController.text} ${_awayTeamController.text}',
        'timestamp': FieldValue.serverTimestamp(),
      });

      await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Firebase Updated & Notification Sent!'), backgroundColor: AppColors.highlightGreen),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _finishGame() async {
    try {
      final homeName = _homeTeamController.text;
      final awayName = _awayTeamController.text;
      final homeScore = int.tryParse(_homeScoreController.text) ?? 0;
      final awayScore = int.tryParse(_awayScoreController.text) ?? 0;

      if (homeName.isEmpty || awayName.isEmpty) return;

      final batch = _firestore.batch();

      // Update Rankings
      final homeRef = _firestore.collection('rankings').doc(homeName);
      final awayRef = _firestore.collection('rankings').doc(awayName);

      final homeWin = homeScore > awayScore ? 1 : 0;
      final awayWin = awayScore > homeScore ? 1 : 0;

      batch.set(homeRef, {
        'teamName': homeName,
        'wins': FieldValue.increment(homeWin),
        'losses': FieldValue.increment(1 - homeWin),
      }, SetOptions(merge: true));

      batch.set(awayRef, {
        'teamName': awayName,
        'wins': FieldValue.increment(awayWin),
        'losses': FieldValue.increment(1 - awayWin),
      }, SetOptions(merge: true));

      // Reset live game or mark as finished
      final gameRef = _firestore.collection('live_game').doc('current');
      batch.update(gameRef, {'clock': 'FINAL', 'lastUpdated': FieldValue.serverTimestamp()});

      await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Game Finished! Rankings Updated.'), backgroundColor: AppColors.highlightGreen),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _addNewGame() async {
    try {
      await _firestore.collection('schedule').add({
        'dateTime': _dateTimeController.text,
        'homeTeam': _schedHomeTeamController.text,
        'awayTeam': _schedAwayTeamController.text,
        'timestamp': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('New Game Added to Schedule!'), backgroundColor: AppColors.highlightGreen),
        );
        _dateTimeController.clear();
        _schedHomeTeamController.clear();
        _schedAwayTeamController.clear();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _addTeam() async {
    final name = _teamNameController.text.trim();
    if (name.isEmpty) return;

    try {
      await _firestore.collection('rankings').doc(name).set({
        'teamName': name,
        'wins': 0,
        'losses': 0,
      }, SetOptions(merge: true));
      
      _teamNameController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Team Added!'), backgroundColor: AppColors.highlightGreen),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppColors.pureBlack,
        appBar: AppBar(
          title: const Text('ADMIN DASHBOARD', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          backgroundColor: AppColors.surface,
          actions: [
            IconButton(
              icon: const Icon(Icons.logout, color: AppColors.accentOrange),
              onPressed: _logout,
            ),
          ],
          bottom: const TabBar(
            indicatorColor: AppColors.highlightGreen,
            tabs: [
              Tab(text: 'LIVE'),
              Tab(text: 'SCHED'),
              Tab(text: 'TEAMS'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildLiveGameTab(),
            _buildScheduleTab(),
            _buildTeamsTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveGameTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          _buildTextField(_homeTeamController, 'Home Team Name'),
          const SizedBox(height: 16),
          _buildTextField(_awayTeamController, 'Away Team Name'),
          const SizedBox(height: 16),
          _buildTextField(_homeScoreController, 'Home Score', keyboardType: TextInputType.number),
          const SizedBox(height: 16),
          _buildTextField(_awayScoreController, 'Away Score', keyboardType: TextInputType.number),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildTextField(_gameClockController, 'Game Clock/Quarter (e.g. Q4 2:30)')),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.access_time, color: AppColors.highlightGreen),
                onPressed: () {
                  setState(() {
                    _gameClockController.text = DateFormat('h:mm a').format(DateTime.now());
                  });
                },
                tooltip: 'Use current phone time',
              ),
            ],
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.highlightGreen, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: _updateLiveGame,
              child: const Text('UPDATE LIVE SCORE', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.accentOrange),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _finishGame,
              child: const Text('FINISH GAME & UPDATE RANKINGS', style: TextStyle(color: AppColors.accentOrange, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(child: _buildTextField(_teamNameController, 'New Team Name')),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: _addTeam,
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.highlightGreen, padding: const EdgeInsets.symmetric(vertical: 20)),
                child: const Icon(Icons.add, color: Colors.black),
              ),
            ],
          ),
        ),
        const Divider(color: Colors.white10),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _firestore.collection('rankings').snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final docs = snapshot.data!.docs;
              return ListView.builder(
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final data = docs[index].data() as Map<String, dynamic>;
                  return ListTile(
                    title: Text(data['teamName'] ?? '', style: const TextStyle(color: Colors.white)),
                    subtitle: Text('W: ${data['wins']} L: ${data['losses']}', style: const TextStyle(color: Colors.white54)),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.redAccent, size: 20),
                      onPressed: () => _firestore.collection('rankings').doc(docs[index].id).delete(),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildScheduleTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildTextField(
                  _dateTimeController,
                  'Date/Time (Tap to select)',
                  readOnly: true,
                  onTap: () => _selectDateTime(context),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.today, color: AppColors.accentOrange),
                onPressed: () {
                  setState(() {
                    _dateTimeController.text = DateFormat('MMM dd, h:mm a').format(DateTime.now());
                  });
                },
                tooltip: 'Use current phone time',
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildTextField(_schedHomeTeamController, 'Home Team Name'),
          const SizedBox(height: 16),
          _buildTextField(_schedAwayTeamController, 'Away Team Name'),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentOrange, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: _addNewGame,
              child: const Text('ADD NEW GAME', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, {TextInputType keyboardType = TextInputType.text, bool readOnly = false, VoidCallback? onTap}) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      readOnly: readOnly,
      onTap: onTap,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white54),
        filled: true,
        fillColor: AppColors.surface,
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.white10)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.highlightGreen)),
      ),
    );
  }
}

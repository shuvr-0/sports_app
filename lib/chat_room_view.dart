import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:untitled/forum_service.dart';
import 'package:untitled/theme.dart';
import 'package:untitled/api_service.dart';
import 'package:untitled/game_model.dart';
import 'package:untitled/shimmer_loading.dart';

class ChatRoomView extends StatefulWidget {
  final String title;
  final String? matchId;

  const ChatRoomView({super.key, required this.title, this.matchId});

  @override
  State<ChatRoomView> createState() => _ChatRoomViewState();
}

class _ChatRoomViewState extends State<ChatRoomView> {
  late final ForumService _forumService;
  late Stream<List<ForumPost>> _postsStream;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _forumService = ForumService.getInstance();
    _postsStream = _forumService.getPosts(matchId: widget.matchId);
  }

  void _sendMessage() {
    debugPrint('[CHAT_ROOM] Send button pressed');
    if (_messageController.text.trim().isNotEmpty) {
      final text = _messageController.text.trim();
      debugPrint('[CHAT_ROOM] Sending message: $text');
      _messageController.clear();
      // Using a random user name for simulation
      final userName = 'Fan_${(1000 + (9000 * (DateTime.now().millisecond / 1000))).toInt()}';
      _forumService.addPost(userName, text, matchId: widget.matchId);
      
      // Scroll to bottom after sending
      Future.delayed(const Duration(milliseconds: 300), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pureBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.title.toUpperCase(),
          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.2),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Row(
              children: [
                CircleAvatar(radius: 12, backgroundColor: Colors.white10),
                SizedBox(width: 8),
                CircleAvatar(radius: 12, backgroundColor: Colors.white10),
              ],
            ),
          )
        ],
      ),
      body: Column(
        children: [
          if (widget.matchId != null) _buildMatchHeader(),
          Expanded(
            child: StreamBuilder<List<ForumPost>>(
              stream: _postsStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Text(
                        'Unable to connect to chat. Please ensure Firestore is enabled in the Firebase Console.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white54),
                      ),
                    ),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: 10,
                    itemBuilder: (context, index) => const ShimmerLoading(child: ForumPostShimmer()),
                  );
                }
                final posts = snapshot.data ?? [];
                return ListView.builder(
                  controller: _scrollController,
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: posts.length,
                  itemBuilder: (context, index) => _buildChatBubble(posts[index]),
                );
              },
            ),
          ),
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildMatchHeader() {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('live_game').doc('current').snapshots(),
      builder: (context, liveSnapshot) {
        final ApiNetworkService apiService = ApiNetworkService();
        return FutureBuilder<List<Game>>(
          future: apiService.fetchLiveGames(),
          builder: (context, snapshot) {
            Game game;
            if (widget.matchId == 'current' && liveSnapshot.hasData && liveSnapshot.data!.exists) {
              final data = liveSnapshot.data!.data() as Map<String, dynamic>;
              game = Game(
                id: 'current',
                homeTeam: data['homeTeam'] ?? 'Lakers',
                awayTeam: data['awayTeam'] ?? 'Warriors',
                homeScore: data['homeScore'] ?? 0,
                awayScore: data['awayScore'] ?? 0,
                status: 'LIVE',
                gameTime: data['clock'] ?? 'Q1 12:00',
              );
            } else {
              game = (snapshot.data ?? []).firstWhere(
                (g) => g.id == widget.matchId,
                orElse: () => Game(id: '0', homeTeam: 'TBD', awayTeam: 'TBD', homeScore: 0, awayScore: 0, status: 'N/A', gameTime: 'N/A'),
              );
            }

            return Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E212A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Text(game.status, style: const TextStyle(color: AppColors.highlightGreen, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 2)),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildTeamMiniBox(game.homeTeam),
                      Text('${game.homeScore} - ${game.awayScore}', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)),
                      _buildTeamMiniBox(game.awayTeam),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(game.gameTime, style: const TextStyle(color: Colors.white38, fontSize: 12)),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTeamMiniBox(String teamName) {
    return Column(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: AppColors.accentBlue.withOpacity(0.5),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              teamName.substring(0, 1),
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(teamName, style: const TextStyle(color: Colors.white70, fontSize: 10)),
      ],
    );
  }

  Widget _buildChatBubble(ForumPost post) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.accentBlue.withOpacity(0.2),
            child: Text(post.author.substring(0, 1).toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 12)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(post.author, style: const TextStyle(color: AppColors.highlightGreen, fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(width: 8),
                    Text(
                      '${post.timestamp.hour}:${post.timestamp.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(color: Colors.white24, fontSize: 10),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  post.content,
                  style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageInput() {
    return Container(
      padding: EdgeInsets.only(
        left: 16.0,
        right: 16.0,
        top: 16.0,
        bottom: MediaQuery.of(context).padding.bottom + 16.0,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: Colors.white.withOpacity(0.05))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: Colors.black,
                border: Border.all(color: Colors.white10),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                controller: _messageController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'Type a message...',
                  hintStyle: TextStyle(color: Colors.white24, fontSize: 14),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Material(
            color: AppColors.highlightGreen,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              onTap: _sendMessage,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: const Center(
                  child: Text(
                    'SEND',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

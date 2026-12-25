import 'dart:core';

import 'package:cached_network_image/cached_network_image.dart';

import 'package:chance/login.dart';
import 'package:chance/exam.dart';

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final supabase = Supabase.instance.client;

  // 1. دالة مستقلة لجلب بيانات اللاعب فقط
  Future<List> getPlayersNameAndPoints() async {
    final response = await supabase.from('profiles').select('username, points');

    return List.from(response);
  }

  String selectedUsername = '';
  int points = 0;

  Future<void> loadPlayers() async {
    final playersList = await getPlayersNameAndPoints();

    if (playersList.isNotEmpty) {
      // مثلاً تاخد أول عنصر في الليست أو العنصر اللي إنت عايزه
      setState(() {
        selectedUsername = playersList.first['username'].toString();
        points = playersList.first['points'];
      });
    }
  }

  Future<void> savebool() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("activated", false);
    if (mounted) {
      Navigator.of(context)
          .pushReplacement(MaterialPageRoute(builder: (context) => Login()));
    }
  }

  List events = [];
  Future<List> getEvents() async {
    final res = await supabase
        .from('events')
        .select('id, title, imageurl')
        .eq('is_active', true);

    return List.from(res);
  }

  Future<void> loadevents() async {
    try {
      final result = await getEvents();

      // 2. نساوي الليست الخارجية بالنتيجة داخل setState
      if (mounted) {
        setState(() {
          events = List.from(result);
        });
      }
    } catch (e) {
      print(e);
    }
  }

  @override
  void initState() {
    super.initState();
    getPlayersNameAndPoints();
    loadPlayers();
    getEvents();
    loadevents();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,

      body: Container(
        child: ListView(
          children: [
            Container(
              height: 100,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Color(0xff026806),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(45),
                  bottomRight: Radius.circular(45),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Column(
                    children: [
                      Text(
                        "The Goat",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 30,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            children: [
                              Text(
                                "Player Name:",
                                style: TextStyle(
                                  color: const Color.fromARGB(
                                    255,
                                    173,
                                    163,
                                    163,
                                  ),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                selectedUsername,
                                style: TextStyle(
                                  color: const Color.fromARGB(
                                    255,
                                    224,
                                    209,
                                    209,
                                  ),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 7),

                          Container(width: 2, height: 40, color: Colors.black),
                          const SizedBox(width: 7),
                          Column(
                            children: [
                              Text(
                                "Points:",
                                style: TextStyle(
                                  color: const Color.fromARGB(
                                    255,
                                    173,
                                    163,
                                    163,
                                  ),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                "$points",
                                style: TextStyle(
                                  color: const Color.fromARGB(
                                    255,
                                    224,
                                    209,
                                    209,
                                  ),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 40),
            Center(
              child: Text(
                "Events",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
            Container(
              height: 200,

              child: ListView.builder(
                shrinkWrap: true,

                scrollDirection: Axis.horizontal,
                itemCount: events.length,
                itemBuilder: (context, i) {
                  final event = events[i];
                  final imageurl = (event["imageurl"]).toString();
                  final title = (event["title"] ?? "Event").toString();

                  return GestureDetector(
                    onTap: () {
                      final eventId = event['id']?.toString() ?? '';
                      if (eventId.isEmpty) return;

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => EventTriviaFlowScreen(
                            eventId: eventId,
                            eventTitle:
                                event['title']?.toString() ?? 'حدث بدون عنوان',
                            imageUrl: event['imageurl']?.toString(),
                          ),
                        ),
                      );
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(40),
                      ),
                      margin: EdgeInsets.only(right: 30, left: 35),
                      width: 250,
                      height: 170,

                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // 1. صورة الحدث (خلفية الكرت)
                          if (imageurl.isNotEmpty)
                            ClipRRect(
                              borderRadius: BorderRadiusGeometry.circular(30),
                              child: CachedNetworkImage(
                                imageUrl: imageurl,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                memCacheWidth: 600,
                                placeholder: (context, url) =>
                                    Shimmer.fromColors(
                                      baseColor: const Color(0xFF1A241B),
                                      highlightColor: const Color(0xFF344D35),
                                      child: Container(color: Colors.white),
                                    ),
                                errorWidget: (context, url, error) => Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF026806),
                                    borderRadius: BorderRadius.circular(20),
                                  ),

                                  child: const Icon(
                                    Icons.sports_soccer,
                                    color: Colors.white,
                                    size: 45,
                                  ),
                                ),
                              ),
                            )
                          else
                            Container(
                              color: Color(0xff026806),
                              child: const Icon(
                                Icons.sports_soccer,
                                color: Colors.white,
                                size: 50,
                              ),
                            ),

                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.30),
                                  Colors.black.withValues(alpha: 0.85),
                                ],
                              ),
                            ),
                          ),

                          Positioned(
                            left: 59,
                            right: 20,
                            bottom: 10,
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

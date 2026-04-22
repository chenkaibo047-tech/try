import 'dart:convert'; // 添加这一行：提供 base64Encode/base64Decode
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';

void main() {
  runApp(MyJournalApp());
}

class MyJournalApp extends StatelessWidget {
  const MyJournalApp({super.key}); // 添加 key 参数

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '我的手账',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const JournalPage(),
    );
  }
}

class JournalEntry {
  String text;
  Uint8List? imageBytes;
  String? musicPath;

  JournalEntry({required this.text, this.imageBytes, this.musicPath});

  Map<String, dynamic> toMap() {
    return {'text': text, 'imageBytes': imageBytes, 'musicPath': musicPath};
  }

  factory JournalEntry.fromMap(Map<String, dynamic> map) {
    return JournalEntry(
      text: map['text'],
      imageBytes: map['imageBytes'],
      musicPath: map['musicPath'],
    );
  }
}

class JournalPage extends StatefulWidget {
  const JournalPage({super.key}); // 添加 key 参数

  @override
  JournalPageState createState() => JournalPageState(); // 改为公有类型
}

// 将 State 类改为公有（去掉下划线）
class JournalPageState extends State<JournalPage> {
  List<JournalEntry> _entries = [];
  final AudioPlayer _audioPlayer = AudioPlayer();
  String? _currentlyPlayingMusicPath;

  @override
  void initState() {
    super.initState();
    _loadEntries();
  }

  Future<void> _loadEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final String? jsonString = prefs.getString('journal_entries');
    if (jsonString != null) {
      List<dynamic> list = jsonString.split('|||').map((e) {
        var parts = e.split('|:|');
        Uint8List? imgBytes;
        if (parts[1] != 'null') {
          imgBytes = base64Decode(parts[1]);
        }
        return JournalEntry(
          text: parts[0],
          imageBytes: imgBytes,
          musicPath: parts[2] == 'null' ? null : parts[2],
        );
      }).toList();
      setState(() {
        _entries = list.cast<JournalEntry>();
      });
    }
  }

  Future<void> _saveEntries() async {
    final prefs = await SharedPreferences.getInstance();
    String encoded = _entries
        .map((e) {
          String imgStr = e.imageBytes != null
              ? base64Encode(e.imageBytes!)
              : 'null';
          return '${e.text}|:|$imgStr|:|${e.musicPath ?? 'null'}';
        })
        .join('|||');
    await prefs.setString('journal_entries', encoded);
  }

  Future<void> _addNewEntry() async {
    TextEditingController textController = TextEditingController();
    Uint8List? imageBytes;
    String? tempMusicPath;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('新增手账'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: textController,
                    decoration: const InputDecoration(hintText: '写点什么...'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () async {
                          final picker = ImagePicker();
                          final XFile? picked = await picker.pickImage(
                            source: ImageSource.gallery,
                          );
                          if (picked != null) {
                            Uint8List bytes = await picked.readAsBytes();
                            setDialogState(() {
                              imageBytes = bytes;
                            });
                          }
                        },
                        icon: const Icon(Icons.photo),
                        label: const Text('选照片'),
                      ),
                      if (imageBytes != null)
                        const Icon(Icons.check_circle, color: Colors.green),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () async {
                          final result = await FilePicker.pickFiles(
                            type: FileType.audio,
                          );
                          if (result != null &&
                              result.files.single.path != null) {
                            setDialogState(() {
                              tempMusicPath = result.files.single.path!;
                            });
                          }
                        },
                        icon: const Icon(Icons.music_note),
                        label: const Text('选择音乐'),
                      ),
                      if (tempMusicPath != null)
                        Icon(Icons.check_circle, color: Colors.green),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (textController.text.isNotEmpty) {
                      setState(() {
                        _entries.add(
                          JournalEntry(
                            text: textController.text,
                            imageBytes: imageBytes,
                            musicPath: tempMusicPath,
                          ),
                        );
                      });
                      _saveEntries();
                      Navigator.pop(context);
                    }
                  },
                  child: const Text('保存'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _playMusic(String url) async {
    if (_currentlyPlayingMusicPath == url) {
      await _audioPlayer.stop();
      setState(() {
        _currentlyPlayingMusicPath = null;
      });
    } else {
      await _audioPlayer.stop();
      if (url.startsWith('http')) {
        await _audioPlayer.play(UrlSource(url));
      } else {
        await _audioPlayer.play(DeviceFileSource(url));
      }
      setState(() {
        _currentlyPlayingMusicPath = url;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的手账本'),
        actions: [
          IconButton(icon: const Icon(Icons.add), onPressed: _addNewEntry),
        ],
      ),
      body: _entries.isEmpty
          ? const Center(child: Text('点击右上角➕添加第一条手账'))
          : ListView.builder(
              itemCount: _entries.length,
              itemBuilder: (context, index) {
                final entry = _entries[index];
                return GestureDetector(
                  onLongPress: () {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text('删除这条手账？'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text('取消'),
                          ),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _entries.removeAt(index);
                              });
                              _saveEntries();
                              Navigator.pop(context);
                            },
                            child: Text(
                              '删除',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                  child: Card(
                    margin: const EdgeInsets.all(8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.text,
                            style: const TextStyle(fontSize: 16),
                          ),
                          if (entry.imageBytes != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Image.memory(
                                entry.imageBytes!,
                                height: 150,
                                fit: BoxFit.cover,
                              ),
                            ),
                          if (entry.musicPath != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Row(
                                children: [
                                  IconButton(
                                    icon: Icon(
                                      _currentlyPlayingMusicPath ==
                                              entry.musicPath
                                          ? Icons.stop
                                          : Icons.play_arrow,
                                    ),
                                    onPressed: () =>
                                        _playMusic(entry.musicPath!),
                                  ),
                                  const Text('背景音乐'),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

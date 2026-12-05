import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/gym_theme.dart';

class CoachChatScreen extends ConsumerStatefulWidget {
  const CoachChatScreen({required this.onReviewProgram, super.key});
  final ValueChanged<Map<String, dynamic>> onReviewProgram;
  @override
  ConsumerState<CoachChatScreen> createState() => _CoachChatScreenState();
}

class _CoachChatScreenState extends ConsumerState<CoachChatScreen> {
  final _text = TextEditingController();
  String? _id;
  List<Map<String, dynamic>> _messages = [];
  bool _sending = false;
  CancelToken? _sendCancel;
  bool _loading = true;
  String? _error;

  Dio get _client => ref.read(apiClientProvider);
  Future<Options> _auth() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('Sign in to chat.');
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  @override
  void initState() { super.initState(); _open(); }
  @override
  void dispose() { _sendCancel?.cancel(); _text.dispose(); super.dispose(); }

  Future<void> _open() async {
    try {
      final list = await _client.get<List<dynamic>>('/api/coach/conversations', options: await _auth());
      String id;
      if (list.data!.isEmpty) {
        final created = await _client.post<Map<String, dynamic>>('/api/coach/conversations', options: await _auth());
        id = created.data!['id'] as String;
      } else { id = (list.data!.first as Map)['id'] as String; }
      final detail = await _client.get<Map<String, dynamic>>('/api/coach/conversations/$id', options: await _auth());
      if (!mounted) return;
      setState(() { _id = id; _messages = (detail.data!['messages'] as List).map((x) => Map<String, dynamic>.from(x as Map)).toList(); _loading = false; });
    } catch (_) { if (mounted) setState(() { _error = 'Could not load conversation.'; _loading = false; }); }
  }

  Future<void> _send([String? suggestion]) async {
    final value = (suggestion ?? _text.text).trim();
    if (value.isEmpty || _id == null || _sending) return;
    _text.clear();
    setState(() { _sending = true; _error = null; _messages.add({'role': 'user', 'text': value}); });
    _sendCancel = CancelToken();
    try {
      final result = await _client.post<Map<String, dynamic>>('/api/coach/conversations/$_id/messages',
        data: {'text': value}, options: await _auth(), cancelToken: _sendCancel);
      if (!mounted) return;
      setState(() => _messages.add({'role': 'assistant', 'text': result.data!['text']}));
    } catch (_) { if (mounted) setState(() { _messages.removeLast(); _error = _sendCancel?.isCancelled == true ? 'Request cancelled.' : 'Coach is unavailable. Your message was not saved.'; _text.text = value; }); }
    finally { _sendCancel = null; if (mounted) setState(() => _sending = false); }
  }

  Future<void> _proposeProgram() async {
    if (_sending) return;
    setState(() { _sending = true; _error = null; });
    _sendCancel = CancelToken();
    try {
      final response = await _client.post<Map<String, dynamic>>('/api/ai/program-proposal',
        options: await _auth(), cancelToken: _sendCancel);
      if (!mounted) return;
      final proposal = Map<String, dynamic>.from(response.data!['proposal'] as Map);
      Navigator.of(context).pop();
      widget.onReviewProgram(proposal);
    } catch (_) { if (mounted) setState(() => _error = _sendCancel?.isCancelled == true ? 'Request cancelled.' : 'Could not generate a program. Check your goal and equipment in Profile.'); }
    finally { _sendCancel = null; if (mounted) setState(() => _sending = false); }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Scaffold(backgroundColor: colors.background,
      appBar: AppBar(title: const Text('WORKOUT COACH'), backgroundColor: colors.background),
      body: SafeArea(child: Column(children: [
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) Padding(padding: const EdgeInsets.all(12), child: Text(_error!, style: TextStyle(color: colors.accent))),
        Expanded(child: ListView(padding: const EdgeInsets.all(16), children: [
          if (_messages.isEmpty && !_loading) ...[
            Text('Ask about your training', style: TextStyle(color: colors.text, fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            for (final prompt in ['How has my training been lately?', 'Help me choose my next workout', 'How can I improve my program?'])
              Padding(padding: const EdgeInsets.only(bottom: 8), child: OutlinedButton(onPressed: () => _send(prompt), child: Text(prompt))),
          ],
          OutlinedButton.icon(onPressed: _proposeProgram, icon: const Icon(Icons.auto_awesome),
            label: const Text('Generate an editable program')),
          for (final message in _messages) Align(
            alignment: message['role'] == 'user' ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(margin: const EdgeInsets.symmetric(vertical: 5), padding: const EdgeInsets.all(12),
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .8),
              decoration: BoxDecoration(color: message['role'] == 'user' ? colors.accent : colors.card, borderRadius: BorderRadius.circular(16)),
              child: Text(message['text'] as String, style: TextStyle(color: message['role'] == 'user' ? Colors.white : colors.text)))),
          if (_sending) Row(children: [const Expanded(child: LinearProgressIndicator()),
            TextButton(onPressed: () => _sendCancel?.cancel(), child: const Text('Cancel'))]),
        ])),
        Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 12), child: Row(children: [
          Expanded(child: TextField(controller: _text, maxLength: 1000, maxLines: 3, minLines: 1,
            decoration: const InputDecoration(hintText: 'Ask your coach...'), onSubmitted: (_) => _send())),
          IconButton(onPressed: _sending ? null : () => _send(), icon: Icon(Icons.send, color: colors.accent)),
        ])),
      ])));
  }
}

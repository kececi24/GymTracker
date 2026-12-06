import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';

class CoachChatScreen extends ConsumerStatefulWidget {
  const CoachChatScreen({required this.onReviewProgram, super.key});

  final ValueChanged<Map<String, dynamic>> onReviewProgram;

  @override
  ConsumerState<CoachChatScreen> createState() => _CoachChatScreenState();
}

class _CoachChatScreenState extends ConsumerState<CoachChatScreen> {
  static const _prompts = [
    'Help me choose my next workout',
    'How should I warm up?',
    'How has my training been lately?',
  ];

  final _draft = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  String? _id;
  String? _error;
  bool _loading = true;
  bool _available = false;
  bool _sending = false;
  CancelToken? _sendCancel;

  Dio get _client => ref.read(apiClientProvider);

  Future<Options> _auth() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('Sign in to chat.');
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _sendCancel?.cancel();
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final options = await _auth();
      final status = await _client.get<Map<String, dynamic>>(
        '/api/coach/conversations/status', options: options);
      final list = await _client.get<List<dynamic>>(
        '/api/coach/conversations', options: options);
      String id;
      if (list.data!.isEmpty) {
        final created = await _client.post<Map<String, dynamic>>(
          '/api/coach/conversations', options: options);
        id = created.data!['id'] as String;
      } else {
        id = (list.data!.first as Map)['id'] as String;
      }
      final detail = await _client.get<Map<String, dynamic>>(
        '/api/coach/conversations/$id', options: options);
      if (!mounted) return;
      setState(() {
        _id = id;
        _available = status.data?['available'] == true;
        _messages = (detail.data!['messages'] as List)
            .map((item) => Map<String, dynamic>.from(item as Map)).toList();
        _loading = false;
      });
      _scrollToBottom();
    } catch (_) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'Could not load your conversation. Check your connection and retry.';
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(_scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    });
  }

  Future<void> _send([String? suggestion]) async {
    final value = (suggestion ?? _draft.text).trim();
    if (value.isEmpty || _id == null || !_available || _sending) return;
    _draft.clear();
    setState(() {
      _sending = true;
      _error = null;
      _messages.add({'role': 'user', 'text': value});
    });
    _scrollToBottom();
    final cancel = CancelToken();
    _sendCancel = cancel;
    try {
      final response = await _client.post<Map<String, dynamic>>(
        '/api/coach/conversations/$_id/messages',
        data: {'text': value},
        options: await _auth(),
        cancelToken: cancel,
      );
      if (!mounted) return;
      setState(() => _messages.add({
        'role': 'assistant', 'text': response.data!['text'] as String,
      }));
      _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      final response = error is DioException ? error.response?.data : null;
      final reason = response is Map ? response['reason'] : null;
      setState(() {
        if (_messages.isNotEmpty &&
            _messages.last['role'] == 'user' &&
            _messages.last['text'] == value) {
          _messages.removeLast();
        }
        _draft.text = value;
        if (reason == 'NotConfigured') _available = false;
        _error = reason == 'NotConfigured'
            ? 'AI coach is not configured yet. Retry after it is enabled.'
            : cancel.isCancelled
                ? 'Request cancelled. Your message was not sent.'
                : 'Coach is unavailable. Your message was not saved.';
      });
    } finally {
      if (identical(_sendCancel, cancel)) _sendCancel = null;
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _proposeProgram() async {
    if (_sending || !_available) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final cancel = CancelToken();
    _sendCancel = cancel;
    try {
      final response = await _client.post<Map<String, dynamic>>(
        '/api/ai/program-proposal',
        options: await _auth(),
        cancelToken: cancel,
      );
      if (!mounted) return;
      final proposal = Map<String, dynamic>.from(
        response.data!['proposal'] as Map);
      Navigator.of(context).pop();
      widget.onReviewProgram(proposal);
    } catch (_) {
      if (mounted) setState(() => _error = cancel.isCancelled
          ? 'Request cancelled.'
          : 'Could not generate a program. Check your goal and equipment in Profile.');
    } finally {
      if (identical(_sendCancel, cancel)) _sendCancel = null;
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(children: [
        if (dark) ...[
          Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
            gradient: RadialGradient(center: const Alignment(.8, -1.06),
              radius: .78, colors: [
                colors.accent.withValues(alpha: .3), Colors.transparent,
              ]),
          ))),
          Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
            gradient: RadialGradient(center: const Alignment(-.9, -.84),
              radius: .5, colors: [
                colors.accent.withValues(alpha: .1), Colors.transparent,
              ]),
          ))),
        ],
        SafeArea(child: Column(children: [
          _header(context),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) _errorBanner(context),
          Expanded(child: _messages.isEmpty ? _welcome(context) : _feed(context)),
          _composer(context),
        ])),
      ]),
    );
  }

  Widget _header(BuildContext context) {
    final colors = context.gym;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 25, 18, 12),
      child: Row(children: [
        InkWell(
          key: const Key('chat-back'),
          onTap: () => Navigator.of(context).pop(),
          customBorder: const CircleBorder(),
          child: Container(
            width: 44, height: 44,
            decoration: BoxDecoration(shape: BoxShape.circle, color: colors.card,
              border: Border.all(color: colors.text.withValues(alpha: .12))),
            child: Icon(Icons.chevron_left, size: 23, color: colors.text),
          ),
        ),
        Expanded(child: Text('AI Coach', textAlign: TextAlign.center,
          style: GymTypography.body(fontSize: 16, fontWeight: FontWeight.w500,
            color: colors.text))),
        const SizedBox(width: 44),
      ]),
    );
  }

  Widget _errorBanner(BuildContext context) {
    final colors = context.gym;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        Expanded(child: Text(_error!, style: GymTypography.body(
          fontSize: 11, color: colors.accent))),
        TextButton(onPressed: _open, child: const Text('Retry')),
      ]),
    );
  }

  Widget _welcome(BuildContext context) {
    final colors = context.gym;
    return ListView(
      key: const Key('chat-welcome'),
      padding: const EdgeInsets.fromLTRB(16, 64, 16, 24),
      children: [
        Text('GYM TRACKER COACH', textAlign: TextAlign.center,
          style: GymTypography.display(fontSize: 9, fontWeight: FontWeight.w600,
            color: colors.accent, letterSpacing: 1.53)),
        const SizedBox(height: 15),
        Text('How can I help with\nyour training today?',
          textAlign: TextAlign.center,
          style: GymTypography.body(fontSize: 27, color: colors.text,
            height: 1.24, letterSpacing: -.95)),
        const SizedBox(height: 46),
        if (!_loading && !_available && _error == null) ...[
          Text('AI coach is not available yet.', textAlign: TextAlign.center,
            style: GymTypography.body(fontSize: 12, color: colors.muted)),
          const SizedBox(height: 8),
          Center(child: TextButton(onPressed: _open,
            child: const Text('Check again'))),
        ],
        Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 330),
          child: Wrap(alignment: WrapAlignment.center, spacing: 7,
            runSpacing: 7, children: [
              for (final prompt in _prompts) _promptChip(context, prompt),
            ]),
        )),
        const SizedBox(height: 24),
        if (_available) Center(child: TextButton.icon(
          onPressed: _sending ? null : _proposeProgram,
          icon: const Icon(Icons.auto_awesome, size: 17),
          label: const Text('Generate an editable program'),
        )),
      ],
    );
  }

  Widget _promptChip(BuildContext context, String prompt) {
    final colors = context.gym;
    return InkWell(
      key: Key('chat-prompt-$prompt'),
      onTap: _available && !_sending ? () => _send(prompt) : null,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 17),
        decoration: BoxDecoration(color: colors.card,
          border: Border.all(color: colors.text.withValues(alpha: .12)),
          borderRadius: BorderRadius.circular(99),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .12),
            blurRadius: 12)]),
        child: Center(widthFactor: 1, child: Text(prompt,
          style: GymTypography.body(fontSize: 11,
            color: _available ? colors.text : colors.muted))),
      ),
    );
  }

  Widget _feed(BuildContext context) {
    final colors = context.gym;
    return ListView(
      controller: _scroll,
      key: const Key('chat-feed'),
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 24),
      children: [
        for (final message in _messages)
          Padding(padding: const EdgeInsets.only(bottom: 12),
            child: _messageRow(context, message)),
        if (_sending) Row(children: [
          const Expanded(child: LinearProgressIndicator()),
          TextButton(onPressed: () => _sendCancel?.cancel(),
            child: const Text('Cancel')),
        ]),
        if (_available) Center(child: TextButton.icon(
          onPressed: _sending ? null : _proposeProgram,
          icon: Icon(Icons.auto_awesome, size: 16, color: colors.accent),
          label: const Text('Generate an editable program'),
        )),
      ],
    );
  }

  Widget _messageRow(BuildContext context, Map<String, dynamic> message) {
    final colors = context.gym;
    final isUser = message['role'] == 'user';
    final width = MediaQuery.sizeOf(context).width;
    final bubble = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width * .74),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: isUser ? colors.accent : colors.card,
          border: Border.all(color: isUser ? colors.accent : colors.hairline),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(15),
            topRight: const Radius.circular(15),
            bottomLeft: Radius.circular(isUser ? 15 : 5),
            bottomRight: Radius.circular(isUser ? 5 : 15),
          ),
          boxShadow: [BoxShadow(
            color: isUser ? colors.accent.withValues(alpha: .2)
                : Colors.black.withValues(alpha: .12),
            blurRadius: isUser ? 18 : 12, offset: const Offset(0, 5),
          )],
        ),
        child: Text(message['text'] as String? ?? '',
          style: GymTypography.body(fontSize: 12, height: 1.55,
            color: isUser ? Colors.white : colors.text)),
      ),
    );
    if (isUser) return Row(mainAxisAlignment: MainAxisAlignment.end,
      children: [bubble]);
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Container(width: 28, height: 28, alignment: Alignment.center,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(9),
          border: Border.all(color: colors.accent.withValues(alpha: .42)),
          gradient: LinearGradient(colors: [
            colors.accent.withValues(alpha: .3),
            colors.accent.withValues(alpha: .08),
          ])),
        child: Text('AI', style: GymTypography.display(fontSize: 9,
          fontWeight: FontWeight.w700, color: colors.accent))),
      const SizedBox(width: 8),
      Flexible(child: bubble),
    ]);
  }

  Widget _composer(BuildContext context) {
    final colors = context.gym;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: colors.surface.withValues(alpha: .94),
          border: Border.all(color: colors.text.withValues(alpha: .12)),
          borderRadius: BorderRadius.circular(28),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .28),
            blurRadius: 32, offset: const Offset(0, 12))]),
        child: Row(children: [
          const SizedBox(width: 10),
          Expanded(child: TextField(
            key: const Key('chat-input'),
            controller: _draft,
            enabled: _available && !_loading && !_sending,
            maxLength: 1000,
            maxLines: 3,
            minLines: 1,
            textInputAction: TextInputAction.send,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _send(),
            style: GymTypography.body(fontSize: 12, color: colors.text),
            decoration: InputDecoration(
              hintText: _available ? 'Ask your coach...' : 'Coach unavailable',
              hintStyle: GymTypography.body(fontSize: 12, color: colors.muted),
              counterText: '', border: InputBorder.none, isDense: true),
          )),
          const SizedBox(width: 8),
          IconButton.filled(
            key: const Key('chat-send'),
            onPressed: _available && !_sending && _draft.text.trim().isNotEmpty
                ? () => _send() : null,
            icon: const Icon(Icons.send_outlined, size: 18),
            style: IconButton.styleFrom(backgroundColor: colors.accent,
              foregroundColor: Colors.white),
          ),
        ]),
      ),
    );
  }
}

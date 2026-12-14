import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../theme/gym_theme.dart';
import '../theme/gym_typography.dart';

/// A modal review surface for an AI proposal.
///
/// The sheet owns the request lifecycle so every AI proposal shows progress,
/// can be cancelled, and keeps a manual fallback when the provider fails. It
/// never persists by itself: it returns the reviewed text to the caller.
class AiRequestSheet extends StatefulWidget {
  const AiRequestSheet({
    required this.title,
    required this.request,
    this.acceptLabel = 'USE SUGGESTION',
    this.editable = true,
    this.helperText,
    this.manualFallbackMessage = 'You can continue with the manual workflow.',
    super.key,
  });

  final String title;
  final Future<String> Function(CancelToken cancelToken) request;
  final String acceptLabel;
  final bool editable;
  final String? helperText;
  final String manualFallbackMessage;

  @override
  State<AiRequestSheet> createState() => _AiRequestSheetState();
}

class _AiRequestSheetState extends State<AiRequestSheet> {
  final _controller = TextEditingController();
  CancelToken? _cancelToken;
  bool _loading = true;
  bool _saving = false;
  String? _value;
  String? _error;
  String? _formError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _cancelToken?.cancel();
    final token = CancelToken();
    _cancelToken = token;
    setState(() {
      _loading = true;
      _error = null;
      _formError = null;
      _value = null;
    });
    try {
      final value = await widget.request(token);
      if (!mounted || token.isCancelled) return;
      setState(() {
        _value = value;
        _controller.text = value;
        _loading = false;
      });
    } on DioException catch (error) {
      if (!mounted || token.isCancelled || CancelToken.isCancel(error)) return;
      setState(() {
        _error = _friendlyError(error);
        _loading = false;
      });
    } catch (_) {
      if (!mounted || token.isCancelled) return;
      setState(() {
        _error = 'The AI request could not be completed.';
        _loading = false;
      });
    }
  }

  String _friendlyError(DioException error) {
    final data = error.response?.data;
    if (data is Map && data['error'] is String) {
      return data['error'] as String;
    }
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        'The AI request timed out. Your manual workflow is still available.',
      DioExceptionType.connectionError =>
        'The AI service cannot be reached right now. Check your connection.',
      _ => 'The AI request could not be completed.',
    };
  }

  void _cancel() {
    _cancelToken?.cancel();
    Navigator.of(context).pop();
  }

  void _confirm() {
    final value = widget.editable
        ? _controller.text.trim()
        : (_value ?? '').trim();
    if (value.isEmpty) {
      setState(() => _formError = 'Enter a suggestion before continuing.');
      return;
    }
    setState(() {
      _saving = true;
      _formError = null;
    });
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          18,
          18,
          MediaQuery.viewInsetsOf(context).bottom + 18,
        ),
        child: SingleChildScrollView(
          key: const Key('ai-request-sheet'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.title,
                style: GymTypography.display(fontSize: 20, color: colors.text),
              ),
              const SizedBox(height: 12),
              if (_loading) ...[
                Row(
                  children: [
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Generating a proposal…',
                        style: GymTypography.body(
                          color: colors.muted,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const Key('ai-request-cancel-loading'),
                    onPressed: _cancel,
                    child: const Text('CANCEL'),
                  ),
                ),
              ] else if (_error != null) ...[
                Text(
                  _error!,
                  key: const Key('ai-request-error'),
                  style: GymTypography.body(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.manualFallbackMessage,
                  style: GymTypography.body(color: colors.muted, fontSize: 12),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      key: const Key('ai-request-close'),
                      onPressed: _cancel,
                      child: const Text('CLOSE'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      key: const Key('ai-request-retry'),
                      onPressed: _load,
                      child: const Text('RETRY'),
                    ),
                  ],
                ),
              ] else ...[
                if (widget.editable)
                  TextField(
                    key: const Key('ai-request-input'),
                    controller: _controller,
                    maxLength: 2000,
                    minLines: 1,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Editable AI proposal',
                    ),
                    onChanged: (_) {
                      if (_formError != null) {
                        setState(() => _formError = null);
                      }
                    },
                  )
                else
                  Container(
                    key: const Key('ai-request-output'),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.fill,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: colors.hairline),
                    ),
                    child: SelectableText(
                      _value ?? '',
                      style: GymTypography.body(
                        color: colors.text,
                        fontSize: 13,
                      ),
                    ),
                  ),
                if (widget.helperText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    widget.helperText!,
                    style: GymTypography.body(
                      color: colors.muted,
                      fontSize: 11.5,
                    ),
                  ),
                ],
                if (_formError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _formError!,
                    style: GymTypography.body(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      key: const Key('ai-request-cancel'),
                      onPressed: _saving ? null : _cancel,
                      child: const Text('CANCEL'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const Key('ai-request-accept'),
                      onPressed: _saving ? null : _confirm,
                      child: Text(widget.acceptLabel),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

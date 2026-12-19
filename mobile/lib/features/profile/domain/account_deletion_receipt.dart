import 'package:flutter/foundation.dart';

@immutable
class AccountDeletionReceipt {
  const AccountDeletionReceipt({
    required this.deletionId,
    required this.status,
    required this.legalLogRetentionDays,
    this.completedAtUtc,
    this.erasedSummary = const {},
  });

  final String deletionId;
  final String status;
  final int legalLogRetentionDays;
  final DateTime? completedAtUtc;
  final Map<String, int> erasedSummary;
}

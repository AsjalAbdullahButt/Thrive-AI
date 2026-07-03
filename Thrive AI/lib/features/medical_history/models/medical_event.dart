import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// The category a medical event belongs to.
enum MedicalCategory { mental, physical, medication }

/// A selectable date window for filtering the medical timeline.
enum MedicalRange { allTime, last30Days, last6Months }

extension MedicalCategoryLabel on MedicalCategory {
  String get label => switch (this) {
    MedicalCategory.mental => 'Mental',
    MedicalCategory.physical => 'Physical',
    MedicalCategory.medication => 'Medication',
  };

  Color get color => switch (this) {
    MedicalCategory.mental => AppColors.teal,
    MedicalCategory.physical => AppColors.slate,
    MedicalCategory.medication => AppColors.warning,
  };
}

extension MedicalRangeLabel on MedicalRange {
  String get label => switch (this) {
    MedicalRange.allTime => 'All time',
    MedicalRange.last30Days => 'Last 30 days',
    MedicalRange.last6Months => 'Last 6 months',
  };
}

/// A single entry in the user's medical history.
class MedicalEvent {
  const MedicalEvent({
    required this.id,
    required this.emoji,
    required this.title,
    required this.category,
    required this.date,
    required this.dateTime,
    required this.provider,
    required this.summary,
    required this.details,
    required this.tags,
  });

  final String id;
  final String emoji;
  final String title;
  final MedicalCategory category;
  final String date;
  final DateTime dateTime;
  final String provider;
  final String summary;
  final String details;
  final List<String> tags;

  bool inRange(MedicalRange range, DateTime now) => switch (range) {
    MedicalRange.allTime => true,
    MedicalRange.last30Days => dateTime.isAfter(
      now.subtract(const Duration(days: 30)),
    ),
    MedicalRange.last6Months => dateTime.isAfter(
      DateTime(now.year, now.month - 6, now.day),
    ),
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'emoji': emoji,
    'title': title,
    'category': category.name,
    'date': date,
    'date_time': dateTime.toIso8601String(),
    'provider': provider,
    'summary': summary,
    'details': details,
    'tags': tags,
  };

  factory MedicalEvent.fromJson(Map<String, dynamic> json) => MedicalEvent(
    id: (json['id'] ?? '').toString(),
    emoji: (json['emoji'] ?? '').toString(),
    title: (json['title'] ?? '').toString(),
    category: MedicalCategory.values.asNameMap()[json['category']] ??
        MedicalCategory.physical,
    date: (json['date'] ?? '').toString(),
    dateTime:
        DateTime.tryParse((json['date_time'] ?? '').toString()) ??
        DateTime.now(),
    provider: (json['provider'] ?? '').toString(),
    summary: (json['summary'] ?? '').toString(),
    details: (json['details'] ?? '').toString(),
    tags: [for (final t in (json['tags'] as List? ?? const [])) t.toString()],
  );
}

import 'package:flutter/material.dart';

/// A single entry in the left navigation sidebar.
class SidebarItem {
  const SidebarItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.path,
  });

  final String id;
  final String label;
  final IconData icon;

  /// Route path this item navigates to.
  final String path;
}

class SidebarItems {
  SidebarItems._();

  static const SidebarItem home = SidebarItem(
    id: 'home',
    label: 'Home',
    icon: Icons.home_rounded,
    path: '/home',
  );

  static const SidebarItem allLessons = SidebarItem(
    id: 'all_lessons',
    label: 'All Lessons',
    icon: Icons.menu_book_rounded,
    path: '/lessons',
  );

  static const SidebarItem practiceVault = SidebarItem(
    id: 'practice_vault',
    label: 'Practice Vault',
    icon: Icons.headphones_rounded,
    path: '/practice',
  );

  static const SidebarItem assessments = SidebarItem(
    id: 'assessments',
    label: 'Assessments',
    icon: Icons.assignment_rounded,
    path: '/assessments',
  );

  static const SidebarItem savedWords = SidebarItem(
    id: 'saved_words',
    label: 'Saved Words',
    icon: Icons.bookmark_rounded,
    path: '/saved',
  );

  static const SidebarItem settings = SidebarItem(
    id: 'settings',
    label: 'Settings',
    icon: Icons.settings_rounded,
    path: '/settings',
  );

  static const List<SidebarItem> primary = [
    home,
    allLessons,
    practiceVault,
    assessments,
    savedWords,
  ];

  static const List<SidebarItem> footer = [
    settings,
  ];
}
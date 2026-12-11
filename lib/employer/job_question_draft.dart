import 'package:flutter/material.dart';

const interviewCategories = <String, String>{
  'motivation': 'Motivation',
  'technical': 'Job skills',
  'teamwork': 'Teamwork',
  'situational': 'Situation',
  'experience': 'Experience',
  'other': 'General',
};

String questionKey(String value) => value.toLowerCase().replaceAll(RegExp(r'[\p{P}\p{S}]', unicode: true), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

class InterviewQuestionDraft {
  final en = TextEditingController();
  String? category, aiModel;
  String source = 'manual';
  bool selected = true, edited = false, expanded = true, touched = false;
  bool get complete => en.text.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
    'textEn': en.text.trim(),
    'category': category,
    'source': source,
    'aiModel': source == 'ai' ? aiModel : null,
    'edited': source == 'ai' && edited,
  };

  void dispose() => en.dispose();
}

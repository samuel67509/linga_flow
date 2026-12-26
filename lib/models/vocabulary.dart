class Vocabulary {
  final String spanish;
  final String english;
  final String? exampleSentence;
  final String? pronunciation;
  final String? ttsText;
  final String? ttsLocale;

  const Vocabulary({
    required this.spanish,
    required this.english,
    this.exampleSentence,
    this.pronunciation,
    this.ttsText,
    this.ttsLocale,
  });

  factory Vocabulary.fromJson(Map<String, dynamic> json) {
    return Vocabulary(
      spanish: json['spanish'] as String,
      english: json['english'] as String,
      exampleSentence: json['exampleSentence'] as String?,
      pronunciation: json['pronunciation'] as String?,
      ttsText: json['ttsText'] as String?,
      ttsLocale: json['ttsLocale'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'spanish': spanish,
        'english': english,
        if (exampleSentence != null) 'exampleSentence': exampleSentence,
        if (pronunciation != null) 'pronunciation': pronunciation,
        if (ttsText != null) 'ttsText': ttsText,
        if (ttsLocale != null) 'ttsLocale': ttsLocale,
      };
}
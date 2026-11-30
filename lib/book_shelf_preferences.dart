import 'dart:convert';

class BookShelfPreferences {
  const BookShelfPreferences.defaults() : repeatFill = true;

  const BookShelfPreferences({this.repeatFill = true});

  final bool repeatFill;

  BookShelfPreferences copyWith({bool? repeatFill}) =>
      BookShelfPreferences(repeatFill: repeatFill ?? this.repeatFill);

  Map<String, Object> toJson() => {'repeatFill': repeatFill};

  String get record => jsonEncode(toJson());

  static BookShelfPreferences? tryParse(Object? value) {
    if (value is String) {
      try {
        value = jsonDecode(value);
      } on FormatException {
        return null;
      }
    }
    if (value is! Map ||
        value.containsKey('repeatFill') && value['repeatFill'] is! bool) {
      return null;
    }
    return BookShelfPreferences(
      repeatFill: value['repeatFill'] as bool? ?? true,
    );
  }

  static BookShelfPreferences parseOrDefault(Object? value) =>
      tryParse(value) ?? const BookShelfPreferences.defaults();

  @override
  bool operator ==(Object other) =>
      other is BookShelfPreferences && repeatFill == other.repeatFill;

  @override
  int get hashCode => repeatFill.hashCode;
}

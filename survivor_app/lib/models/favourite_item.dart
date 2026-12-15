enum FavouriteKind { route, meal }

class FavouriteItem {
  const FavouriteItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    this.highlight = false,
    this.category,
  });

  factory FavouriteItem.fromJson(Map<String, dynamic> json) => FavouriteItem(
        id: json['id'] as String,
        kind: FavouriteKind.values.byName(json['kind'] as String),
        title: json['title'] as String,
        subtitle: json['subtitle'] as String,
        highlight: json['highlight'] as bool? ?? false,
        category: json['category'] as String?,
      );

  final String id;
  final FavouriteKind kind;
  final String title;
  final String subtitle;

  final bool highlight;
  final String? category;

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'subtitle': subtitle,
        'highlight': highlight,
        'category': category,
      };
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/models/meal.dart';
import 'package:survivor_app/theme/app_theme.dart';
import 'package:survivor_app/widgets/meal_card.dart';

// Ids not listed in meal_wiki_titles.dart, so no Wikipedia lookup happens.
const _meal = Meal(
  id: 'test_meal',
  name: 'Test meatballs',
  category: 'Main Course',
  location: DiningLocation.kucukev,
  priceTl: 120,
  kcal: 350,
);

Widget _wrap(Widget child) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: ListView(children: [child])),
    );

void main() {
  testWidgets('renders the meal name and price', (tester) async {
    await tester.pumpWidget(_wrap(MealCard(
      meal: _meal,
      isFavourite: false,
      onToggleFavourite: () {},
    )));

    expect(find.text('Test meatballs'), findsOneWidget);
    expect(find.text('120 TL'), findsOneWidget);
    expect(find.text('350 kcal'), findsOneWidget);
  });

  testWidgets('favourite button calls the toggle callback', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_wrap(MealCard(
      meal: _meal,
      isFavourite: false,
      onToggleFavourite: () => taps++,
    )));

    expect(find.byIcon(Icons.favorite_outline_rounded), findsOneWidget);
    await tester.tap(find.byTooltip('Add to favourites'));
    expect(taps, 1);
  });

  testWidgets('shows the filled heart when favourite', (tester) async {
    await tester.pumpWidget(_wrap(MealCard(
      meal: _meal,
      isFavourite: true,
      onToggleFavourite: () {},
    )));

    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(find.byTooltip('Remove from favourites'), findsOneWidget);
  });

  testWidgets('shows the category tile when there is no image', (tester) async {
    await tester.pumpWidget(_wrap(MealCard(
      meal: _meal,
      isFavourite: false,
      onToggleFavourite: () {},
    )));

    expect(find.byType(CategoryTile), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('falls back to the category tile when imageUrl fails',
      (tester) async {
    // Widget tests answer every HTTP request with status 400.
    const meal = Meal(
      id: 'test_meal_img',
      name: 'Meal with image',
      category: 'Dessert',
      location: DiningLocation.piazza,
      imageUrl: 'https://example.invalid/meal.jpg',
    );
    await tester.pumpWidget(_wrap(MealCard(
      meal: meal,
      isFavourite: false,
      onToggleFavourite: () {},
    )));
    await tester.runAsync(() => Future<void>.delayed(
        const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();

    expect(find.byType(CategoryTile), findsOneWidget);
  });
}

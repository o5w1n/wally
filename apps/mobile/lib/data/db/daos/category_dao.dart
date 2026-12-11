import 'package:drift/drift.dart';

import '../tables.dart';
import '../wally_database.dart';

part 'category_dao.g.dart';

@DriftAccessor(tables: [Categories, CategoryRules])
class CategoryDao extends DatabaseAccessor<WallyDatabase>
    with _$CategoryDaoMixin {
  CategoryDao(super.db);

  Future<List<CategoryRule>> listActiveRules() {
    return (select(categoryRules)
          ..where((r) => r.deletedAt.isNull())
          ..orderBy([(r) => OrderingTerm.asc(r.createdAt)]))
        .get();
  }

  Future<String> idForSlug(String slug) async {
    final row = await (select(categories)
          ..where((c) => c.deletedAt.isNull() & c.slug.equals(slug)))
        .getSingleOrNull();
    if (row == null) {
      throw StateError('Unknown category slug: $slug');
    }
    return row.id;
  }

  Future<Map<String, String>> slugToIdMap() async {
    final rows = await (select(categories)..where((c) => c.deletedAt.isNull()))
        .get();
    return {for (final c in rows) c.slug: c.id};
  }
}

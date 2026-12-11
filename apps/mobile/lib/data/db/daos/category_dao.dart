import 'package:drift/drift.dart';

import '../tables.dart';
import '../wally_database.dart';

part 'category_dao.g.dart';

@DriftAccessor(tables: [Categories, CategoryRules])
class CategoryDao extends DatabaseAccessor<WallyDatabase>
    with _$CategoryDaoMixin {
  CategoryDao(super.db);

  Stream<List<Category>> watchActiveCategories() {
    return (select(categories)
          ..where((c) => c.deletedAt.isNull())
          ..orderBy([
            (c) => OrderingTerm.asc(c.sortOrder),
            (c) => OrderingTerm.asc(c.name),
          ]))
        .watch();
  }

  Future<List<Category>> listActiveCategories() {
    return (select(categories)
          ..where((c) => c.deletedAt.isNull())
          ..orderBy([
            (c) => OrderingTerm.asc(c.sortOrder),
            (c) => OrderingTerm.asc(c.name),
          ]))
        .get();
  }

  Stream<List<CategoryRule>> watchActiveRules() {
    return (select(categoryRules)
          ..where((r) => r.deletedAt.isNull())
          ..orderBy([(r) => OrderingTerm.asc(r.createdAt)]))
        .watch();
  }

  Future<List<CategoryRule>> listActiveRules() {
    return (select(categoryRules)
          ..where((r) => r.deletedAt.isNull())
          ..orderBy([(r) => OrderingTerm.asc(r.createdAt)]))
        .get();
  }

  Future<void> insertCategory(CategoriesCompanion row) {
    return into(categories).insert(row);
  }

  Future<void> updateCategory(String id, CategoriesCompanion fields) {
    return (update(categories)..where((c) => c.id.equals(id))).write(fields);
  }

  Future<void> softDeleteCategory(String id, int deletedAtUtcMs) {
    return (update(categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(deletedAt: Value(deletedAtUtcMs)),
    );
  }

  Future<void> insertRule(CategoryRulesCompanion row) {
    return into(categoryRules).insert(row);
  }

  Future<void> softDeleteRule(String id, int deletedAtUtcMs) {
    return (update(categoryRules)..where((r) => r.id.equals(id))).write(
      CategoryRulesCompanion(deletedAt: Value(deletedAtUtcMs)),
    );
  }

  Future<void> restoreRule(String id) {
    return (update(categoryRules)..where((r) => r.id.equals(id))).write(
      const CategoryRulesCompanion(deletedAt: Value(null)),
    );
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

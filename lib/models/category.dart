/// Thể loại / danh mục podcast. [id] là khoá mà nguồn dùng để lọc.
class Category {
  final String id;
  final String name;
  final String slug;
  final int total;

  const Category({
    required this.id,
    required this.name,
    required this.slug,
    this.total = 0,
  });

  @override
  bool operator ==(Object other) => other is Category && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

/// Mục "tất cả thể loại" (id rỗng = không lọc).
const Category kAllCategories = Category(id: '', name: 'Thể loại', slug: '');

/// Base class for all Convex schemas.
abstract class ConvexSchema {
  const ConvexSchema();
}

/// An ID type for a Convex schema.
class Id<T extends ConvexSchema> {
  final String value;
  const Id(this.value);
}

import 'package:dart_mappable/dart_mappable.dart';
import 'package:path/path.dart' as path;
import 'package:recase/recase.dart';
part 'functions_spec.mapper.dart';

class LibraryBuildContext {
  final Set<String> tableNames = {};
  final Map<(String?, String), String> files = {};
}

class FunctionBuildContext {
  static const String functionPreample = '''
// ignore_for_file: type=lint, unused_import, unnecessary_question_mark
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter
import "package:convex_flutter/convex_flutter_for_generated_code.dart";
import "dart:typed_data";
import "../schema.dart";
''';
  final Set<String> literalsBuffer = {};
  final Set<String> encodersBuffer = {};
  final StringBuffer typedefsBuffer = StringBuffer();
  final StringBuffer headerBuffer = StringBuffer(
    FunctionBuildContext.functionPreample,
  );
  final StringBuffer functionBuffer = StringBuffer();
  final Set<String> tableNames = {};
  FunctionBuildContext();
  String build() {
    return "$headerBuffer\n${literalsBuffer.join("\n")}\n${encodersBuffer.join("\n")}\n$typedefsBuffer\n$functionBuffer";
  }
}

@MappableClass()
class FunctionsSpec with FunctionsSpecMappable {
  static const String schemaPreample = '''
// ignore_for_file: type=lint, unused_import, unnecessary_question_mark
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter
import "dart:typed_data";
import "package:convex_flutter/convex_flutter_for_generated_code.dart";
''';
  final String url;
  List<FunctionSpec> functions;

  FunctionsSpec(this.url, this.functions);

  Map<(String?, String), String> generate() {
    // Filter out the internal functions
    functions = functions
        .where((function) => function.visibility.kind == VisibilityType.public)
        .toList();
    // Create a build context for the entire library
    final libContext = LibraryBuildContext();

    // Build each functions
    for (final function in functions) {
      function.generate(libContext);
    }

    // A list of tables was filled during the function generation.
    // We now need to build the schema.dart file
    final schemaBuffer = StringBuffer(schemaPreample);
    for (final tableName in libContext.tableNames) {
      schemaBuffer.writeln(
        "class ${tableName.pascalCase}Schema extends ConvexSchema {",
      );
      schemaBuffer.writeln("  const ${tableName.pascalCase}Schema();");
      schemaBuffer.writeln("}");
    }
    // Add the schema.dart file to the result
    libContext.files[(null, "schema.dart")] = schemaBuffer.toString();
    libContext.files[(null, "client.dart")] =
        """
// ignore_for_file: type=lint, unused_import, unnecessary_question_mark
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter
import 'package:convex_flutter/convex_flutter_for_generated_code.dart'
    as internal;

${libContext.files.entries.map((e) {
          if (e.key.$1 == null) {
            return "import '${e.key.$2}';";
          }
          return "import './${e.key.$1}/${e.key.$2}';";
        }).join("\n")}

class ConvexClient {
  static Future<void> init() async {
    await internal.ConvexClient.init(
      deploymentUrl: "$url",
      clientId: "flutter-rust-client",
    );
  }
}
""";

    return libContext.files;
  }
}

@MappableEnum(mode: ValuesMode.named)
enum FunctionType {
  @MappableValue('Query')
  query,
  @MappableValue('Mutation')
  mutation,
  @MappableValue('Action')
  action,
}

@MappableEnum(mode: ValuesMode.named)
enum VisibilityType {
  @MappableValue('public')
  public,
  @MappableValue('internal')
  internal,
}

@MappableClass()
class Visibility with VisibilityMappable {
  final VisibilityType kind;
  const Visibility(this.kind);
}

@MappableClass()
class FunctionSpec with FunctionSpecMappable {
  final JsType args;
  final JsType returns;
  final FunctionType functionType;
  final String identifier;
  final Visibility visibility;
  const FunctionSpec(
    this.args,
    this.returns,
    this.functionType,
    this.identifier,
    this.visibility,
  );

  String get folderName {
    final jsFileName = identifier.split(":").first;
    final baseName = path.basenameWithoutExtension(jsFileName);
    return baseName;
  }

  // String get fileName {
  //   final jsFileName = identifier.split(":").first;
  //   final baseName = path.basenameWithoutExtension(jsFileName);
  //   final dartFileName = "$baseName.dart";
  //   return dartFileName;
  // }

  String get functionName => identifier.split(":").last;

  void generate(LibraryBuildContext libraryContext) {
    final functionContext = FunctionBuildContext();
    // Create a typedef for the args
    if (args is JsAny) {
      functionContext.typedefsBuffer.writeln(
        "typedef ${functionName.pascalCase}Input = void;",
      );
    } else if (args is JsObject) {
      functionContext.typedefsBuffer.writeln(
        "typedef ${functionName.pascalCase}Input = ${args.dartType(functionContext)};",
      );
    } else {
      throw ArgumentError(
        'Function arguments must be either JsAny (for dynamic/any type) or JsObject (for structured object types). '
        'Found: ${args.type} for the function $functionName.',
      );
    }

    // Create a typedef for the returns
    if (returns is JsAny) {
      functionContext.typedefsBuffer.writeln(
        "typedef ${functionName.pascalCase}Output = void;",
      );
    } else {
      functionContext.typedefsBuffer.writeln(
        "typedef ${functionName.pascalCase}Output = ${returns.dartType(functionContext)};",
      );
    }
    final opperationType = switch (functionType) {
      FunctionType.query => "QueryOperation",
      FunctionType.mutation => "MutationOperation",
      FunctionType.action => "ActionOperation",
    };
    // NOTE: JsAny is considered a void type for args, but is valid for returns
    functionContext.functionBuffer.writeln("""
final ${functionName.camelCase} = $opperationType<
    ${functionName.pascalCase}Input, 
    ${functionName.pascalCase}Output
  >(
    '$functionName', 
    (input) => ${args.isVoid || args is JsAny ? "null" : "input._encode()"}, 
    (result) {
      return ${returns.isVoid ? "null" : returns.decoder(functionContext, "result")};
    }
  );""");

    // Build the encoders for the args
    args.buildEncoder(functionContext);
    // Build the encoders for the returns
    returns.buildEncoder(functionContext);

    // Add the table names to the set
    libraryContext.tableNames.addAll(functionContext.tableNames);

    // Add the function to the library context
    libraryContext.files[(folderName, "$functionName.dart")] = functionContext
        .build();
  }
}

@MappableClass()
class JsField with JsFieldMappable {
  final JsType fieldType;
  final bool optional;
  const JsField(this.fieldType, this.optional);

  bool isExclusivelyOptional(FunctionBuildContext context) {
    final type = fieldType.dartType(context);
    final nullable = type.endsWith("?");
    if (nullable && optional) {
      // This means that the field can be set to null, or not present at all
      // Dart does not have a good way to handle this.
      // For now, we will throw an error, however we could work around this
      // by creating a `Value` type like we do in drift.
      // This is an edge case, so we will throw an error for now.
      throw UnimplementedError(
        "A field cannot be both nullable and optional. If you are seeing this, please file an issue on GitHub.",
      );
    }
    return optional && !nullable;
  }

  String dartType(FunctionBuildContext context) {
    String type = fieldType.dartType(context);
    if (isExclusivelyOptional(context)) {
      type = "$type?";
    }
    return type;
  }

  // This is used to map the field to the correct key in the encodeMap function
  String mapping(FunctionBuildContext context, String fieldName) {
    if (isExclusivelyOptional(context)) {
      return "if (this.$fieldName != null) '$fieldName': this.$fieldName!${fieldType.encoding(context)}";
    }
    return "'$fieldName': this.$fieldName${fieldType.encoding(context)}";
  }

  String recordMapping(FunctionBuildContext context) {
    if (isExclusivelyOptional(context)) {
      return "if (entry.value != null) entry.key: entry.value${fieldType.encoding(context)}";
    }
    return "entry.key: entry.value${fieldType.encoding(context)}";
  }
}

@MappableClass(discriminatorKey: 'type')
sealed class JsType with JsTypeMappable {
  final String type;

  const JsType(this.type);

  /// The Dart type of this type as a string (e.g. 'dynamic', 'bool', 'String', 'double', 'int', 'Uint8List', etc.)
  String dartType(FunctionBuildContext context);

  /// Build an extension for this type so that it can be used in the encodeMap function
  void buildEncoder(FunctionBuildContext context);

  /// Code which needs to be ran to convert a dynamic type into this Type
  String decoder(FunctionBuildContext context, String objName);

  // What needs to be appended to the field to convert it to a value
  // that can be used in the encodeMap function
  String encoding(FunctionBuildContext context) {
    final type = dartType(context);
    String? suffix = switch (this) {
      JsLiteral() => ".value",
      JsUnion union when (union.isRealUnion) => ".value",
      JsRecord() => "._encode()",
      JsObject() => "._encode()",
      JsArray() => "._encode()",
      ConvexId() => ".value",
      _ => null,
    };
    if (suffix == null) {
      return "";
    }
    if (type.endsWith("?")) {
      suffix = "?$suffix";
    }
    return suffix;
  }

  bool get isVoid => false;
}

mixin PrimitiveMixin on JsType {
  @override
  String decoder(FunctionBuildContext context, String objName) {
    return "$objName as ${dartType(context)}";
  }

  @override
  void buildEncoder(FunctionBuildContext context) {}
}

@MappableClass(discriminatorValue: 'any')
class JsAny extends JsType with JsAnyMappable, PrimitiveMixin {
  const JsAny(super.type);
  @override
  String dartType(FunctionBuildContext context) => 'dynamic';
}

@MappableClass(discriminatorValue: 'boolean')
class JsBoolean extends JsType with JsBooleanMappable, PrimitiveMixin {
  const JsBoolean(super.type);
  @override
  String dartType(FunctionBuildContext context) => 'bool';
}

@MappableClass(discriminatorValue: 'string')
class JsString extends JsType with JsStringMappable, PrimitiveMixin {
  const JsString(super.type);
  @override
  String dartType(FunctionBuildContext context) => 'String';
}

@MappableClass(discriminatorValue: 'number')
class JsNumber extends JsType with JsNumberMappable, PrimitiveMixin {
  const JsNumber(super.type);
  @override
  String dartType(FunctionBuildContext context) => 'double';
}

@MappableClass(discriminatorValue: 'null')
class JsNull extends JsType with JsNullMappable, PrimitiveMixin {
  const JsNull(super.type);
  @override
  String dartType(FunctionBuildContext context) => 'Null';
  @override
  bool get isVoid => true;
}

@MappableClass(discriminatorValue: 'bigint')
class JsBigInt extends JsType with JsBigIntMappable, PrimitiveMixin {
  const JsBigInt(super.type);
  @override
  String dartType(FunctionBuildContext context) => 'int';
}

@MappableClass(discriminatorValue: 'bytes')
class JsBytes extends JsType with JsBytesMappable, PrimitiveMixin {
  const JsBytes(super.type);
  @override
  String dartType(FunctionBuildContext context) => 'Uint8List';
}

@MappableClass(discriminatorValue: 'literal')
class JsLiteral extends JsType with JsLiteralMappable {
  final dynamic value;
  const JsLiteral(this.value, super.type);

  String get _literalTypeName {
    // Remove any non-alphanumeric characters
    String buildValue = value.toString().replaceAll(
      RegExp(r'[^a-zA-Z0-9]'),
      '',
    );
    // Add "Literal" Suffix
    buildValue = "${buildValue}Literal";
    // Convert to pascal case
    buildValue = buildValue.pascalCase;
    // Append a dollar sign to the value
    buildValue = "\$$buildValue";
    return buildValue;
  }

  @override
  String dartType(FunctionBuildContext context) {
    // Ensure that this literal type can be encoded
    if (value is! String &&
        value is! int &&
        value is! double &&
        value is! bool &&
        value != null) {
      throw UnimplementedError(
        "Unsupported literal type: ${value.runtimeType} for value: $value",
      );
    }
    // A new type has to be created for every literal type
    context.literalsBuffer.add("""
class $_literalTypeName extends Literal {
  const $_literalTypeName();
  final value = ${value is String ? "'$value'" : value}; 
}""");
    return _literalTypeName;
  }

  @override
  void buildEncoder(FunctionBuildContext context) {}

  @override
  String decoder(FunctionBuildContext context, String objName) {
    return "$_literalTypeName()";
  }
}

@MappableClass(discriminatorValue: 'union')
class JsUnion extends JsType with JsUnionMappable {
  final List<JsType> value;
  const JsUnion(this.value, super.type);

  // Whether this uses the real union type, or is only a nullable type
  bool get isRealUnion => value.where((e) => e is! JsNull).length > 1;

  @override
  String dartType(FunctionBuildContext context) {
    final realTypes = value.where((e) => e is! JsNull).toList();
    final containsNull = value.any((e) => e is JsNull);
    if (realTypes.length > 9) {
      throw UnimplementedError(
        "Union types with more than 9 types are not supported. If you need more, feel free to submit an issue on GitHub.",
      );
    }
    if (realTypes.isEmpty) {
      throw UnimplementedError(
        "Your union most contain at least one type which is not null.",
      );
    }

    String type;
    // If there is only one type, then we can just return the type
    if (realTypes.length == 1) {
      type = realTypes[0].dartType(context);
    } else {
      // If there are multiple types, then we need to create a union type
      type =
          "Union${realTypes.length}<${realTypes.map((e) => e.dartType(context)).join(', ')}>";
    }
    if (containsNull) {
      type = "$type?";
    }
    return type;
  }

  @override
  void buildEncoder(FunctionBuildContext context) {
    for (var e in value) {
      e.buildEncoder(context);
    }
  }

  @override
  String decoder(FunctionBuildContext context, String objName) {
    if (!isRealUnion) {
      return value.first.decoder(context, objName);
    }
    final realTypes = value.where((e) => e is! JsNull);
    return """union${realTypes.length}<${realTypes.map((e) => e.dartType(context)).join(', ')}>($objName)""";
  }
}

@MappableClass(discriminatorValue: 'record')
class JsRecord extends JsType with JsRecordMappable {
  final JsType keys;
  final JsField values;
  const JsRecord(this.keys, this.values, super.type);
  @override
  String dartType(FunctionBuildContext context) {
    if (keys is! JsString) {
      throw UnimplementedError(
        "Record keys must be a string. If you are seeing this, please file an issue on GitHub.",
      );
    }
    return "Map<String, ${values.dartType(context)}>";
  }

  @override
  void buildEncoder(FunctionBuildContext context) {
    final type = dartType(context);

    final encoder =
        """
extension on $type {
  BTreeMapStringValue _encode() {
    return encodeMap({
      for (final entry in this.entries) ${values.recordMapping(context)}
    });
  }
}
""";
    context.encodersBuffer.add(encoder);
    // Build the encoder for the values
    values.fieldType.buildEncoder(context);
  }

  @override
  String decoder(FunctionBuildContext context, String objName) {
    return """
($objName as Map).map<String, ${values.fieldType.dartType(context)}>((k, v) => MapEntry(k, ${values.fieldType.decoder(context, "v")}))
""";
  }
}

@MappableClass(discriminatorValue: 'object')
class JsObject extends JsType with JsObjectMappable {
  final Map<String, JsField> value;
  const JsObject(this.value, super.type);

  @override
  bool get isVoid => value.isEmpty;

  @override
  String dartType(FunctionBuildContext context) {
    if (value.isEmpty) {
      return "void";
    }
    return "({ ${value.entries.map((e) => "${e.value.dartType(context)} ${e.key}").join(', ')} })";
  }

  @override
  void buildEncoder(FunctionBuildContext context) {
    if (value.isNotEmpty) {
      final type = dartType(context);
      final encoder =
          """
extension on $type {
  BTreeMapStringValue _encode() {
    return encodeMap({
      ${value.entries.map((e) => e.value.mapping(context, e.key)).join(", ")}
    });
  }
}
""";
      context.encodersBuffer.add(encoder);
    }

    // Build the encoders for the values
    for (var e in value.entries) {
      e.value.fieldType.buildEncoder(context);
    }
  }

  @override
  String decoder(FunctionBuildContext context, String objName) {
    return """
(${value.entries.map((e) => "${e.key}: ${e.value.fieldType.decoder(context, "$objName['${e.key}']")}").join(', ')})
""";
  }
}

@MappableClass(discriminatorValue: 'array')
class JsArray extends JsType with JsArrayMappable {
  final JsType value;
  const JsArray(this.value, super.type);
  @override
  String dartType(FunctionBuildContext context) {
    return "List<${value.dartType(context)}>";
  }

  @override
  void buildEncoder(FunctionBuildContext context) {
    final type = dartType(context);

    final encoder =
        """
extension on $type {
  List<dynamic>  _encode() {
    ${value.encoding(context) != "" ? "return map((e) => e${value.encoding(context)}).toList();" : "return this;"}
  }
}
""";
    context.encodersBuffer.add(encoder);
    // Build the encoder for the values
    value.buildEncoder(context);
  }

  @override
  String decoder(FunctionBuildContext context, String objName) {
    return "($objName as List).map((e) => ${value.decoder(context, "e")}).toList()";
  }
}

@MappableClass(discriminatorValue: 'id')
class ConvexId extends JsType with ConvexIdMappable {
  final String tableName;
  const ConvexId(this.tableName, super.type);
  @override
  String dartType(FunctionBuildContext context) {
    context.tableNames.add(tableName);
    return "Id<${tableName.pascalCase}Schema>";
  }

  @override
  void buildEncoder(FunctionBuildContext context) {}

  @override
  String decoder(FunctionBuildContext context, String objName) {
    return "Id<${tableName.pascalCase}Schema>($objName as String)";
  }
}

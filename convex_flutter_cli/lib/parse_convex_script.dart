// ignore: constant_identifier_names
const PARSE_CONVEX_SCRIPT = r'''
import { Project, Type, TypeAliasDeclaration } from "ts-morph";
import { ts } from "@ts-morph/common";

export function main() {
  // Create a project and load the file
  const project = new Project();
  project.createSourceFile("<FILEPATH>", `<FILECONTENT>`);

  // Parse the PublicApiType
  let PublicApiTypeAlias = project
    .getSourceFileOrThrow("<FILEPATH>")
    .getTypeAliasOrThrow("PublicApiType");
  let PublicApiType = PublicApiTypeAlias.getType();
  let PublicApiTypeProperties = PublicApiType.getProperties();

  /// Parse the tasks property
  let tasksProperty = PublicApiTypeProperties.find(
    property => property.getName() === "tasks",
  );
  const tasksPropertyType =
    tasksProperty?.getTypeAtLocation(PublicApiTypeAlias);

  /// Parse the keys of the tasks property as functions
  const functionsProperties = tasksPropertyType?.getProperties();

  const results: {
    name: string;
    type: string;
    input: TypeContainer;
    output: TypeContainer;
    componentPath: string | null;
  }[] = [];

  // Iterate over the functions properties and parse the type text
  // using a regex to extract the structured data
  for (let fn of functionsProperties || []) {
    const fnTypeText = fn.getTypeAtLocation(PublicApiTypeAlias);

    // Ensure that the function type is a FunctionReference
    const aliasSymbol = fnTypeText.getAliasSymbol();
    if (aliasSymbol?.getName() != "FunctionReference") {
      throw new Error(
        `Failed to extract type arguments for ${fn.getName()}. Unexpected function type: ${aliasSymbol?.getName()}. Expected 'FunctionReference'.`,
      );
    }

    // Extract the type arguments
    const typeArguments = fnTypeText.getAliasTypeArguments();

    // The 1st type argument is the function type
    // Ensure that this is one of 'query', 'mutation', 'action'
    const fnType = typeArguments[0].getText().replace(/"/g, "");
    if (fnType != "query" && fnType != "mutation" && fnType != "action") {
      throw new Error(
        `Failed to extract type arguments for ${fn.getName()}. Unexpected function type: ${fnType}. Expected one of 'query', 'mutation', 'action'.`,
      );
    }
    const args = typeArguments.at(2);
    const serializedArgs: TypeContainer = args
      ? serializeType(args, PublicApiTypeAlias)
      : { type: "any" };
    const returnType = typeArguments.at(3);
    const serializedReturnType: TypeContainer = returnType
      ? serializeType(returnType, PublicApiTypeAlias)
      : { type: "any" };

    // The last type argument is the component path which is optional
    const componentPath = typeArguments.at(4)?.getText() || null;

    results.push({
      name: fn.getName(),
      type: fnType,
      input: serializedArgs,
      output: serializedReturnType,
      componentPath: componentPath,
    });
  }
  console.log(JSON.stringify(results));
}

function serializeType(
  type: Type<ts.Type>,
  PublicApiTypeAlias: TypeAliasDeclaration,
): TypeContainer {
  // Check for the primitive types (any, boolean, string, number, bigint, null)
  if (type.isAny()) {
    return { type: "any" };
  }
  if (type.isBoolean()) {
    return { type: "boolean" };
  }
  if (type.isString()) {
    return { type: "string" };
  }
  if (type.isNumber()) {
    return { type: "number" };
  }
  if (type.isBigInt()) {
    return { type: "BigInt" };
  }
  if (type.isNull()) {
    return { type: "null" };
  }

  // Check for the union types (e.g. string | number)
  if (type.isUnion()) {
    const unionTypes = type.getUnionTypes();
    const serializedTypes: TypeContainer[] = [];
    for (const unionType of unionTypes) {
      serializedTypes.push(serializeType(unionType, PublicApiTypeAlias));
    }
    return { type: "union", types: serializedTypes };
  }
  // Check for the array types (e.g. string[])
  if (type.isArray()) {
    const arrayElementType = type.getArrayElementTypeOrThrow();
    return {
      type: "array",
      elementType: serializeType(arrayElementType, PublicApiTypeAlias),
    };
  }
  // Check for literal types
  if (type.isLiteral()) {
    if (type.isStringLiteral()) {
      return {
        type: "literal",
        literalType: { type: "string" },
        value: type.getText(),
      };
    }
    if (type.isNumberLiteral()) {
      return {
        type: "literal",
        literalType: { type: "number" },
        value: type.getText(),
      };
    }
    if (type.isBigIntLiteral()) {
      return {
        type: "literal",
        literalType: { type: "BigInt" },
        value: type.getText(),
      };
    }
    if (type.isBooleanLiteral()) {
      return {
        type: "literal",
        literalType: { type: "boolean" },
        value: type.getText(),
      };
    }
    // We don't support more complex literal types
    // This is becuase we would need to know how to recontruct the type
    // from the non-js side.
    // If you really need this, feel free to contribute to the project.
    throw new Error("Unsupported literal type: " + type.getText());
  }

  // Check for the Id type (e.g. Id<"tasks">)
  if (type?.getAliasSymbol()?.getName() === "Id") {
    const idType = type.getAliasTypeArguments()[0].getText();
    return { type: "id", idType: idType };
  }

  // Check for the ArrayBuffer type (e.g. ArrayBuffer)
  if (type?.getText() === "ArrayBuffer") {
    return { type: "ArrayBuffer" };
  }

  // Check for the inline object types (e.g. { isCompleted: boolean; text: string; })
  if (type.isAnonymous() && type.isObject()) {
    const properties = type.getProperties();
    const serializedFields: Record<string, TypeContainer> = {};
    for (const property of properties) {
      let propertyType = property.getTypeAtLocation(PublicApiTypeAlias);
      serializedFields[property.getName()] = serializeType(
        propertyType,
        PublicApiTypeAlias,
      );
    }
    return { type: "object", properties: serializedFields };
  }

  if (type?.getAliasSymbol()?.getName() === "Record") {
    const keyType = type.getAliasTypeArguments()[0];
    const valueType = type.getAliasTypeArguments()[1];
    return {
      type: "record",
      keyType: serializeType(keyType, PublicApiTypeAlias),
      valueType: serializeType(valueType, PublicApiTypeAlias),
    };
  }

  throw new Error("Unsupported type: " + type.getText());
}

type PrimitiveTypes =
  | "any"
  | "boolean"
  | "string"
  | "number"
  | "null"
  | "BigInt"
  | "ArrayBuffer";

type TypeContainer =
  | LiteralType
  | PrimitiveType
  | UnionType
  | ObjectType
  | ArrayType
  | RecordType
  | IdType;

type PrimitiveType = {
  type: PrimitiveTypes;
};

type UnionType = {
  type: "union";
  types: TypeContainer[];
};

type ObjectType = {
  type: "object";
  properties: {
    [key: string]: TypeContainer;
  };
};

type ArrayType = {
  type: "array";
  elementType: TypeContainer;
};

type RecordType = {
  type: "record";
  keyType: TypeContainer;
  valueType: TypeContainer;
};

type LiteralType = {
  type: "literal";
  literalType: TypeContainer;
  value: string;
};
type IdType = {
  type: "id";
  idType: string;
};

main();

''';

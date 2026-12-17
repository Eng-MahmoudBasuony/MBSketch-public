import 'package:mcp_dart/mcp_dart.dart';

const readHints = ToolAnnotations(
  readOnlyHint: true,
  destructiveHint: false,
  openWorldHint: false,
);

const writeHints = ToolAnnotations(
  readOnlyHint: false,
  destructiveHint: true,
  openWorldHint: false,
);

JsonObject closedSchema(Map<String, JsonSchema> fields) => JsonSchema.object(
  properties: fields,
  required: fields.keys.toList(),
  additionalProperties: false,
);

JsonObject pageSchema(Map<String, JsonSchema> fields) => JsonSchema.object(
  properties: fields,
  required: fields.keys.where((key) => key != 'nextCursor').toList(),
  additionalProperties: false,
);

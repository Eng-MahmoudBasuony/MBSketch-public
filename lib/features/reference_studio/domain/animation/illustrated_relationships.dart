part of 'illustrated_connections.dart';

class DirectorIllustratedRelationship {
  const DirectorIllustratedRelationship(
    this.from,
    this.to,
    this.name,
    this.evidence,
    this.stroke,
    this.via,
  );
  final String from, to, name, evidence, stroke;
  final List<String> via;
}

List<DirectorIllustratedRelationship> parseIllustratedRelationships(
  Map<String, dynamic> response,
  Set<String> graphicIds,
  String narration, {
  bool requireVia = false,
}) {
  final raw = response['links'];
  if (raw is! List || raw.length > directorIllustratedConnectionLimit) {
    throw const FormatException(directorIllustratedRelationsInvalid);
  }
  String normalized(String text) =>
      text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  final source = normalized(narration), seen = <(String, String)>{};
  final result = <DirectorIllustratedRelationship>[];
  for (final value in raw) {
    if (value is! Map ||
        value['from'] is! String ||
        value['to'] is! String ||
        !graphicIds.contains(value['from']) ||
        !graphicIds.contains(value['to']) ||
        value['from'] == value['to'] ||
        value['name'] is! String ||
        (value['name'] as String).trim().isEmpty ||
        (value['name'] as String).length > 160 ||
        value['evidence'] is! String ||
        (value['evidence'] as String).trim().isEmpty ||
        (value['evidence'] as String).length > 400 ||
        !source.contains(normalized(value['evidence'] as String)) ||
        value['stroke'] is! String ||
        !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value['stroke'] as String)) {
      throw const FormatException(directorIllustratedRelationsInvalid);
    }
    final from = value['from'] as String, to = value['to'] as String;
    final via = value.containsKey('via')
        ? value['via']
        : (requireVia ? null : const <String>[]);
    if (via is! List ||
        via.length > directorIllustratedConnectionLimit ||
        via.any(
          (id) =>
              id is! String ||
              !graphicIds.contains(id) ||
              id == from ||
              id == to,
        ) ||
        via.toSet().length != via.length) {
      throw const FormatException(directorIllustratedRelationsInvalid);
    }
    if (!seen.add((from, to))) {
      throw const FormatException(directorIllustratedRelationsInvalid);
    }
    result.add(
      DirectorIllustratedRelationship(
        from,
        to,
        value['name'],
        value['evidence'],
        value['stroke'],
        List.unmodifiable(via.cast<String>()),
      ),
    );
  }
  final direct = result.where((link) => link.via.isEmpty).toList();
  final edges = {for (final link in direct) (link.from, link.to)};
  for (final link in result.where((link) => link.via.isNotEmpty)) {
    final path = [link.from, ...link.via, link.to];
    for (var i = 1; i < path.length; i++) {
      if (!edges.contains((path[i - 1], path[i]))) {
        throw const FormatException(directorIllustratedRelationsInvalid);
      }
    }
  }
  // A mediated relationship is already represented by its complete grounded
  // path. Drawing another direct edge would change the taught graph semantics.
  return List.unmodifiable(direct);
}

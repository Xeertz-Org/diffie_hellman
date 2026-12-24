import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

// dart_apitool skips @override members, so adding an interface can look like
// removing existing fields. Leave inherited methods and accessors alone.
final class _FieldOverrides extends RecursiveAstVisitor<void> {
  final annotations = <Annotation>[];

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    for (final annotation in node.metadata) {
      if (annotation.toSource() == '@override') annotations.add(annotation);
    }
  }
}

void main(List<String> snapshots) {
  for (final root in snapshots) {
    final lib = Directory('$root/lib');
    final entries = lib.listSync(recursive: true, followLinks: false);
    for (final file in entries.whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      var source = file.readAsStringSync();
      if (!source.contains('@override')) continue;
      final overrides = _FieldOverrides();
      parseString(content: source, path: file.path).unit.accept(overrides);
      for (final node in overrides.annotations.reversed) {
        source = source.replaceRange(node.offset, node.end, ' ');
      }
      if (overrides.annotations.isNotEmpty) file.writeAsStringSync(source);
    }
  }
}

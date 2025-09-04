import 'package:convex_flutter_example/__generated/client.dart';
import 'package:flutter/material.dart';

Future<void> main() async {
  await ConvexClient.init();
  runApp(MaterialApp());
}

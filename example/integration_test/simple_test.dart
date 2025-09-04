import 'package:convex_flutter_example/__generated/client.dart';
import 'package:convex_flutter_example/__generated/tasks.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => await ConvexClient.init());
  test("simple-test", () async {
    final response = query1.execute((i: "Hi"));
    expect(response, (i: "Hi"));
  });
}

[] Check for reserved words

# convex_flutter

A Flutter package for Convex backend integration, enabling developers to interact with Convex services, manage data, and build applications with real-time synchronization.

This package is a wrapper around the [Convex Rust library](https://github.com/get-convex/convex-rs), and provides a Dart API for interacting with Convex.


# Installation

```
flutter pub add convex_flutter
```

# Usage


```dart
// Initialize the client
final client = await ConvexClient.init(
  deploymentUrl: "https://my-app.convex.cloud",
  clientId: "flutter-app-1.0"
);

// Execute a query
final result = await client.query(
  "messages:list",
  {"limit": "10"}
);

// Subscribe to real-time updates
final subscription = await client.subscribe(
  name: "messages:list",
  args: {},
  onUpdate: (value) {
    print("New messages: $value");
  },
  onError: (message, value) {
    print("Error: $message");
  }
);

// Execute a mutation
await client.mutation(
  name: "messages:send",
  args: {
    "body": "Hello!",
    "author": "User123"
  }
);

// Cancel subscription when done
subscription.cancel();
```

# Contributing

Contributions are welcome! Please feel free to open an issue or a pull request.

# License

This project is licensed under the MIT License - see the [LICENSE.md](LICENSE.md) file for details.
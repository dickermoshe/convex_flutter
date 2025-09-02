import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:config/config.dart';
import 'package:convex_flutter_cli/parse_convex_script.dart';
import 'package:path/path.dart' as path;
import 'package:cli_tools/cli_tools.dart';

final Logger logger = StdOutLogger(LogLevel.info);
final cleanupOperations = <Function()>[];
void main(List<String> args) async {
  final runner = BetterCommandRunner(
    "convex_flutter_cli",
    "The Convex Flutter CLI",
    env: Platform.environment,
    globalOptions: [StandardGlobalOption.quiet, StandardGlobalOption.verbose],
    setLogLevel: ({commandName, required parsedLogLevel}) {
      if (parsedLogLevel == CommandRunnerLogLevel.verbose) {
        logger.logLevel = LogLevel.debug;
      } else if (parsedLogLevel == CommandRunnerLogLevel.quiet) {
        logger.logLevel = LogLevel.error;
      } else {
        logger.logLevel = LogLevel.info;
      }
    },
  );
  runner.addCommand(GenerateCommand());
  try {
    await runner.run(args);
  } finally {
    for (final operation in cleanupOperations) {
      operation();
    }
  }
}

class GenerateCommand extends BetterCommand<GenerateOptions, void> {
  GenerateCommand() : super(options: GenerateOptions.values);
  @override
  final name = 'generate';

  @override
  final description = 'Generate the Dart code for the Convex Project';

  @override
  FutureOr<void>? runWithConfig(Configuration<GenerateOptions> config) async {
    final dartProjectRoot = config.value(GenerateOptions.dartProjectRoot);
    final jsProjectRoot = config.value(GenerateOptions.jsProjectRoot);
    final tempDir = Directory.systemTemp.createTempSync("convex_flutter_cli");
    cleanupOperations.add(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    // Ensure that bun is installed
    {
      final result = Process.runSync("bun", ["--version"], runInShell: true);
      if (result.exitCode != 0) {
        logger.errorExit(
          "Running bun --version failed with exit code ${result.exitCode}. Install bun and try again.",
        );
      }
    }

    // Ensure that the Dart project has a pubspec.yaml
    {
      final pubspec = File(path.join(dartProjectRoot.path, "pubspec.yaml"));
      if (!pubspec.existsSync()) {
        logger.errorExit("pubspec.yaml not found in $dartProjectRoot.");
      }
    }
    // Ensure that the JS project has a package.json

    final packageJson = File(path.join(jsProjectRoot.path, "package.json"));
    if (!packageJson.existsSync()) {
      logger.errorExit("package.json not found in $jsProjectRoot.");
    }

    // Ensure that a `convex` folder exists in the JS project
    {
      final convexFolder = Directory(path.join(jsProjectRoot.path, "convex"));
      if (!convexFolder.existsSync()) {
        logger.errorExit("convex folder not found in $jsProjectRoot.");
      }
    }
    // Generate a typescript file for the JS project

    await logger.progress(
      "Generating a typescript file for the JS project",
      () async {
        final result = await Process.run(
          "bunx",
          [
            "convex-helpers",
            "ts-api-spec",
            "--output-file",
            path.join(tempDir.path, "convex"),
          ],
          runInShell: true,
          workingDirectory: jsProjectRoot.path,
        );
        if (result.exitCode != 0) {
          logger.error(result.stderr);
          logger.errorExit(
            "Failed to generate a typescript file for the JS project.\n",
          );
        }
        return true;
      },
    );

    // Read the typescript file
    final String tsFileContent;
    {
      final tsFile = File(path.join(tempDir.path, "convex.ts"));
      if (!tsFile.existsSync()) {
        logger.errorExit("convex.ts not found in $tempDir.");
      }
      tsFileContent = tsFile.readAsStringSync();
      if (logger.logLevel == LogLevel.debug) {
        logger.info("Convex Typescript Type Definition: $tsFileContent");
      }
    }
    // Create the js script to parse the typescript file
    final parserScript = File(path.join(tempDir.path, "parse_convex.ts"));

    await logger.progress(
      "Creating the js script to parse the typescript file",
      () async {
        final parseConvexScript = PARSE_CONVEX_SCRIPT
            .replaceAll("<FILEPATH>", "temp_convex.ts")
            .replaceAll("<FILECONTENT>", tsFileContent);
        if (logger.logLevel == LogLevel.debug) {
          logger.info(
            "Typescript script to parse the convex type definition:\n$parseConvexScript",
          );
        }

        await parserScript.writeAsString(parseConvexScript);
        return true;
      },
    );
    late final String parseResult;
    // Run the js script
    await logger.progress(
      "Running the js script to parse the typescript file",
      () async {
        final result = await Process.run(
          "bun",
          ["run", "parse_convex.ts"],
          runInShell: true,
          workingDirectory: tempDir.path,
        );
        if (result.exitCode != 0) {
          logger.error(result.stderr);
          logger.errorExit(
            "Failed to run the js script to parse the typescript file.\n",
          );
        }
        parseResult = result.stdout;
        return true;
      },
    );
    if (logger.logLevel == LogLevel.debug) {
      logger.info("Raw Parse Result: $parseResult");
    }
    final decodedParseResult = json.decode(parseResult);
    if (logger.logLevel == LogLevel.debug) {
      logger.info("Decoded Parse Result: $decodedParseResult");
    }
  }
}

enum GenerateOptions<V> implements OptionDefinition<V> {
  dartProjectRoot(
    DirOption(
      argName: 'dart-project-root',
      mode: PathExistMode.mustExist,
      helpText: 'The root of the Dart project.',
      fromDefault: _getCurrentDir,
    ),
  ),
  jsProjectRoot(
    DirOption(
      argName: 'js-project-root',
      mode: PathExistMode.mustExist,
      helpText: 'The root of the JS project.',
      fromDefault: _getCurrentDir,
    ),
  ),
  configFile(
    FileOption(
      argName: 'config',
      helpText: 'The path to the config file',
      fromDefault: _defaultConfigFile,
      mode: PathExistMode.mayExist,
    ),
  ),
  outputDir(
    DirOption(
      argName: 'output-dir',
      mode: PathExistMode.mayExist,
      helpText: 'The output directory of the generated dart files.',
      fromCustom: _defaultOutputDir,
      fromDefault: _getCurrentDir,
    ),
  ),
  jsRuntime(
    StringOption(
      allowedValues: ["npm", "bun", "pnpm"],
      argName: 'js-runtime',
      helpText: 'The runtime to use for the JS project.',
      defaultsTo: "npm",
    ),
  );

  static Directory _getCurrentDir() {
    return Directory.current;
  }

  static File _defaultConfigFile() {
    return File(path.join(_getCurrentDir().path, "convex_flutter.yaml"));
  }

  static Directory _defaultOutputDir(
    Configuration<OptionDefinition<dynamic>> cfg,
  ) {
    return Directory(
      path.join(
        cfg.value(GenerateOptions.dartProjectRoot).path,
        "lib",
        "__generated",
      ),
    );
  }

  const GenerateOptions(this.option);

  @override
  final ConfigOptionBase<V> option;
}

extension on Logger {
  void errorExit(String message) {
    error(message);

    if (logLevel == LogLevel.debug) {
      print("\n${StackTrace.current}");
    } else {
      print("\nRun with --verbose to see the full stack trace.");
    }
    for (final operation in cleanupOperations) {
      operation();
    }
    exit(1);
  }
}

//   final logger = StdOutLogger(logLevel);
//   final config = Configuration.resolve(
//     options: ConvexFlutterOption.values,
//     args: args,
//     env: Platform.environment,
//     configBroker: FileConfigBroker(),
//   );

//   /// Handle the help flag
//   if (args.firstOrNull == "--help") {
//     print(config.usage);
//     return;
//   }

//   // Ensure that the Dart project has a lib directory
// }

// Directory getCurrentDir() {
//   return Directory.current;
// }

// File defaultConfigFile() {
//   return File(path.join(getCurrentDir().path, "convex_flutter.yaml"));
// }

// Directory defaultOutputDir(Configuration<OptionDefinition<dynamic>> cfg) {
//   return Directory(
//     path.join(
//       cfg.value(ConvexFlutterOption.dartProjectRoot).path,
//       "lib",
//       "__generated",
//     ),
//   );
// }

// enum ConvexFlutterOption<V> implements OptionDefinition<V> {
//   dartProjectRoot(
//     DirOption(
//       argName: 'dart-project-root',
//       mode: PathExistMode.mustExist,
//       helpText: 'The root of the Dart project.',
//       fromDefault: getCurrentDir,
//     ),
//   ),
//   jsProjectRoot(
//     DirOption(
//       argName: 'js-project-root',
//       mode: PathExistMode.mustExist,
//       helpText: 'The root of the JS project.',
//       fromDefault: getCurrentDir,
//     ),
//   ),
//   configFile(
//     FileOption(
//       argName: 'config',
//       helpText: 'The path to the config file',
//       fromDefault: defaultConfigFile,
//       mode: PathExistMode.mayExist,
//     ),
//   ),
//   outputDir(
//     DirOption(
//       argName: 'output-dir',
//       mode: PathExistMode.mayExist,
//       helpText: 'The output directory of the generated dart files.',
//       fromCustom: defaultOutputDir,
//       fromDefault: getCurrentDir,
//     ),
//   );

//   const ConvexFlutterOption(this.option);

//   @override
//   final ConfigOptionBase<V> option;
// }

// class FileConfigBroker implements ConfigurationBroker {
//   ConfigurationSource? _configSource;

//   FileConfigBroker();

//   @override
//   String? valueOrNull(final String key, final Configuration cfg) {
//     if (_configSource == null) {
//       final configFile = cfg.value(ConvexFlutterOption.configFile);
//       if (configFile.existsSync()) {
//         _configSource = ConfigurationParser.fromFile(configFile.path);
//       }
//     }

//     final value = _configSource?.valueOrNull(key);
//     return value is String ? value : null;
//   }
// }

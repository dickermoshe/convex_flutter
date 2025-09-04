import 'dart:async';
import 'dart:io';

import 'package:config/config.dart';
import 'package:convex_flutter_cli/src/functions_spec.dart';

import 'package:path/path.dart' as path;
import 'package:cli_tools/cli_tools.dart';
import 'package:dart_style/dart_style.dart';

final Logger logger = StdOutLogger(LogLevel.info);

/// Operations which should be performed when the command finishes
final cleanupOperations = <Function()>[];

/// Operations which should be performed if the command fails
final onErrorCleanupOperations = <Function()>[];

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
  } catch (_) {
    for (final operation in onErrorCleanupOperations) {
      operation();
    }
    rethrow;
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
    final production = config.value(GenerateOptions.production);
    final outputDir = config.value(GenerateOptions.outputDir);

    /// Add a cleanup operation to delete the output directory if the command fails
    // onErrorCleanupOperations.add(() {
    //   if (outputDir.existsSync()) {
    //     outputDir.deleteSync(recursive: true);
    //   }
    // });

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
      final pubspecFile = File(path.join(dartProjectRoot.path, "pubspec.yaml"));
      if (!pubspecFile.existsSync()) {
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
    // Get the functions from the JS project
    late final FunctionsSpec spec;
    await logger.progress("Fetching functions from Convex ", () async {
      final result = await Process.run(
        "bunx",
        ["convex", "function-spec", ?(production ? "prod" : null)],
        runInShell: true,
        workingDirectory: jsProjectRoot.path,
      );
      if (result.exitCode != 0) {
        logger.errorExit(
          "Failed to fetch functions from Convex: ${result.stderr}",
        );
      }
      logger.debug("Functions from Convex:\n${result.stdout}");
      try {
        spec = FunctionsSpecMapper.fromJson(result.stdout);
      } catch (e) {
        logger.error("Failed to parse functions from Convex");
        rethrow;
      }
      return true;
    });

    final files = spec.generate();

    final formatter = DartFormatter(
      languageVersion: DartFormatter.latestLanguageVersion,
    );
    await logger.progress(
      "Generating the dart code for the operations",
      () async {
        try {
          if (await outputDir.exists()) {
            await outputDir.delete(recursive: true);
          }
          await outputDir.create(recursive: true);
        } catch (_) {
          logger.errorExit("Failed to create the output directory $outputDir.");
        }
        for (var MapEntry(key: name, value: content) in files.entries) {
          final File file;
          if (name.$1 == null) {
            file = File(path.join(outputDir.path, name.$2));
          } else {
            final dir = Directory(path.join(outputDir.path, name.$1));
            if (!(await dir.exists())) {
              await dir.create(recursive: true);
            }
            file = File(path.join(outputDir.path, name.$1, name.$2));
          }
          logger.debug("Generating $file...");

          try {
            content = formatter.format(content);
          } catch (_) {
            logger.warning(
              "Unable to format $name, the generated code may have syntax errors.",
            );
          }

          await file.writeAsString(content);
        }
        return true;
      },
    );
  }
}

enum GenerateOptions<V> implements OptionDefinition<V> {
  dartProjectRoot(
    DirOption(
      argName: 'dart-project-root',
      argAbbrev: "d",
      configKey: "dart_project",
      mode: PathExistMode.mustExist,
      helpText: 'The root of the Dart project.',
      fromDefault: _getCurrentDir,
    ),
  ),
  jsProjectRoot(
    DirOption(
      argName: 'js-project-root',
      argAbbrev: "j",
      configKey: "js_project",
      mode: PathExistMode.mustExist,
      helpText: 'The root of the JS project.',
      fromDefault: _getCurrentDir,
    ),
  ),
  configFile(
    FileOption(
      argName: 'config',
      argAbbrev: "c",

      helpText: 'The path to the config file',
      fromDefault: _defaultConfigFile,
      mode: PathExistMode.mayExist,
    ),
  ),
  outputDir(
    DirOption(
      argName: 'output-dir',
      argAbbrev: "o",
      configKey: "output_dir",
      mode: PathExistMode.mayExist,
      helpText: 'The output directory of the generated dart files.',
      fromCustom: _defaultOutputDir,
      fromDefault: _getCurrentDir,
    ),
  ),
  production(
    FlagOption(
      argName: 'production',
      argAbbrev: "p",
      configKey: "production",
      helpText:
          'Generate the schema from the production deployment (default: development).',
      defaultsTo: false,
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
    throw Exception(message);
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';

void main() async {
  await Setup.run();
  runApp(const ProviderScope(child: AmPmApp()));
}

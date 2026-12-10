import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/cores/network/online_features_notifier.dart';
import 'package:am_pm/features/gemini/data/gemini_repository.dart';
import 'package:am_pm/features/gemini/domain/gemini_config.dart';
import 'package:am_pm/features/gemini/presentation/notifiers/gemini_settings_notifier.dart';

/// Settings > Online features card for optional Gemini assist (`AMPM-018`).
///
/// Manages the Gemini assist off switch and the device-local API key
/// (masked paste input, Save, Test, Remove, and Google AI Studio link).
class GeminiSettingsSection extends ConsumerStatefulWidget {
  final bool isDark;

  const GeminiSettingsSection({
    super.key,
    required this.isDark,
  });

  @override
  ConsumerState<GeminiSettingsSection> createState() =>
      _GeminiSettingsSectionState();
}

class _GeminiSettingsSectionState extends ConsumerState<GeminiSettingsSection> {
  final TextEditingController _keyController = TextEditingController();
  bool _isBusy = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _onToggleGemini(bool value) async {
    final ok = await ref.read(geminiSettingsProvider.notifier).setEnabled(value);
    if (!ok && mounted) {
      Toast.showSaveErrorToast();
    }
  }

  Future<void> _onSaveKey() async {
    if (_isBusy) return;
    final raw = _keyController.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _statusMessage = 'Paste an API key before tapping Save.';
        _statusIsError = true;
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _isBusy = true;
      _statusMessage = null;
    });
    final saved = await ref.read(geminiSettingsProvider.notifier).saveApiKey(raw);
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      if (saved) {
        _keyController.clear();
        _statusMessage = 'Key saved on this device.';
        _statusIsError = false;
      } else {
        _statusMessage = 'Could not save key.';
        _statusIsError = true;
      }
    });
  }

  Future<void> _onTestKey() async {
    if (_isBusy) return;
    final onlineEnabled = ref.read(onlineFeaturesProvider);
    if (!onlineEnabled) {
      setState(() {
        _statusMessage = 'Turn on Online features to test your key.';
        _statusIsError = true;
      });
      return;
    }
    final candidate = _keyController.text.trim();
    final hasSavedKey = ref.read(geminiSettingsProvider).hasKey;
    if (candidate.isEmpty && !hasSavedKey) {
      setState(() {
        _statusMessage = 'Paste or save an API key first.';
        _statusIsError = true;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isBusy = true;
      _statusMessage = 'Testing key...';
      _statusIsError = false;
    });

    try {
      await ref.read(geminiRepositoryProvider).testKey(
            candidateKey: candidate.isEmpty ? null : candidate,
          );
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _statusMessage = 'Key works (${GeminiApiConfig.modelName}).';
        _statusIsError = false;
      });
    } on GeminiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _statusMessage = e.userMessage;
        _statusIsError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _statusMessage = GeminiApiConfig.serviceUnavailableMessage;
        _statusIsError = true;
      });
    }
  }

  Future<void> _onRemoveKey() async {
    if (_isBusy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isBusy = true;
      _statusMessage = null;
    });
    final removed =
        await ref.read(geminiSettingsProvider.notifier).removeApiKey();
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _keyController.clear();
      if (removed) {
        _statusMessage = 'Key removed.';
        _statusIsError = false;
      } else {
        _statusMessage = 'Could not remove key.';
        _statusIsError = true;
      }
    });
  }

  Future<void> _copyStudioUrl() async {
    await Clipboard.setData(
      const ClipboardData(text: GeminiApiConfig.aiStudioKeyUrl),
    );
    if (!mounted) return;
    setState(() {
      _statusMessage = 'Copied Google AI Studio link.';
      _statusIsError = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final onlineFeatures = ref.watch(onlineFeaturesProvider);
    final gemini = ref.watch(geminiSettingsProvider);
    final cs = Theme.of(context).colorScheme;
    final isDark = widget.isDark;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.h),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onlineFeatures
                  ? () => _onToggleGemini(!gemini.enabled)
                  : null,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 4.h),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(
                            'Gemini assist',
                            fontSize: kfsTiny,
                            fontWeight: w600,
                            textColor: isDark ? Colors.white : Palette.text2,
                          ),
                          4.h.verticalSpace,
                          TextWidget(
                            'Optional AI ingredient explanations and label scan. Nothing is sent without preview and confirmation.',
                            fontSize: kfsVeryTiny,
                            fontWeight: w400,
                            textColor: isDark ? Colors.white70 : Palette.text1,
                          ),
                        ],
                      ),
                    ),
                    8.w.horizontalSpace,
                    Switch(
                      key: const Key('gemini_assist_switch'),
                      value: onlineFeatures && gemini.enabled,
                      onChanged: onlineFeatures ? _onToggleGemini : null,
                      activeTrackColor: Palette.primaryColor,
                      activeThumbColor: Colors.white,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!onlineFeatures) ...[
            6.h.verticalSpace,
            TextWidget(
              'Gemini buttons are hidden while Online features is off.',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: isDark ? Colors.white70 : Palette.text1,
            ),
          ] else if (!gemini.enabled) ...[
            6.h.verticalSpace,
            TextWidget(
              'Gemini buttons are hidden while Gemini assist is off.',
              fontSize: kfsVeryTiny,
              fontWeight: w400,
              textColor: isDark ? Colors.white70 : Palette.text1,
            ),
          ],
          14.h.verticalSpace,
          Divider(
            height: 1,
            color: cs.outlineVariant.withValues(alpha: 0.5),
          ),
          14.h.verticalSpace,
          TextWidget(
            'Gemini API key',
            fontSize: kfsTiny,
            fontWeight: w600,
            textColor: isDark ? Colors.white : Palette.text2,
          ),
          4.h.verticalSpace,
          TextWidget(
            gemini.hasKey
                ? 'API key saved on this device (encrypted). Never logged, backed up, or shared.'
                : 'No API key saved. Gemini buttons stay hidden until you add your own key.',
            fontSize: kfsVeryTiny,
            fontWeight: w400,
            textColor: isDark ? Colors.white70 : Palette.text1,
          ),
          10.h.verticalSpace,
          TextField(
            key: const Key('gemini_api_key_field'),
            controller: _keyController,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            enabled: !_isBusy,
            decoration: InputDecoration(
              hintText: gemini.hasKey
                  ? 'Paste a new key to replace'
                  : 'Paste Gemini API key',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12.w,
                vertical: 10.h,
              ),
            ),
          ),
          10.h.verticalSpace,
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              FilledButton(
                key: const Key('gemini_key_save_button'),
                onPressed: _isBusy ? null : _onSaveKey,
                child: const Text('Save'),
              ),
              OutlinedButton(
                key: const Key('gemini_key_test_button'),
                onPressed: (_isBusy || !onlineFeatures) ? null : _onTestKey,
                child: const Text('Test'),
              ),
              OutlinedButton(
                key: const Key('gemini_key_remove_button'),
                onPressed: (_isBusy || !gemini.hasKey) ? null : _onRemoveKey,
                child: const Text('Remove'),
              ),
            ],
          ),
          if (_statusMessage != null) ...[
            10.h.verticalSpace,
            TextWidget(
              _statusMessage!,
              fontSize: kfsVeryTiny,
              fontWeight: w500,
              textColor: _statusIsError
                  ? cs.error
                  : (isDark ? Colors.white : Palette.text2),
            ),
          ],
          12.h.verticalSpace,
          TextWidget(
            'Create a free personal key in Google AI Studio: ${GeminiApiConfig.aiStudioKeyUrl}',
            fontSize: kfsVeryTiny,
            fontWeight: w400,
            textColor: isDark ? Colors.white70 : Palette.text1,
          ),
          6.h.verticalSpace,
          TextButton.icon(
            onPressed: _copyStudioUrl,
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy Google AI Studio link'),
            style: TextButton.styleFrom(
              foregroundColor: Palette.primaryColor,
              padding: EdgeInsets.symmetric(horizontal: 6.w),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }
}

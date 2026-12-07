import 'dart:typed_data';
import 'models.dart';

class CustomSpeechConfig {
  const CustomSpeechConfig({
    this.namespace = 'custom',
    this.voiceId = '',
    this.locale = 'zh-CN',
  });
  final String namespace;
  final String voiceId;
  final String locale;

  SpeechVoice get voice => SpeechVoice(
    id: voiceId.isEmpty ? 'custom' : voiceId,
    label: '自定义语音',
    source: ListeningSource.custom,
    locale: locale,
    engine: namespace,
  );
}

class CustomSpeechSettings {
  CustomSpeechConfig? _config;
  CustomSpeechConfig? get config => _config;
  Future<void> load() async {}
}

class CustomSpeechClient {
  Future<Uint8List> synthesize(
    String text,
    CustomSpeechConfig config,
    SpeechCancellation cancellation,
  ) => Future.error(const SpeechFailure('此源码构建未包含自定义语音接口，请使用内置在线或系统音色'));
}

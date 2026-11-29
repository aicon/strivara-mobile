import 'package:strivara/features/activity/models/audio_announcement_config.dart';
import 'package:strivara/features/activity/services/native_activity_recorder_channel.dart';
import 'package:flutter/services.dart';

/// Injectable boundary over the platform text-to-speech engine used to speak
/// one sample announcement from the settings screen.
///
/// Every announcement failure path in the native recorder is silent by design
/// (speech must never be able to fail a recording), so without this seam a
/// device with no speech engine, a muted media stream, or missing voice data
/// is indistinguishable from a working one. The preview is the only place the
/// user can confirm announcements are audible before starting an activity.
abstract class AudioAnnouncementPreviewAdapter {
  /// Speaks a sample announcement built from [config].
  ///
  /// Completes once the utterance is queued, not once it finishes.
  Future<void> speakPreview(AudioAnnouncementConfig config);

  /// Speaks one already-localized cue through the same engine.
  Future<void> speakCue({
    required String text,
    required bool duck,
    required String languageTag,
  });

  /// Drops a cue that is still waiting behind another phrase.
  Future<void> dropQueuedCue(String text);
}

/// A no-op [AudioAnnouncementPreviewAdapter] for platforms with no native
/// recorder channel (the host test runtime, desktop, web).
class UnsupportedAudioAnnouncementPreviewAdapter
    implements AudioAnnouncementPreviewAdapter {
  const UnsupportedAudioAnnouncementPreviewAdapter();

  @override
  Future<void> speakPreview(AudioAnnouncementConfig config) async {}

  @override
  Future<void> speakCue({
    required String text,
    required bool duck,
    required String languageTag,
  }) async {}

  @override
  Future<void> dropQueuedCue(String text) async {}
}

/// [AudioAnnouncementPreviewAdapter] backed by the native recorder method
/// channel.
///
/// Reuses the recorder channel because the native speech engine lives there
/// and is shared with live announcements. The native handler never touches the
/// durable session store, so previewing during an active recording is safe.
class MethodChannelAudioAnnouncementPreviewAdapter
    implements AudioAnnouncementPreviewAdapter {
  MethodChannelAudioAnnouncementPreviewAdapter({MethodChannel? methodChannel})
    : _methodChannel =
          methodChannel ??
          const MethodChannel(
            NativeActivityRecorderChannelContract.methodChannelName,
          );

  final MethodChannel _methodChannel;

  @override
  Future<void> speakPreview(AudioAnnouncementConfig config) {
    return _methodChannel.invokeMethod<void>(
      NativeActivityRecorderChannelContract.speakAnnouncementPreview,
      {
        'version': NativeActivityRecorderChannelContract.payloadVersion,
        'audioAnnouncements': config.toChannelMap(),
      },
    );
  }

  @override
  Future<void> speakCue({
    required String text,
    required bool duck,
    required String languageTag,
  }) {
    return _methodChannel.invokeMethod<void>(
      NativeActivityRecorderChannelContract.speakCue,
      {
        'version': NativeActivityRecorderChannelContract.payloadVersion,
        'text': text,
        'duck': duck,
        'languageTag': languageTag,
      },
    );
  }

  @override
  Future<void> dropQueuedCue(String text) {
    return _methodChannel.invokeMethod<void>(
      NativeActivityRecorderChannelContract.dropQueuedCue,
      {
        'version': NativeActivityRecorderChannelContract.payloadVersion,
        'text': text,
      },
    );
  }
}

import '../theme/spark_theme.dart';

/// Spoken voice speed options for assistive guidance.
enum SpeechSpeed {
  slow('Slow', 0.38, 'Calm and deliberate pace'),
  normal('Normal', 0.50, 'Balanced natural speaking pace'),
  fast('Fast', 0.64, 'Quick cues for experienced users');

  const SpeechSpeed(this.label, this.ttsRate, this.description);

  final String label;
  final double ttsRate;
  final String description;
}

/// Haptic feedback preference levels.
enum VibrationLevel {
  strong('Strong', 'Distinct multi-pulse patterns for warnings and turns'),
  standard('Standard', 'Balanced tactile confirmation'),
  off('Off', 'Audio and screen guidance only');

  const VibrationLevel(this.label, this.description);

  final String label;
  final String description;
}

/// Optional text-size boost layered on top of system font scaling.
enum TextScaleChoice {
  standard('Standard', 1.0),
  large('Large', 1.15),
  extraLarge('Extra Large', 1.3);

  const TextScaleChoice(this.label, this.factor);

  final String label;
  final double factor;
}

/// Supported voice interaction languages for Spark.
enum VoiceLanguage {
  englishIndia('English (India)', 'en-IN'),
  englishUs('English (US)', 'en-US'),
  hindi('Hindi', 'hi-IN');

  const VoiceLanguage(this.label, this.localeCode);

  final String label;
  final String localeCode;
}

/// Confidence & alert sensitivity for AI vision detection.
enum DetectionSensitivity {
  conservative('High Precision', 0.55, 'Fewer false alarms'),
  balanced('Balanced', 0.42, 'Recommended for outdoor walking'),
  sensitive('High Sensitivity', 0.32, 'Earlier obstacle awareness');

  const DetectionSensitivity(
    this.label,
    this.confidenceThreshold,
    this.description,
  );

  final String label;
  final double confidenceThreshold;
  final String description;
}

/// User accessibility, speech, vision, and navigation preferences.
class AppSettings {
  const AppSettings({
    this.themeVariant = SparkThemeVariant.light,
    this.textScaleChoice = TextScaleChoice.standard,
    this.reduceMotion = false,
    this.voiceLanguage = VoiceLanguage.englishIndia,
    this.speechSpeed = SpeechSpeed.normal,
    this.alertVolume = 1.0,
    this.vibrationLevel = VibrationLevel.strong,
    this.detectionSensitivity = DetectionSensitivity.balanced,
    this.targetInferenceFps = 5.0,
    this.wakeWordOptIn = false,
    this.spokenConfirmations = true,
    this.homeDestination = 'Home — Vaishali Nagar',
    this.onboardingCompleted = false,
    this.setupCompleted = false,
  });

  final SparkThemeVariant themeVariant;
  final TextScaleChoice textScaleChoice;
  final bool reduceMotion;
  final VoiceLanguage voiceLanguage;
  final SpeechSpeed speechSpeed;
  final double alertVolume;
  final VibrationLevel vibrationLevel;
  final DetectionSensitivity detectionSensitivity;
  final double targetInferenceFps;
  final bool wakeWordOptIn;
  final bool spokenConfirmations;
  final String homeDestination;
  final bool onboardingCompleted;
  final bool setupCompleted;

  AppSettings copyWith({
    SparkThemeVariant? themeVariant,
    TextScaleChoice? textScaleChoice,
    bool? reduceMotion,
    VoiceLanguage? voiceLanguage,
    SpeechSpeed? speechSpeed,
    double? alertVolume,
    VibrationLevel? vibrationLevel,
    DetectionSensitivity? detectionSensitivity,
    double? targetInferenceFps,
    bool? wakeWordOptIn,
    bool? spokenConfirmations,
    String? homeDestination,
    bool? onboardingCompleted,
    bool? setupCompleted,
  }) {
    return AppSettings(
      themeVariant: themeVariant ?? this.themeVariant,
      textScaleChoice: textScaleChoice ?? this.textScaleChoice,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      voiceLanguage: voiceLanguage ?? this.voiceLanguage,
      speechSpeed: speechSpeed ?? this.speechSpeed,
      alertVolume: alertVolume ?? this.alertVolume,
      vibrationLevel: vibrationLevel ?? this.vibrationLevel,
      detectionSensitivity: detectionSensitivity ?? this.detectionSensitivity,
      targetInferenceFps: targetInferenceFps ?? this.targetInferenceFps,
      wakeWordOptIn: wakeWordOptIn ?? this.wakeWordOptIn,
      spokenConfirmations: spokenConfirmations ?? this.spokenConfirmations,
      homeDestination: homeDestination ?? this.homeDestination,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      setupCompleted: setupCompleted ?? this.setupCompleted,
    );
  }
}

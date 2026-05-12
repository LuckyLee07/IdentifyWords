# SnapWords

SnapWords is an iOS SwiftUI prototype based on `photo_object_english_learning_app_prd_v_0.md`.

The v0.1 loop is:

```text
Take or choose a photo
-> show object word candidates
-> choose a word
-> view pronunciation and example sentence
-> save a local word card
-> review saved words later
```

## Project Layout

```text
SnapWords.xcodeproj
SnapWords/
  Models/          Data models for vocabulary, recognition results, saved cards, reviews
  Services/        Vocabulary loading, recognition, TTS, local JSON persistence
  ViewModels/      App-level state and core learning flow orchestration
  Views/           SwiftUI screens split by Home, Recognition, Cards, Review, Settings
  Resources/       Local vocabulary JSON, Core ML model, app icon PNGs
  Assets.xcassets  App assets and accent color
```

## Current Implementation

- SwiftUI app target for iOS 16+
- MVVM-style app state
- Camera capture through `UIImagePickerController`
- Photo library selection through `PhotosPicker`
- Local Vision/Core ML recognition with Apple `YOLOv3TinyInt8LUT` object detection, `MobileNetV2Int8LUT` classification fallback, and `MobileCLIP-S0` semantic vocabulary matching, all packaged as precompiled `.mlmodelc` resources
- YOLO object boxes are cropped with padding and re-scored by MobileCLIP, with a center-crop fallback when no useful detection box is available
- High-confidence matched words are rendered as tappable labels directly on the photo; lower-confidence candidates stay out of the default user flow
- Local recognition feedback records capture confirmed and corrected predictions in `recognition_feedback.json`
- Personal memory stores MobileCLIP image embeddings in `personal_memory.json` and feeds high-similarity local matches back into recognition as a Debug-visible `本地记忆` source
- Local vocabulary loading from `Resources/vocabulary.json`
- Pre-tokenized MobileCLIP vocabulary prompts in `Resources/mobileclip_text_tokens.json`; text embeddings are generated on device and locally cached for the current vocabulary version
- Weighted recognition fusion with Debug-only source panels for YOLO, MobileNet, full-image MobileCLIP, and cropped MobileCLIP candidate inspection
- Starter vocabulary expanded to 815 everyday visual words across home, school, food, clothing, transportation, animals, outdoor, electronics, kitchen, bathroom, tools, office, music, body, medical, toys, people, and sports
- System pronunciation through `AVSpeechSynthesizer`
- Local saved cards and review records stored as JSON in Application Support
- Review mode with due-card ordering, answer streaks, mistake counts, and lightweight spaced-review scheduling
- Duplicate saved-card prevention and manual word selection fallback when recognition is uncertain

## Next Engineering Steps

1. Tune the personal-memory similarity threshold after testing repeated photos of the same objects across lighting and angles.
2. Add focused unit tests for vocabulary matching, saved-card persistence, and review scheduling.
3. Add App Store screenshots during the polish milestone.

# Photo Object English Learning App — Product Requirements Document v0.1

## 1. Product Overview

### 1.1 Product Name

Working title: **SnapWords**

Alternative names:

- SnapWords
- PictureWords
- Object English
- Look & Learn English
- WordLens Kids
- See It, Say It
- Everyday English Camera

Recommended product name for v0.1:

# SnapWords

### 1.2 One-line Description

**SnapWords is a lightweight English learning app that helps users learn everyday object vocabulary by taking photos, recognizing common objects, and turning them into simple English word cards.**

### 1.3 Product Positioning

SnapWords is not a general AI camera app. It is not a full dictionary app. It is not a large-scale language learning platform.

It is a small, focused learning tool for everyday English vocabulary.

The core experience is:

> Take a photo → recognize an object → learn the English word → save it as a word card → review later.

---

## 2. Target Users

### 2.1 Primary Users

- Children learning basic English vocabulary
- Parents who want to help children learn everyday English words
- Beginner English learners
- Students who prefer visual learning
- Users who want to learn English from real-life objects around them

### 2.2 User Characteristics

Primary users may:

- Have limited English vocabulary
- Prefer simple visual interactions
- Need short learning sessions
- Learn better with images and real-life examples
- Use the app at home, in school, or while walking around

### 2.3 User Needs

Users want to:

- Learn the English names of things around them
- Hear correct pronunciation
- Save useful words for later review
- Learn through real photos instead of abstract word lists
- Use the app without complicated setup

---

## 3. Core Problem

Traditional vocabulary learning apps often start from word lists. For beginners, this can feel boring and disconnected from real life.

SnapWords starts from the user's physical environment.

Instead of asking:

> What words should I memorize today?

The app encourages users to ask:

> What is this thing called in English?

This makes vocabulary learning more concrete, personal, and memorable.

---

## 4. Product Goals

### 4.1 v0.1 Goals

The goal of v0.1 is to build a simple, stable, offline-first prototype that supports the complete basic learning loop.

v0.1 should allow users to:

1. Take a photo or choose an image from the photo library.
2. Recognize one main object or provide several possible recognition results.
3. Select the correct result if needed.
4. View an English learning card.
5. Listen to word pronunciation using system text-to-speech.
6. Save the word card to a local collection.
7. Review saved word cards later.

### 4.2 Non-goals for v0.1

v0.1 will not include:

- User account system
- Cloud sync
- Social features
- Online community
- Payment or subscription
- AI chatbot
- Speech scoring
- Complex grammar lessons
- Large-scale curriculum
- Server-side image recognition
- Custom model training pipeline
- Multi-object bounding box detection, unless time allows

---

## 5. Product Scope

### 5.1 v0.1 Scope

v0.1 focuses on single-object learning.

The app should identify the most likely object in a photo or show the top recognition candidates. The user can then choose the correct object and generate a word card.

### 5.2 Recommended v0.1 Recognition Strategy

For v0.1, the app should prioritize reliability over full automation.

Recommended flow:

1. User takes or selects a photo.
2. App runs local image classification or lightweight object recognition.
3. App shows the top 3–5 candidate words.
4. User selects the correct word.
5. App creates a learning card.

This approach reduces the negative impact of incorrect recognition and keeps the product usable even when model confidence is imperfect.

---

## 6. User Journey

### 6.1 First-time User Journey

1. User opens the app.
2. User sees a simple welcome screen explaining the core flow.
3. User grants camera and photo library permissions.
4. User takes a photo of an object.
5. App analyzes the image locally.
6. App displays possible recognized objects.
7. User chooses one object.
8. App shows the word card.
9. User taps the speaker button to hear pronunciation.
10. User saves the word card.
11. User visits the review page to see saved words.

### 6.2 Returning User Journey

1. User opens the app.
2. User can immediately take a new photo.
3. User can review previously saved word cards.
4. User can practice saved words through a simple review mode.

---

## 7. Core Features

## 7.1 Home Screen

### Purpose

The Home Screen should provide quick access to the main learning action.

### Required Elements

- App title
- Short slogan
- Primary button: “Take Photo”
- Secondary button: “Choose from Photos”
- Entry to “My Word Cards”
- Optional daily learning summary

### Example Copy

```text
Learn English from things around you.

Take a photo, discover the word, and save it to your word cards.
```

---

## 7.2 Camera / Photo Input

### Purpose

Allow users to provide an image for object recognition.

### Requirements

- User can take a photo using the camera.
- User can choose an image from the photo library.
- App must request camera permission clearly.
- App must request photo library permission clearly.
- App should handle permission denial gracefully.
- App should support portrait orientation in v0.1.

### Permission Copy Suggestions

Camera permission:

```text
SnapWords uses your camera to help you learn English words from objects around you.
```

Photo library permission:

```text
SnapWords lets you choose photos so you can turn objects in your pictures into English word cards.
```

---

## 7.3 Image Recognition

### Purpose

Identify the object in the user's photo and map it to a learning word.

### v0.1 Requirements

- Recognition should run locally if possible.
- The app should use a lightweight Core ML model through Vision.
- The app should show top recognition candidates instead of relying on only one result.
- Each candidate should display:
  - English word
  - Chinese translation or localized meaning, if enabled
  - Confidence indicator, optional
- User should be able to manually select the correct candidate.

### Recognition Output Example

```json
[
  {
    "label": "cup",
    "confidence": 0.82
  },
  {
    "label": "bottle",
    "confidence": 0.61
  },
  {
    "label": "vase",
    "confidence": 0.37
  }
]
```

### Fallback Behavior

If recognition confidence is low, show:

```text
We are not sure what this is. Please choose the closest word below.
```

If no result is available, show:

```text
We could not recognize this image. Try taking a clearer photo of one object.
```

---

## 7.4 Candidate Selection Screen

### Purpose

Let the user confirm which object they want to learn.

### Required Elements

- Preview of the selected image
- List of 3–5 candidate words
- Button to retry recognition
- Button to retake photo
- Optional manual search field, can be postponed to v0.2

### Candidate Item

Each candidate item should show:

```text
cup
杯子
```

Optional:

```text
Confidence: High
```

---

## 7.5 Word Card Screen

### Purpose

Show the English learning content for the selected word.

### Required Fields

Each word card should include:

- English word
- Chinese translation or native language translation
- Phonetic symbol, optional for v0.1
- Part of speech
- Simple example sentence
- Example sentence translation
- Speaker button for word pronunciation
- Speaker button for example sentence pronunciation
- Save button

### Example Word Card

```text
cup
杯子
noun

This is a cup.
这是一只杯子。

[Play Word] [Play Sentence]
[Save to My Cards]
```

### v0.1 Text-to-Speech Requirement

- Use system text-to-speech.
- Do not bundle audio files in v0.1.
- Support word pronunciation.
- Support example sentence pronunciation.

---

## 7.6 My Word Cards

### Purpose

Store and display the words the user has saved.

### Requirements

- User can view saved word cards.
- Cards should be sorted by most recent first.
- Each card should show:
  - Word
  - Translation
  - Thumbnail image, if available
  - Save date
- User can tap a card to view details.
- User can delete a saved card.

### Optional v0.1 Fields

- Review count
- Last reviewed date
- Mastery status

---

## 7.7 Simple Review Mode

### Purpose

Encourage users to revisit saved words.

### v0.1 Requirements

Review mode can be very simple.

Supported review type:

- Show image and translation, ask user to recall the English word.
- User taps “Show Answer”.
- User marks result as “I knew it” or “Need review”.

### Example Flow

1. Show image thumbnail and Chinese meaning: “杯子”.
2. User thinks of the English word.
3. User taps “Show Answer”.
4. App shows “cup”.
5. User selects:
   - I knew it
   - Need review

### Future Enhancement

In v0.2 or later, add multiple-choice quizzes.

---

## 8. Data Requirements

## 8.1 WordEntry

Represents a supported vocabulary item.

```json
{
  "id": "word_cup",
  "word": "cup",
  "translation": "杯子",
  "partOfSpeech": "noun",
  "phonetic": "/kʌp/",
  "category": "home",
  "level": "beginner",
  "exampleSentence": "This is a cup.",
  "exampleTranslation": "这是一只杯子。",
  "aliases": ["mug", "teacup"],
  "modelLabels": ["cup", "coffee mug", "mug"]
}
```

## 8.2 RecognitionResult

Represents a model output.

```json
{
  "label": "cup",
  "confidence": 0.82,
  "matchedWordId": "word_cup"
}
```

## 8.3 SavedWordCard

Represents a user-saved card.

```json
{
  "id": "card_001",
  "wordId": "word_cup",
  "word": "cup",
  "translation": "杯子",
  "imageLocalPath": "images/card_001.jpg",
  "createdAt": "2026-05-12T20:30:00Z",
  "reviewCount": 0,
  "lastReviewedAt": null,
  "masteryStatus": "new"
}
```

## 8.4 ReviewRecord

Represents a review action.

```json
{
  "id": "review_001",
  "cardId": "card_001",
  "reviewedAt": "2026-05-13T20:30:00Z",
  "result": "known"
}
```

---

## 9. Vocabulary Requirements

### 9.1 v0.1 Vocabulary Size

Recommended size: **100–300 common everyday object words**.

Do not start with thousands of words.

The first vocabulary set should focus on concrete objects that are easy to photograph and recognize.

### 9.2 Recommended Categories

- Home
- Kitchen
- School
- Office
- Food
- Clothing
- Animals
- Transportation
- Toys
- Electronics
- Outdoor objects

### 9.3 Vocabulary Selection Principles

Words should be:

- Concrete
- Common
- Useful for beginners
- Easy to represent visually
- Easy to pronounce
- Suitable for children and beginner learners

Avoid words that are:

- Too abstract
- Too advanced
- Ambiguous
- Hard to recognize visually
- Sensitive or inappropriate for children

---

## 10. Technical Requirements

## 10.1 Platform

v0.1 target platform:

- iOS

Recommended implementation:

- SwiftUI
- Vision
- Core ML
- AVFoundation for text-to-speech
- Local storage using SwiftData, Core Data, SQLite, or local JSON

### Recommended v0.1 Tech Stack

```text
SwiftUI
+ Vision
+ Core ML
+ AVSpeechSynthesizer
+ Local JSON vocabulary
+ Local database for saved cards
```

## 10.2 Offline-first Requirement

v0.1 should work without a server.

Required offline features:

- Image recognition, if model is bundled locally
- Word card display
- Pronunciation through system TTS
- Save word cards
- Review saved words

## 10.3 App Size Target

Recommended v0.1 app size:

- Target: 50–100 MB
- Upper limit: 150 MB

To control app size:

- Use a lightweight model
- Do not bundle audio files
- Do not bundle large image assets
- Use system TTS
- Keep vocabulary as text-based JSON

## 10.4 Performance Requirements

On supported iPhones, recognition should ideally complete within:

- Target: 1–3 seconds
- Acceptable: 3–5 seconds

If recognition takes longer, show a loading state.

### Loading Copy

```text
Looking for words in your photo...
```

## 10.5 Device Support

Recommended initial support:

- iOS 16 or later
- Portrait orientation only
- iPhone first
- iPad compatibility can be basic in v0.1

---

## 11. Privacy Requirements

### 11.1 Local Processing

v0.1 should process images locally whenever possible.

User photos should not be uploaded to a server in v0.1.

### 11.2 User Data

The app should store only necessary local data:

- Saved word cards
- Local image thumbnails
- Review records
- App settings

### 11.3 Privacy Messaging

The app should clearly state:

- Photos are used to recognize objects for learning.
- In v0.1, photos are processed on device.
- Saved word cards are stored locally.
- The app does not require account registration.

### 11.4 Children and Education Considerations

If the app is positioned for children:

- Avoid third-party tracking in v0.1.
- Avoid behavioral advertising.
- Do not collect unnecessary personal information.
- Do not upload children's photos without explicit user understanding and privacy disclosure.

---

## 12. UI / UX Requirements

### 12.1 Design Principles

The UI should be:

- Simple
- Friendly
- Visual
- Beginner-friendly
- Child-friendly but not childish
- Fast to use
- Low-friction

### 12.2 Visual Style

Recommended style:

- Clean card-based layout
- Large buttons
- Large word display
- Rounded corners
- Soft colors
- Clear image preview
- Minimal distractions

### 12.3 Core UX Principle

The user should be able to complete the main flow in less than 30 seconds:

```text
Open app → take photo → choose word → view card → save card
```

---

## 13. Main Screens

## 13.1 HomeView

### Content

- App logo/title
- Short tagline
- Take Photo button
- Choose from Photos button
- My Word Cards entry
- Optional recent saved card preview

## 13.2 ImageInputView

### Content

- Camera preview or selected photo preview
- Confirm button
- Retake button

## 13.3 RecognitionLoadingView

### Content

- Loading indicator
- Friendly text

Example:

```text
Looking for words in your photo...
```

## 13.4 CandidateSelectionView

### Content

- Image preview
- Candidate word list
- Retake button
- Try again button

## 13.5 WordCardView

### Content

- Image preview
- Word
- Translation
- Part of speech
- Example sentence
- Pronunciation buttons
- Save button

## 13.6 SavedCardsView

### Content

- List/grid of saved word cards
- Search or category filter, optional for v0.1
- Empty state

Empty state copy:

```text
No word cards yet.
Take a photo to create your first card.
```

## 13.7 ReviewView

### Content

- Saved card image or translation prompt
- Show Answer button
- Known / Need Review buttons

## 13.8 SettingsView

### Content

- Language settings
- Pronunciation voice settings, optional
- Privacy information
- Clear local data option
- About app

---

## 14. Error Handling

### 14.1 Camera Permission Denied

Message:

```text
Camera access is needed to take photos for word learning. You can enable it in Settings.
```

Actions:

- Open Settings
- Choose from Photos

### 14.2 Photo Library Permission Denied

Message:

```text
Photo access is needed if you want to choose existing pictures. You can enable it in Settings.
```

Actions:

- Open Settings
- Use Camera

### 14.3 Recognition Failed

Message:

```text
We could not recognize this image. Try taking a clearer photo of one object.
```

Actions:

- Retake Photo
- Choose Another Photo

### 14.4 Low Confidence Result

Message:

```text
We are not completely sure. Please choose the closest word.
```

Actions:

- Select candidate
- Retake Photo

---

## 15. Future Roadmap

## 15.1 v0.2 — Better Learning Loop

Potential features:

- Multiple-choice review
- Daily review reminders
- Category-based word lists
- Word mastery levels
- Basic learning statistics

## 15.2 v0.3 — Multi-object Detection

Potential features:

- Detect multiple objects in one image
- Draw bounding boxes on objects
- Tap an object to learn its word
- Save multiple word cards from one photo

## 15.3 v0.4 — Custom Word Packs

Potential features:

- Home pack
- Kitchen pack
- Classroom pack
- Food pack
- Animal pack
- Travel pack

## 15.4 v0.5 — AI-generated Learning Content

Potential features:

- Generate simple example sentences
- Generate mini quizzes
- Generate scene-based vocabulary
- Generate short practice dialogues

## 15.5 v0.6 — Parent / Child Mode

Potential features:

- Parent dashboard
- Child-friendly mode
- Learning progress report
- Safe content settings

---

## 16. Monetization Considerations

v0.1 should focus on product validation and user experience.

Do not add aggressive ads in v0.1.

Potential future monetization:

- One-time purchase to unlock more word packs
- Premium review modes
- Parent dashboard
- Custom learning packs
- Offline advanced model pack

Recommended initial monetization strategy:

- Free app
- No ads in first release
- Optional paid upgrade after product validation

---

## 17. App Store Positioning Draft

### App Name

SnapWords - Learn English by Camera

### Subtitle

Turn everyday objects into English word cards

### Short Description

SnapWords helps beginners learn English vocabulary from real-life objects. Take a photo, choose the object, hear the pronunciation, and save it as a word card for later review.

### Feature List

- Learn English from everyday objects
- Take photos or choose images
- Recognize common objects
- Create simple English word cards
- Hear word and sentence pronunciation
- Save words locally
- Review saved vocabulary anytime
- Offline-first design

---

## 18. Success Metrics

For v0.1, success should be measured by whether users complete and repeat the core loop.

Key metrics:

- Number of photos taken
- Number of recognition attempts
- Candidate selection rate
- Word cards saved per user
- Review sessions per user
- Day 2 retention
- Day 7 retention
- Average time from photo to saved card

Qualitative signals:

- Users understand the app without explanation
- Users trust the recognition result or can correct it easily
- Users feel the saved cards are useful
- Users return to review words

---

## 19. Development Milestones

## Milestone 1 — Prototype

Deliverables:

- Basic UI flow
- Home screen
- Photo selection mock
- Static candidate results
- Static word card

## Milestone 2 — Local Vocabulary System

Deliverables:

- WordEntry JSON
- Word lookup system
- Candidate-to-word mapping
- Word card rendering

## Milestone 3 — Camera and Photo Input

Deliverables:

- Camera access
- Photo library access
- Image preview
- Permission handling

## Milestone 4 — Local Recognition

Deliverables:

- Core ML model integrated
- Vision recognition pipeline
- Top candidate results
- Low confidence handling

## Milestone 5 — Saved Cards

Deliverables:

- Save word card
- Local storage
- Saved cards list
- Card detail page
- Delete saved card

## Milestone 6 — Review Mode

Deliverables:

- Simple review screen
- Show answer flow
- Known / Need Review buttons
- Review count update

## Milestone 7 — Polish and App Store Prep

Deliverables:

- Visual polish
- Empty states
- Error states
- App icon
- App Store screenshots
- Privacy text
- Basic testing

---

## 20. Suggested Codex Development Prompt

```text
Build an iOS SwiftUI app named SnapWords.

SnapWords is a simple English learning app that helps users learn everyday object vocabulary by taking photos and turning recognized objects into word cards.

Please implement v0.1 with the following requirements:

1. Use SwiftUI.
2. Use a clean MVVM structure.
3. Support iOS 16 or later.
4. Implement HomeView with:
   - App title
   - Take Photo button
   - Choose from Photos button
   - My Word Cards button
5. Implement photo input:
   - Camera capture
   - Photo library selection
   - Permission handling
6. Implement a recognition pipeline:
   - Use Vision + Core ML if a model is available
   - For early development, allow mock recognition results
   - Display top 3–5 candidate words
7. Implement CandidateSelectionView:
   - Show selected image
   - Show candidate word list
   - Allow user to choose a word
8. Implement WordCardView:
   - Show word
   - Show Chinese translation
   - Show part of speech
   - Show simple example sentence
   - Use AVSpeechSynthesizer to pronounce the word and sentence
   - Save card button
9. Implement local vocabulary loading from JSON.
10. Implement local saved word cards:
   - Save card
   - List saved cards
   - Delete saved card
   - View card details
11. Implement simple review mode:
   - Show prompt
   - Show answer
   - Mark as Known or Need Review
12. No account system.
13. No server.
14. No ads.
15. Keep code clear and easy to extend.
```

---

## 21. Final v0.1 Definition

v0.1 is successful if a user can complete this loop smoothly:

```text
Take a photo
→ See possible object words
→ Choose one word
→ Learn pronunciation and example sentence
→ Save as a word card
→ Review it later
```

This loop is the foundation of the product.

All future features should improve this loop rather than distract from it.


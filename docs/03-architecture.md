# 3. Architecture

## Data flow

```
 Gallery (photo_manager)
   │  album or date range → List<AssetEntity>
   ▼
 AnalysisPipeline  (lib/ai/pipeline.dart)
   │  for each photo:
   │   1. load thumbnail (longest side 720 px)
   │   2. QualityAnalyzer in a background isolate → raw metrics + perceptual hash
   │   3. FaceAnalyzer (ML Kit) → face count, eyes open, smile
   │  then, over the whole set:
   │   4. DuplicateGrouper → burst / near-duplicate groups
   │   5. PhotoScorer → 0–1 scores, flags, use-case scores
   │   6. mark the best photo of each group
   ▼
 AnalysisResult  (photos + scores)
   ▼
 Results UI: Best / Social / Wallpaper / Print / Rejected → Photo detail
```

## Folder layout

```
lib/
  main.dart                 app entry
  app.dart                  MaterialApp and theme
  models/
    photo_analysis.dart     QualityMetrics, FaceMetrics, PhotoAnalysis, UseCase
  ai/
    quality_analyzer.dart   pure-Dart pixel metrics + dHash (runs in an isolate)
    face_analyzer.dart      ML Kit wrapper
    duplicate_grouper.dart  time + perceptual-hash grouping
    photo_scorer.dart       raw metrics → scores, flags, use-case scores
    pipeline.dart           orchestrates everything, reports progress
  services/
    gallery_service.dart    permissions, albums, date-range queries
  screens/
    home_screen.dart        choose album and dates
    analyze_screen.dart     progress while analyzing
    results_screen.dart     ranked tabs
    photo_detail_screen.dart score breakdown + similar shots
  widgets/
    photo_tile.dart         grid tile with score badge
test/
  quality_analyzer_test.dart
  photo_scorer_test.dart
  duplicate_grouper_test.dart
```

## Design rules

- **AI code doesn't depend on Flutter or the gallery.** `quality_analyzer`,
  `duplicate_grouper` and `photo_scorer` are pure Dart, so they are unit-testable
  and can be moved to a backend or a CLI tool unchanged.
- **Raw metrics and scores are separate.** The analyzer measures numbers, and the
  scorer turns them into 0–1 scores. Tuning the scoring never requires re-analysing
  photos, and the raw metrics can later train a learned model.
- **Heavy work runs off the UI thread.** Pixel work runs in an isolate, and
  ML Kit runs natively.
- **Originals are never touched.** Analysis works on thumbnails only.

## State

The MVP keeps state simple: the pipeline produces an `AnalysisResult` that is
passed to the results screens. When the app grows (saved trips, settings,
favourites), it can move to Riverpod plus a local database (Drift/SQLite) that
caches analysis per asset id, so re-opening a trip is instant.

## Phase 2 additions
- `ai/aesthetic_model.dart`: TFLite model, adds an `aesthetic` metric
- `services/cloud_ai_service.dart`: calls our backend, which calls the vision LLM
  for the shortlist (captions, crop boxes, explanations)
- `backend/`: a small serverless function that holds the API key and enforces quotas

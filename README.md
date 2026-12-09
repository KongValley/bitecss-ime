# bitecss-ime

A modern Android Chinese/English input method (IME) built with Flutter & Kotlin.

## Features

- **26-key & 9-key (T9) Chinese Pinyin**: Full-syllable, multi-word sentence composition, 26-key & 9-key initial abbreviations (简拼), prefix phrase surfacing (`输入法` → `输入`), explicit syllable separator (`分词`), and a 9-key left Pinyin syllable filter rail.
- **Two-tier Dictionary**: Instant cold-start Tier-1 high-frequency characters/phrases with lazy background-isolate Tier-2 full-Unicode CJK warm-up and user selection frequency learning.
- **Soft-minimal UI**: Light/Dark system theme, 3 height presets, customizable tactile/sound feedback, key preview bubbles, spacebar cursor scrubbing, emoji & edit tools panels, and optional bottom quick-clipboard bar.
- **Clipboard & Quick Phrases**: Auto clipboard history with pin/favorite/delete actions and custom phrases, synced between the companion app and the IME service.

## Development

```bash
flutter analyze
flutter test
flutter build apk --debug
```

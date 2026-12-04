# CineCaption

A local macOS app that translates foreign-language film subtitles into Korean.

CineCaption goes beyond literal translation. It reads the whole film's dialogue and takes context, each character's tone of voice, and the film's historical setting into account. A review screen marks lines that need checking and compares only the changes that were actually applied.

It's made for films that have no Korean subtitles at all, such as old classic films. I'm a designer, not a developer, and this started as a personal project.

Use it only with subtitle files you have the right to use, such as subtitles from films in the public domain or your own transcriptions.

> 한국어 자막이 없는 영화, 특히 오래된 고전 영화를 보기 위한 맥용 로컬 자막 번역 앱입니다. 직역에 그치지 않고 영화 전체 대사의 맥락, 인물별 말투, 시대 배경을 반영합니다. 디자이너가 개인 프로젝트로 시작했습니다. 사용할 권리가 있는 자막 파일(퍼블릭 도메인 영화의 자막, 직접 받아 적은 자막 등)에만 사용해 주세요.

## Requirements

- Apple Silicon Mac, macOS 14 or later
- Xcode Command Line Tools (`xcode-select --install`) to build
- One of two ways to use AI:
  - **Copy and paste (no API fees):** copy the request the app prepares into ChatGPT, Claude, or Gemini on the web, then paste the answer back
  - **OpenAI API:** connect your own API key (usage fees apply)
- Optional, for speech-based features: [ffmpeg](https://ffmpeg.org/) and [mlx-whisper](https://pypi.org/project/mlx-whisper/), installed by you

## Build

```bash
bash build.sh
```

The app is created in `build/`. It is not notarized, so macOS may ask you to confirm before opening it.

## Tests

```bash
bash scripts/test.sh
```

Each file in `Tests/` is a small executable that checks one area, such as subtitle parsing, retry handling or the review flow. Tests use synthetic data only and never call the API.

## Project structure

```
Sources/
  App/        SwiftUI app: entry point, app state (Studio), views and design tokens
  Audio/      Speech recognition results, timing proposals and missing-speech detection
  Core/       Project model, subtitle formats, translation rules and the API client
Resources/    Speech recognition script (mlx-whisper) and app assets
Tests/        Test executables
scripts/      Test runner
```

## How it works

1. **Prepare the film:** enter the title and release year, attach one or more SRT files, and choose the main one. Its cue numbers and timings become the base for the Korean subtitles. You can also attach video or audio and start from speech recognition.
2. **Translate:** run research and whole-film context analysis, then translate. Each batch is checked automatically for meaning, reading length, speakers, and tone.
3. **Review and save:** check flagged lines, ask for changes in chat, or request film-wide edits, then save the Korean SRT.

See `사용안내.md` for the full guide (in Korean).

## Privacy

- Your API key is stored in the macOS Keychain. It is never written to project files.
- Film titles, settings, and subtitles are sent to OpenAI only when you use the API mode.
- Do not commit real subtitle files or saved projects to this repository. `.gitignore` excludes them by default.

## License

[MIT](LICENSE)

# CI и Android APK

Единый workflow сборки — `.github/workflows/android-apk.yml`. Он объединяет
проверки качества, сборку Android APK и публикацию GitHub Release. Локальный
`FRONTLINE_Godot` и его workflow не используются и не изменяются.

## 1. События и результат

| Событие | Проверки | APK | GitHub Release |
|---|---|---|---|
| `pull_request` → `main` | да | debug, artifact `tactical-vs-android-debug` | нет |
| `push` → `main` | да | debug, тот же artifact | rolling pre-release с тегом `dev-build` |
| `push` тега `v*` | да | release, artifact `tactical-vs-android-release` | обычный релиз, `latest` |
| `workflow_dispatch` | да | debug, artifact | нет |

Jobs идут цепочкой `quality → android → publish`:

1. **quality** — unit-тесты CI-скриптов, `ruff`, `gdtoolkit`, импорт проекта,
   `tests/phase0_smoke.gd` и загрузка стартовой сцены (`ci/run_smoke.sh`).
   Права токена: только `contents: read`.
2. **android** — JDK 17, Android SDK, Godot с export templates, генерация
   `export_presets.cfg`, экспорт APK и проверка подписи через `apksigner verify`.
   Права токена: только `contents: read`; секреты релизной подписи доступны
   только шагу release-сборки.
3. **publish** — скачивает готовый artifact, формирует метаданные и заметки
   релиза и создаёт/обновляет GitHub Release. Запускается только для `push` в
   `main` или тега `v*`. Права токена: `contents: write`, `actions: read`;
   секреты подписи сюда не передаются. Checkout нужен только для запуска
   `ci/release_metadata.py`.

`concurrency` отменяет устаревшие PR-запуски и сериализует запуски одной ветки
или тега. Все GitHub Actions закреплены по полному SHA коммита с комментарием
версии.

## 2. Модули CI

Workflow отвечает только за оркестрацию; вся логика вынесена в небольшие
независимые модули с unit-тестами:

| Файл | Ответственность |
|---|---|
| `ci/build_info.py` | версия, `versionCode`, канал, имя и путь APK |
| `ci/export_presets/android.template.cfg` | шаблон Android export preset для Godot 4.7.2 |
| `ci/generate_export_preset.py` | валидация значений и рендер `export_presets.cfg` |
| `ci/configure_godot_android.py` | Android SDK, JDK и debug keystore в `EditorSettings` |
| `ci/release_metadata.py` | тег, флаги и Markdown-заметки GitHub Release |
| `ci/run_smoke.sh` | headless smoke-проверка проекта локально и в CI |
| `ci/tests/test_ci.py` | unit-тесты всех Python-модулей |

Python-скрипты используют только стандартную библиотеку и не зависят друг от
друга. Секреты не хранятся ни в одном файле репозитория и не покидают пределы
шагов экспорта APK в job `android`.

## 3. Зафиксированный тулчейн

| Инструмент | Версия | Где закреплена |
|---|---|---|
| Godot | `4.7.2` | `env.GODOT_VERSION` в workflow |
| Python | `3.13` | `env.PYTHON_VERSION` в workflow (все jobs) |
| JDK | Temurin `17` | шаг `actions/setup-java` |
| Android platform | `android-36` | `env.ANDROID_PLATFORM` |
| Android build-tools | `36.1.0` | `env.ANDROID_BUILD_TOOLS` |
| gdtoolkit | `4.5.0` | `ci/requirements.txt` |
| ruff | `0.17.8` | `ci/requirements.txt` |

Проект по-прежнему требует Godot **4.4+** (встроенный Jolt Physics). CI
проверяет и собирает его на `4.7.2` — минорной версии, на которой ведётся
разработка. При обновлении Godot меняйте `GODOT_VERSION` и, при необходимости,
`ANDROID_PLATFORM` / `ANDROID_BUILD_TOOLS` в одном месте — в `env` workflow,
а также проверяйте шаблон preset по исходникам новой версии Godot.

## 4. Версионирование

Единственный источник версии проекта — `application/config/version` в
`project.godot` (сейчас `0.1.0`).

- **Релизный тег:** строго `vMAJOR.MINOR.PATCH`, например `v0.2.1`; ведущие
  нули в компонентах запрещены.
  - `versionName` = `0.2.1` (без `v`);
  - `versionCode` = `major * 1_000_000 + minor * 1_000 + patch` → `2001`.
  - Ограничения: `major ≤ 1999`, `minor ≤ 999`, `patch ≤ 999`; `v0.0.0`
    запрещён. Код детерминирован и не зависит от номера запуска.
- **Dev-сборка (PR, `main`, dispatch):**
  - `versionName` = `0.1.0-dev.<GITHUB_RUN_NUMBER>`;
  - `versionCode` = `GITHUB_RUN_NUMBER`.
- Неверный тег (например `v1.2`, `v01.2.3` или `v1.2.3-beta`) валит шаг
  `Resolve build metadata` до сборки.

Логика и тесты — `ci/build_info.py`, `ci/tests/test_ci.py`.

| Канал | Имя APK |
|---|---|
| debug / dev | `TACTICAL_VS-dev-debug.apk` |
| release | `TACTICAL_VS-<version>-release.apk` |

## 5. Подпись APK

### Debug

Каждый запуск создаёт одноразовый `debug.keystore` через `keytool` в
`$RUNNER_TEMP`. Путь и стандартные `androiddebugkey` / `android` записываются
в `EditorSettings`, а на шаге экспорта передаются через
`GODOT_ANDROID_KEYSTORE_DEBUG_*`. В репозиторий и артефакты keystore не попадает.
Debug-сборка подписана нестабильным ключом: обновить ею установленную
release-версию нельзя (и наоборот) — сначала удалите старую версию.

### Release

Release-сборка запускается только для тега `v*` (и только при валидном теге) и
требует три GitHub Secrets:

| Secret | Значение |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | base64-содержимое release keystore (PKCS12 или JKS) |
| `ANDROID_KEYSTORE_PASSWORD` | пароль хранилища; он же пароль ключа |
| `ANDROID_KEY_ALIAS` | alias релизного ключа |

Создание keystore (делается один раз, хранится вне репозитория):

```bash
keytool -genkeypair \
  -keystore tactical-release.keystore \
  -storetype PKCS12 \
  -alias tactical-release \
  -keyalg RSA -keysize 2048 -validity 10000
# Store password и key password должны совпадать (для key password нажмите Enter).
base64 -w 0 tactical-release.keystore > tactical-release.keystore.b64
```

Содержимое `tactical-release.keystore.b64` добавьте в
`ANDROID_KEYSTORE_BASE64`, пароль — в `ANDROID_KEYSTORE_PASSWORD`, alias — в
`ANDROID_KEY_ALIAS`. Локальные файлы ключа и `.b64` не коммитьте: `*.keystore`,
`*.keystore.b64` и `*.jks` уже в `.gitignore`.

В CI base64 декодируется в `$RUNNER_TEMP/release.keystore` с правами `600` и
передаётся Godot через `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER`,
`_PASSWORD`. `apksigner` в Godot получает store password; для PKCS12 пароль
ключа совпадает с ним. В `export_presets.cfg` и логи секреты не записываются.
Если секретов нет, шаг release-сборки падает с явной ошибкой — тихого отката на
debug-подпись нет.

## 6. `export_presets.cfg` и шаблон

По контракту `AGENTS.md` файл `export_presets.cfg` не коммитится: редактор
Godot может записать в него пароли. Поэтому в репозитории лежит шаблон
`ci/export_presets/android.template.cfg`, а `ci/generate_export_preset.py`
рендерит из него игнорируемый `export_presets.cfg` непосредственно перед
экспортом. Генератор проверяет токены, имя версии, `versionCode` и имя пакета.

Параметры шаблона (сверены с опциями Android-экспортёра Godot 4.7.2):

- preset `Android` зарегистрирован в `[runnable_presets]`;
- prebuilt APK (`gradle_build/use_gradle_build=false`), без Gradle-плагинов;
- только `arm64-v8a`, Mobile/Vulkan; ориентация `sensor landscape`
  (`display/window/handheld/orientation=4`) берётся из `project.godot`;
- package `com.tacticalvs.game`, имя `TACTICAL VS`, категория `Game`;
- `versionCode` / `versionName` из `build_info.py`, `package/signed=true`;
- `script_export_mode=2` (сжатые бинарные токены);
- без лишних permissions, без `keystore/*` в preset;
- ABI, Gradle, AAB и плагины не добавляются, пока для них нет реальной задачи.
  Переход на Gradle build (нужен для Android-плагинов и AAB) планируется
  вместе с Phase 6.

## 7. Локальные проверки

```bash
python3 -m pip install -r ci/requirements.txt
python3 -m unittest discover -s ci/tests -t . -p "test_*.py" -v
ruff check ci
ruff format --check ci
gdlint scripts tests
gdformat --check scripts tests
godot --headless --path . --import
bash ci/run_smoke.sh
```

Локальная debug-сборка APK (Linux; установлены Godot 4.7.2 с export templates,
JDK 17 и Android SDK packages из таблицы выше; заданы `ANDROID_SDK_ROOT` и
`JAVA_HOME`):

```bash
mkdir -p "$HOME/.android"
debug_keystore="$HOME/.android/tactical-dev-debug.keystore"
rm -f "$debug_keystore"
keytool -genkeypair -keystore "$debug_keystore" \
  -storetype PKCS12 -storepass android -keypass android \
  -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
  -dname "CN=Android Debug,O=Android,C=US"

python3 ci/configure_godot_android.py \
  --android-sdk "$ANDROID_SDK_ROOT" \
  --java-sdk "$JAVA_HOME" \
  --debug-keystore "$debug_keystore"

godot --headless --path . --import

python3 ci/generate_export_preset.py \
  --version-name "0.1.0-local" --version-code 1

mkdir -p build/android
GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$debug_keystore" \
GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey \
GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android \
godot --headless --path . --export-debug "Android" build/android/TACTICAL_VS-dev-debug.apk

"$ANDROID_SDK_ROOT/build-tools/36.1.0/apksigner" verify --verbose \
  build/android/TACTICAL_VS-dev-debug.apk
```

`ci/configure_godot_android.py` обновляет только ключи `export/android/*` в
`editor_settings-<major>.<minor>.tres`, сохраняя остальные настройки. В
текущем Termux-окружении нет JDK 17 и Android SDK build-tools, поэтому
локальная сборка APK здесь не запускалась; полная сборка и подпись выполняются
на `ubuntu-latest` в GitHub Actions.

## 8. Артефакты и релизы

- **Artifact** Actions: `tactical-vs-android-debug` или
  `tactical-vs-android-release`, срок хранения 14 дней.
- **Rolling dev pre-release:** каждый push в `main` обновляет pre-release с
  тегом `dev-build` и ассетом `TACTICAL_VS-dev-debug.apk`; он помечен
  `prerelease`, не становится `latest`. В заметках релиза — версия, коммит,
  ссылка на запуск и Godot версия.
- **Versioned release:** push тега `vX.Y.Z` создаёт релиз
  `TACTICAL VS vX.Y.Z` с подписанным `TACTICAL_VS-X.Y.Z-release.apk`,
  `make_latest: true`. Повторный запуск на том же теге перезаписывает ассет.
- Текст заметок и флаги релиза генерирует `ci/release_metadata.py` и
  покрывает unit-тестами; workflow только передаёт ему outputs job `android`.
- Публикация идёт через `GITHUB_TOKEN`, выданный job `publish`; отдельный PAT
  не нужен. Теги и релизы, созданные `GITHUB_TOKEN`, не запускают другие
  workflow (защита от рекурсии).

## 9. Ограничения текущего этапа

- Собирается только `arm64-v8a` APK; x86_64/эмулятор и AAB не собираются.
- Используется prebuilt-шаблон без Gradle и Android-плагинов.
- CI проверяет подпись APK, но не запускает инструментальные тесты на
  Android-устройстве/эмуляторе.
- Первая реальная сборка APK происходит в GitHub Actions; локально без
  JDK/Android SDK проверены только CI-скрипты, конфигурация preset и
  headless-проверки проекта.

# TACTICAL VS

Мобильный hyper-realistic тактический vertical slice на Godot 4.4+.
Одна плотная боевая зона 100 × 100 м, физическая баллистика, тактический ИИ
и жёсткий бюджет под 60 FPS на среднем Android.

## Статус

- [x] **Phase 0** — проект, Mobile-рендерер, ETC2/ASTC, Jolt, слои, структура, smoke-test.
- [ ] Phase 1 — greybox боевой зоны и освещение.
- [ ] Phase 2 — контроллер игрока и мобильный HUD.
- [ ] Phase 3 — оружие, баллистика, пулинг, эффекты.
- [ ] Phase 4 — тактический ИИ отряда.
- [ ] Phase 5 — динамика боя, разрушения, артиллерия.
- [ ] Phase 6 — профилирование и Android-экспорт.

## Быстрый старт

1. Установите **Godot 4.4+** (нужен встроенный Jolt Physics).
2. Импортируйте `project.godot`.
3. Нажмите **F5**.

Ожидаемый результат: тёмный экран с надписью **PHASE 0 OK — mobile project
configured**, версией Godot, рендерером, физическим движком и размером
вьюпорта. В консоли будет строка `[Phase 0] OK | ...`.

## Headless smoke-test

```bash
godot --headless --path . --script res://tests/phase0_smoke.gd
```

Ожидаемый вывод: `PHASE0_SMOKE_OK`, код возврата `0`.

## CI и Android APK

GitHub Actions workflow `.github/workflows/android-apk.yml` выполняет проверки
качества, собирает Android APK и публикует релизы:

- PR в `main` и ручной запуск (`workflow_dispatch`) — artifact с debug APK;
- push в `main` — debug APK и GitHub Release `v0.1.<номер запуска>` с
  `TACTICAL_VS.apk` (как в `FRONTLINE_Godot`);
- push тега `vMAJOR.MINOR.PATCH` — подписанный release APK и GitHub Release.

Сборка идёт на Godot 4.7.2, JDK 17 и Android SDK API 36; секреты подписи
хранятся только в GitHub Secrets. Полное описание, локальные команды и
требования к секретам — в `docs/CI_ANDROID.md`.

## Структура

```text
TACTICAL_VS/
├── .github/         # workflow GitHub Actions (Android APK)
├── assets/          # модели, текстуры, материалы, звук (1K, ETC2/ASTC)
├── ci/              # CI-скрипты, шаблон export preset, unit-тесты
├── docs/            # архитектура, CI и технические решения
├── resources/       # .tres/.res: оружие, ИИ, материалы
├── scenes/          # world, player, weapons, ai, effects, ui, dev
├── scripts/         # core, player, weapons, ai, effects, ui, dev
├── shaders/         # только мобильные шейдеры
├── tests/           # headless smoke-тесты
├── addons/          # сторонние плагины (минимум зависимостей)
├── AGENTS.md        # обязательный контракт для людей и ИИ
└── project.godot
```

## Правила

`AGENTS.md` — обязательный контракт. Если код, сцена или ассет нарушают его,
шаг не считается выполненным. `docs/ARCHITECTURE.md` описывает границы систем,
слои физики и бюджеты производительности.

## Требования к железу

- Godot 4.4+.
- Android 8.0+ (API 26+), Vulkan 1.0; GLES3 — отдельная Compatibility-сборка.
- Ориентация: sensor landscape.
- Целевой FPS: 60 (минимум 30 в худшем случае).

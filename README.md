# Worldbound

2D-песочница с видом сбоку для Android на Godot 4.7.2.

## Тесты

```sh
godot --headless --path . --import          # один раз после клона: собирает кэш классов
godot --headless --path . -s tests/run_tests.gd
```

Успех: `0 failed`, код выхода 0.

## Тесты и CI

- Локально: `godot --headless --path . --import`, затем `godot --headless --path . -s tests/run_tests.gd` (нужен Godot 4.7.2).
- GitHub Actions (`.github/workflows/tests.yml`) запускает тесты на каждый PR в main и на push в main и `claude/**`.
- Прогон красный, если код выхода не 0, есть строки `FAIL`, `SCRIPT ERROR`, `Parse Error` или `ERROR:`, либо не прошёл ни один тест.
- Число ok/FAIL и первые 30 строк ошибок видны в сводке job, полный лог в артефакте `test-log`.
- Задание `art-check`: если PR меняет `tools/art/`, запускает все `tools/art/*_all.py` и проверяет, что PNG в `assets/` совпадают с закоммиченными.
- Сливать в main только после зелёного CI.

## Карта мира картинкой

```sh
godot --headless --path . -s tools/preview_world.gd -- <код мира> world.png
```

## Снимок экрана игры

Нужен дисплей; на сервере через `xvfb-run`:

```sh
xvfb-run -a godot --path . --rendering-method gl_compatibility -s tools/screenshot.gd -- shot.png 3
```

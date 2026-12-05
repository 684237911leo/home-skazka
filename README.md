# Worldbound

2D-песочница с видом сбоку для Android на Godot 4.7.2.

## Тесты

```sh
godot --headless --path . --import          # один раз после клона: собирает кэш классов
godot --headless --path . -s tests/run_tests.gd
```

Успех: `0 failed`, код выхода 0.

## Карта мира картинкой

```sh
godot --headless --path . -s tools/preview_world.gd -- <код мира> world.png
```

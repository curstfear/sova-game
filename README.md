# Сова

Игра-головоломка: ты сидишь за чужим компьютером, читаешь письма, подключаешься к узлам через терминал и разгадываешь, что случилось с прежней хозяйкой.

## Запуск на Windows

[Скачай Sova-windows.zip](https://github.com/curstfear/sova-game/raw/main/Sova-windows.zip), распакуй и открой `Sova.exe`. F11 включает полный экран.

## Исходники

Проект открывается в Godot 4.8. Сюжет, файлы и загадки лежат в `scripts/story.gd`.

Сборка: `godot --headless --export-release Windows build/Sova.exe`

Автопрохождение: `godot res://tests/playthrough.tscn`

Шрифты IBM Plex Mono и Caveat распространяются по лицензии OFL, тексты лицензий в папке `fonts`.

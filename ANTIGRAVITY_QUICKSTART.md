# Инструкция для запуска в Antigravity

1. Создайте пустой Flutter-проект (`flutter create diary_app`) или распакуйте этот архив поверх существующего проекта с заменой файлов.
2. Положите сгенерированную иконку в `assets/icon/app_icon.png`.
3. Дайте агенту Antigravity команду:
   > «Проверь все импорты и зависимости, выполни `flutter pub get`, сгенерируй иконки через `dart run flutter_launcher_icons`, убедись что `flutter analyze` не выдаёт ошибок и собери release APK (`flutter build apk --release`).»
4. Для релиза на GitHub создайте `android/app/upload-keystore.jks` и `android/key.properties` (оба файла должны быть в `.gitignore`).

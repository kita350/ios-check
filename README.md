# ios-check

Проверка сайта в настоящем Mobile Safari: симулятор iPhone на macOS-раннере GitHub Actions.
Открывает страницу, ждёт прелоадер, листает вниз и обратно, пишет видео и кадры.

```
gh workflow run ios-check.yml -R kita350/ios-check -f url=https://example.com
gh run download <run-id> -R kita350/ios-check -n ios-check -D out
```

Параметры: `device` (по умолчанию iPhone 16), `swipes` (10), `wait` (6 с).

Ограничение: симулятор считает на GPU Mac — логика, видео и вёрстка как на iPhone, плавность близко к реальной, но не 1 в 1. Финальная проверка плавности — запись экрана с настоящего iPhone.

Репозиторий публичный: никаких секретов, данных клиентов и неопубликованных адресов.

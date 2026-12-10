# Cofre — app mobile

Flutter (Android/iOS), BLoC/Cubit, GoRouter e Dio atrás das interfaces de `lib/core`. Estrutura e convenções em
`docs/spec/docs/architecture/FLUTTER.md` e `CONVENTIONS.md`.

```sh
flutter run --flavor dev  --dart-define-from-file=../../.env.dev.local   # Convex dev
flutter run --flavor prod --dart-define-from-file=../../.env.prod.local  # Convex prod
flutter analyze && flutter test
```

Flavors configurados no Android (`com.lketerson.cofre.dev` / `com.lketerson.cofre`). Os schemes de iOS ainda não
foram criados (exigem Xcode/macOS).

## Pré-requisitos para compilar o APK no Windows

O pacote `sodium` compila a libsodium no build (hook com `configure` + `make` + NDK). No Windows, para Android, é preciso ter no PATH o **Git Bash** (`...\Git\bin`, não o bash do WSL) e o **GNU make** (`choco install make` ou `scoop install main/make`). Sem `make`, o build falha com "Something went wrong bootstrapping makefile fragments". Linux e macOS já trazem as ferramentas.

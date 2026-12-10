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

# Publicación en IzzyOnDroid (ecosistema F-Droid)

Este repositorio incluye todo lo requerido por **IzzyOnDroid**:

- Licencia libre **GPL-3.0** (`LICENSE`).
- Sin rastreadores, sin anuncios y sin Google Play Services.
- APK nativo en Flutter firmado en **GitHub Releases** bajo etiquetas `vX.Y.Z` (~11 MB ARM64 y ~24 MB universal, ambos por debajo del límite de 30 MB).
- `versionCode` determinista (`MAJOR*10000 + MINOR*100 + PATCH`, por ejemplo `v2.0.0` → `20000`).
- Bloque propietario `dependenciesInfo` desactivado en `scripts/patch_flutter_android.py` (evita alertas de *SigningBlock* en el escáner de IzzyOnDroid).
- Metadatos **Fastlane** completos y validados automáticamente en CI (`fastlane/metadata/android/es-ES` y `en-US`, con icono `512×512`, banner `1024×500`, capturas en `phoneScreenshots/` y changelogs).

---

## Cómo enviar o actualizar la solicitud en IzzyOnDroid

1. Publica la versión **`v2.0.0`** (o superior) en [Releases](https://github.com/fleond/cuadernodocente/releases) mediante el flujo **Publicar versión (APK, Windows y Linux)**.
2. Entra a **[https://codeberg.org/IzzyOnDroid/repodata/issues/new](https://codeberg.org/IzzyOnDroid/repodata/issues/new)** con estos datos:

```markdown
- **App Name:** Cuaderno del docente
- **Application ID:** `io.github.fleond.cuadernodocente`
- **Source Code:** https://github.com/fleond/cuadernodocente
- **License:** GPL-3.0-or-later (`LICENSE`)
- **Releases (signed APK):** https://github.com/fleond/cuadernodocente/releases
- **Fastlane metadata:** Yes, located at `fastlane/metadata/android/` (`en-US` and `es-ES`, including `icon.png`, `featureGraphic.png`, `phoneScreenshots/`, descriptions and changelogs)
- **Categories:** Education, Office
- **Summary:** Offline-first teacher gradebook, attendance, conduct observer, seating chart, and local PDF reports (UI in Spanish).
- **Privacy / Dependencies:**
  - 100% offline-first Flutter app, no ads, no trackers, no analytics, no Google Play Services, no proprietary blobs (`dependenciesInfo` disabled in Gradle via `scripts/patch_flutter_android.py`).
  - Optional user-configured Google Drive sync via standard OAuth 2.0 + PKCE (local loopback on `127.0.0.1`, no Play Services). Anti-Feature `NonFreeNet` can be marked if applicable for this optional feature.
- **APK size:** ~11 MB (arm64-v8a) / ~24 MB (universal)
- **Builds:** Built transparently via GitHub Actions (`.github/workflows/publicar.yml`) with Flutter stable, deterministic SemVer `versionCode` and `SHA256SUMS.txt`.
```

---

## Mantenimiento en cada nueva versión

Antes de ejecutar **Publicar versión** (`vX.Y.Z`):
1. Crea `fastlane/metadata/android/es-ES/changelogs/<versionCode>.txt` y `en-US/changelogs/<versionCode>.txt` (por ejemplo `20001.txt` para `v2.0.1`, máximo 500 caracteres) y actualiza `default.txt`.
2. Actualiza la línea `version:` en `flutter_app/pubspec.yaml` y `AboutScreen.appVersion` en `flutter_app/lib/screens/about_screen.dart`.
3. Ejecuta **Publicar versión** en GitHub Actions; el flujo validará automáticamente Fastlane (`node tests/test-fastlane.js`) y las pruebas Flutter (`flutter test`), y publicará los instaladores firmados.

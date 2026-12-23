# Publicación en IzzyOnDroid (ecosistema F-Droid)

Este repositorio ya incluye todo lo requerido por **IzzyOnDroid**:

- Licencia libre **GPL-3.0** (`LICENSE`).
- Sin rastreadores, sin anuncios y sin Google Play Services.
- APK firmado en **GitHub Releases** bajo etiquetas `vX.Y.Z`, con tamaño ~3 MB (límite: 30 MB).
- `versionCode` determinista (`MAJOR*10000 + MINOR*100 + PATCH`, por ejemplo `v1.1.5` → `10105`).
- Bloque propietario `dependenciesInfo` desactivado en `scripts/patch_gradle.py` (evita alertas de *SigningBlock* en el escáner de IzzyOnDroid).
- Metadatos **Fastlane** completos y validados automáticamente en CI (`fastlane/metadata/android/es-ES` y `en-US`, con icono `512×512`, banner `1024×500` y changelogs).

---

## Paso opcional recomendado antes de enviar: capturas de pantalla

IzzyOnDroid muestra mucho mejor tu ficha si agregas 2 a 4 capturas del celular (por ejemplo Inicio, Notas, Asistencia e Informe PDF) dentro de:

- `fastlane/metadata/android/es-ES/images/phoneScreenshots/` (`1_inicio.png`, `2_notas.png`, `3_asistencia.png`, `4_horario.png`)
- `fastlane/metadata/android/en-US/images/phoneScreenshots/` (puedes copiar las mismas imágenes).

---

## Cómo enviar la solicitud a IzzyOnDroid (5 minutos)

IzzyOnDroid gestiona las solicitudes de inclusión en **Codeberg** (el antiguo GitLab fue archivado):

1. Asegúrate de tener publicada al menos la versión **`v1.1.5`** (o superior, que ya lleva `dependenciesInfo = false` y `versionCode` determinista `10105`) en [Releases](https://github.com/fleond/cuadernodocente/releases).
2. Entra a **[https://codeberg.org/IzzyOnDroid/repo/issues/new](https://codeberg.org/IzzyOnDroid/repo/issues/new)** (crea una cuenta gratuita en Codeberg si aún no tienes).
3. Elige la plantilla **App Submission / New App** y pega estos datos:

```markdown
- **App Name:** Cuaderno del docente
- **Application ID:** `io.github.fleond.cuadernodocente`
- **Source Code:** https://github.com/fleond/cuadernodocente
- **License:** GPL-3.0-or-later (`LICENSE`)
- **Releases (signed APK):** https://github.com/fleond/cuadernodocente/releases
- **Fastlane metadata:** Yes, located at `fastlane/metadata/android/` (`en-US` and `es-ES`, including `icon.png`, `featureGraphic.png`, descriptions and changelogs)
- **Categories:** Education, Office
- **Summary:** Offline-first teacher gradebook, attendance, timetable, seating charts, and local PDF reports (UI in Spanish).
- **Privacy / Dependencies:**
  - 100% offline-first, no ads, no trackers, no analytics, no Google Play Services, no proprietary blobs (`dependenciesInfo` disabled in Gradle).
  - Optional user-configured Google Drive sync via standard OAuth 2.0 + PKCE (local loopback, no Play Services). Anti-Feature `NonFreeNet` can be marked if applicable for this optional feature.
- **APK size:** ~3.1 MB
- **Builds:** Built transparently via GitHub Actions (`.github/workflows/publicar.yml`) with deterministic SemVer `versionCode` and `SHA256SUMS.txt`.
```

4. Al enviar el *issue*, los mantenedores de IzzyOnDroid ejecutan su escáner automático sobre el último Release APK y responden normalmente en pocos días. Una vez aceptada, IzzyOnDroid detecta automáticamente cada nueva versión `v*` que publiques en GitHub Releases.

---

## Mantenimiento en cada nueva versión

Antes de ejecutar **Publicar versión** (`vX.Y.Z`):
1. Crea `fastlane/metadata/android/es-ES/changelogs/<versionCode>.txt` y `en-US/changelogs/<versionCode>.txt` (por ejemplo `10106.txt` para `v1.1.6`, máximo 500 caracteres).
2. Ejecuta **Publicar versión** en GitHub Actions; el flujo validará automáticamente Fastlane (`npm test`) y publicará el APK firmado con el `versionCode` exacto.

# Guía para publicar una versión (APK, Windows y Linux)

Tiempo: unos 30 minutos la primera vez; después, 2 minutos por versión.

## 0. Antes de empezar
- El repositorio debe ser **público** para que cualquiera pueda descargar desde *Releases*.
- Esta versión cambia el **identificador** (`io.github.fleond.cuadernodocente`) y la **firma**. Android lo trata como otra app: **desinstala la anterior una sola vez**, después de hacer una copia (*Más > Copias de seguridad* o sincronización con Drive).

## 1. Crear tu llave de firma (una sola vez)
Necesitas Java (`keytool`). En Windows puedes abrir "Símbolo del sistema" si tienes Java; si no, usa Linux/Mac, o pídeme otra forma. Ejecuta:

```
keytool -genkeypair -v -keystore cuaderno-release.keystore -alias cuaderno -keyalg RSA -keysize 2048 -validity 10000
```

Te pedirá una contraseña (la del almacén) y datos de nombre. Usa la misma contraseña para la llave si te la pide.

**Guarda `cuaderno-release.keystore` y las contraseñas en al menos dos lugares seguros (por ejemplo un gestor de contraseñas y una memoria USB). Si las pierdes, nunca podrás actualizar la app instalada. No las subas al repositorio.**

## 2. Convertir la llave a texto (base64)
- Linux/Mac: `base64 -w0 cuaderno-release.keystore > keystore.b64`
- Windows (PowerShell): `[Convert]::ToBase64String([IO.File]::ReadAllBytes("cuaderno-release.keystore")) | Out-File -Encoding ascii keystore.b64`

## 3. Guardar los secretos en GitHub
En el repositorio: **Settings > Secrets and variables > Actions > New repository secret**. Crea estos cuatro:

| Nombre | Valor |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | el contenido completo de `keystore.b64` |
| `ANDROID_KEYSTORE_PASSWORD` | la contraseña del almacén |
| `ANDROID_KEY_ALIAS` | `cuaderno` (o el alias que usaste) |
| `ANDROID_KEY_PASSWORD` | la contraseña de la llave (normalmente la misma) |

Después borra `keystore.b64` del computador.

## 4. Subir el proyecto
Asegúrate de incluir `flutter_app/`, `.github/workflows/`, `scripts/`, `fastlane/`, `resources/`, `LICENSE` y `PRIVACIDAD.md`. No subas nunca tu archivo `.keystore` al repositorio.

## 5. Publicar la versión

**Opción A, el botón (la más simple):**
1. En el repositorio entra a **Actions**, elige **Publicar versión (APK, Windows y Linux)** en la lista de la izquierda.
2. Pulsa **Run workflow**, escribe la versión (por ejemplo `v2.0.0`) y confirma. El botón solo aparece si el archivo `.github/workflows/publicar.yml` está en la rama principal (`main`) y las Actions están activadas (Settings > Actions > General > Allow all actions).
3. El flujo valida Fastlane, ejecuta las pruebas Flutter, compila y firma los APKs (ARM64 y universal), genera el instalador `.exe` + `.zip` de Windows y el `.tar.gz` de Linux con `.desktop`, calcula `SHA256SUMS.txt` y crea el Release.

**Opción B, con una etiqueta:**
1. En el repositorio: **Releases > Draft a new release**.
2. En *Choose a tag* escribe `v2.0.0` y pulsa **Create new tag on publish**.
3. Pulsa **Publish release**. (También sirve crear la etiqueta desde la terminal con `git tag v2.0.0 && git push origin v2.0.0`.)
4. Ve a **Actions > Publicar versión** y espera unos minutos. Al terminar, el Release tendrá los `.apk` firmados, `Setup.exe`, `.zip` portable, `.tar.gz` de Linux y `SHA256SUMS.txt`.

Si falla por "Falta un secreto de firma", revisa los nombres de los cuatro secretos.

> Nota: al crear la versión desde la web de Releases, GitHub puede mostrar una publicación vacía y luego el flujo la completa con los archivos. Si ya existe una publicación con esa etiqueta, el flujo le añade los archivos.

## 6. Versiones siguientes
1. Realiza los cambios en `flutter_app/`, actualiza la versión en `flutter_app/pubspec.yaml` y `flutter_app/lib/screens/about_screen.dart`, y añade los changelogs en `fastlane/metadata/android/{es-ES,en-US}/changelogs/<versionCode>.txt`.
2. Ejecuta **Publicar versión** con la etiqueta nueva (`v2.0.1`, `v2.1.0`…): `versionCode` se calcula automáticamente como `MAJOR*10000 + MINOR*100 + PATCH`.
3. Los usuarios descargan el nuevo archivo y se instala encima, conservando sus datos.

## 7. Comprobar antes de anunciar
- Instala el APK en un celular y una tableta con datos reales; prueba notas, asistencia, PDF y sincronización.
- Verifica la integridad: `sha256sum -c SHA256SUMS.txt`.
- Para Windows, explica el aviso "Windows protegió su PC" (más información > ejecutar de todas formas): el instalador no tiene certificado de pago.

## 8. Más adelante
- **F-Droid:** viable (GPL-3.0, sin servicios de Google). Pide un identificador estable y metadatos; puedo prepararlos.
- **Google Play:** cuenta de desarrollador (25 USD, pago único), paquete `.aab` firmado y política de privacidad en una página web pública.
- **Sincronización con Drive para otros docentes:** cada uno crea su propio ID de cliente de Google. Un inicio de sesión en un clic requiere verificar la app con Google.

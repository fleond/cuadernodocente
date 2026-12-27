"""Prepara el proyecto Android de Flutter para pruebas o publicación (IzzyOnDroid / GitHub Releases):
- Fija versionCode determinista (MAJOR*10000 + MINOR*100 + PATCH) y versionName
- Fija applicationId y android:label (--production usa io.github.fleond.cuadernodocente / Cuaderno del docente)
- Añade dependenciesInfo { includeInApk = false; includeInBundle = false } (requerido por IzzyOnDroid / F-Droid)
- Configura firma release con KEYSTORE_FILE/KEYSTORE_PASSWORD/KEY_ALIAS/KEY_PASSWORD si están definidos
- Asegura permiso INTERNET, bloque <queries> (https, mailto, sms, tel) y deep link cuadernodocente://oauth-done

Uso:
  python3 scripts/patch_flutter_android.py <version> [--app-dir flutter_app] [--production]
"""
import argparse
import os
import pathlib
import re


def compute_version_code(version_name: str) -> int:
    m = re.match(r"^v?(\d+)\.(\d+)\.(\d+)", version_name.strip())
    if not m:
        raise ValueError(f"Versión semántica no válida: {version_name!r}")
    return int(m.group(1)) * 10000 + int(m.group(2)) * 100 + int(m.group(3))


def patch_gradle(app_dir: pathlib.Path, version_name: str, version_code: int, app_id: str) -> None:
    kts = app_dir / "android/app/build.gradle.kts"
    groovy = app_dir / "android/app/build.gradle"
    is_kts = kts.exists()
    gradle_path = kts if is_kts else groovy
    if not gradle_path.exists():
        raise FileNotFoundError(f"No se encontró build.gradle(.kts) en {app_dir / 'android/app'}")

    s = gradle_path.read_text(encoding="utf-8")

    # 1. applicationId, versionCode, versionName
    if is_kts:
        s = re.sub(r'applicationId\s*=\s*"[^"]*"', f'applicationId = "{app_id}"', s, count=1)
        s = re.sub(r"versionCode\s*=\s*[^\n]+", f"versionCode = {version_code}", s, count=1)
        s = re.sub(r"versionName\s*=\s*[^\n]+", f'versionName = "{version_name}"', s, count=1)
    else:
        s = re.sub(r'applicationId\s+"[^"]*"', f'applicationId "{app_id}"', s, count=1)
        s = re.sub(r"versionCode\s+[^\n]+", f"versionCode {version_code}", s, count=1)
        s = re.sub(r"versionName\s+[^\n]+", f'versionName "{version_name}"', s, count=1)

    # 2. dependenciesInfo (limpieza IzzyOnDroid / F-Droid)
    if "dependenciesInfo" not in s:
        dep_block = (
            "\n    dependenciesInfo {\n"
            "        includeInApk = false\n"
            "        includeInBundle = false\n"
            "    }\n"
        )
        s, n = re.subn(r"(\n\s*buildTypes\s*\{)", dep_block + r"\1", s, count=1)
        assert n == 1, "No se encontró buildTypes en build.gradle(.kts) para dependenciesInfo"

    # 2b. Core library desugaring (requerido por flutter_local_notifications en Android)
    if "desugar_jdk_libs" not in s:
        if is_kts:
            s, n = re.subn(
                r"(compileOptions\s*\{)",
                r"\1\n        isCoreLibraryDesugaringEnabled = true",
                s,
                count=1,
            )
            assert n == 1, "No se encontró compileOptions en build.gradle.kts"
            if re.search(r"\bdependencies\s*\{", s):
                s, _ = re.subn(
                    r"(dependencies\s*\{)",
                    r'\1\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")',
                    s,
                    count=1,
                )
            else:
                s += (
                    "\n\ndependencies {\n"
                    '    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n'
                    "}\n"
                )
        else:
            s, n = re.subn(
                r"(compileOptions\s*\{)",
                r"\1\n        coreLibraryDesugaringEnabled true",
                s,
                count=1,
            )
            assert n == 1, "No se encontró compileOptions en build.gradle"
            if re.search(r"\bdependencies\s*\{", s):
                s, _ = re.subn(
                    r"(dependencies\s*\{)",
                    r"\1\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'",
                    s,
                    count=1,
                )
            else:
                s += (
                    "\n\ndependencies {\n"
                    "    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n"
                    "}\n"
                )

    # 3. Firma de producción (opcional si no existen secretos en pruebas)
    env = {
        k: os.environ.get(k, "")
        for k in ("KEYSTORE_FILE", "KEYSTORE_PASSWORD", "KEY_ALIAS", "KEY_PASSWORD")
    }
    has_signing = all(env.values())
    if has_signing and "KEYSTORE_FILE" not in s:
        if is_kts:
            signing_block = (
                "\n    signingConfigs {\n"
                '        create("release") {\n'
                '            storeFile = file(System.getenv("KEYSTORE_FILE"))\n'
                '            storePassword = System.getenv("KEYSTORE_PASSWORD")\n'
                '            keyAlias = System.getenv("KEY_ALIAS")\n'
                '            keyPassword = System.getenv("KEY_PASSWORD")\n'
                "        }\n"
                "    }\n"
            )
            s, n = re.subn(r"(\n\s*buildTypes\s*\{)", signing_block + r"\1", s, count=1)
            assert n == 1, "No se encontró buildTypes en build.gradle.kts"
            if 'signingConfigs.getByName("debug")' in s:
                s = s.replace(
                    'signingConfigs.getByName("debug")',
                    'signingConfigs.getByName("release")',
                    1,
                )
            else:
                s, n2 = re.subn(
                    r'(release\s*\{)',
                    r'\1\n            signingConfig = signingConfigs.getByName("release")',
                    s,
                    count=1,
                )
                assert n2 == 1, "No se encontró bloque release en build.gradle.kts"
        else:
            signing_block = (
                "\n    signingConfigs {\n"
                "        release {\n"
                '            storeFile file(System.getenv("KEYSTORE_FILE"))\n'
                '            storePassword System.getenv("KEYSTORE_PASSWORD")\n'
                '            keyAlias System.getenv("KEY_ALIAS")\n'
                '            keyPassword System.getenv("KEY_PASSWORD")\n'
                "        }\n"
                "    }\n"
            )
            s, n = re.subn(r"(\n\s*buildTypes\s*\{)", signing_block + r"\1", s, count=1)
            assert n == 1, "No se encontró buildTypes en build.gradle"
            if "signingConfigs.debug" in s:
                s = s.replace("signingConfigs.debug", "signingConfigs.release", 1)
            else:
                s, n2 = re.subn(
                    r"(release\s*\{)",
                    r"\1\n            signingConfig signingConfigs.release",
                    s,
                    count=1,
                )
                assert n2 == 1, "No se encontró bloque release en build.gradle"

    gradle_path.write_text(s, encoding="utf-8")
    print(
        f"Gradle actualizado ({gradle_path.name}): appId={app_id}, "
        f"versionName={version_name}, versionCode={version_code}, "
        f"signing={'release' if has_signing else 'debug/test'}"
    )


def patch_manifest(app_dir: pathlib.Path, label: str) -> None:
    manifest = app_dir / "android/app/src/main/AndroidManifest.xml"
    if not manifest.exists():
        raise FileNotFoundError(f"No se encontró {manifest}")

    ms = manifest.read_text(encoding="utf-8")

    # 1. Nombre visible de la app
    ms = re.sub(r'android:label="[^"]*"', f'android:label="{label}"', ms, count=1)

    # 2. Permisos INTERNET y notificaciones locales (recordatorios de clase/copia)
    for perm in (
        "android.permission.INTERNET",
        "android.permission.POST_NOTIFICATIONS",
        "android.permission.RECEIVE_BOOT_COMPLETED",
    ):
        if perm not in ms:
            ms, n = re.subn(
                r"(<manifest[^>]*>)",
                rf'\1\n    <uses-permission android:name="{perm}" />',
                ms,
                count=1,
            )
            assert n == 1, "No se encontró etiqueta <manifest> en AndroidManifest.xml"

    # 3. Deep link cuadernodocente://oauth-done para regresar del navegador tras OAuth PKCE
    if 'android:scheme="cuadernodocente"' not in ms:
        deep_link = (
            "\n            <intent-filter>\n"
            '                <action android:name="android.intent.action.VIEW" />\n'
            '                <category android:name="android.intent.category.DEFAULT" />\n'
            '                <category android:name="android.intent.category.BROWSABLE" />\n'
            '                <data android:scheme="cuadernodocente" android:host="oauth-done" />\n'
            "            </intent-filter>\n"
        )
        ms, n = re.subn(r"(\s*</activity>)", deep_link + r"\1", ms, count=1)
        assert n == 1, "No se encontró </activity> en AndroidManifest.xml"

    # 4. Bloque <queries> para Android 11+ (WhatsApp/https, correo, SMS y llamadas)
    extra_intents = (
        "        <intent>\n"
        '            <action android:name="android.intent.action.VIEW" />\n'
        '            <data android:scheme="https" />\n'
        "        </intent>\n"
        "        <intent>\n"
        '            <action android:name="android.intent.action.SENDTO" />\n'
        '            <data android:scheme="mailto" />\n'
        "        </intent>\n"
        "        <intent>\n"
        '            <action android:name="android.intent.action.VIEW" />\n'
        '            <data android:scheme="sms" />\n'
        "        </intent>\n"
        "        <intent>\n"
        '            <action android:name="android.intent.action.DIAL" />\n'
        '            <data android:scheme="tel" />\n'
        "        </intent>\n"
    )
    if 'android:scheme="mailto"' not in ms:
        if "</queries>" in ms:
            ms = ms.replace("</queries>", extra_intents + "    </queries>", 1)
        else:
            ms = ms.replace(
                "</manifest>",
                f"    <queries>\n{extra_intents}    </queries>\n</manifest>",
                1,
            )

    manifest.write_text(ms, encoding="utf-8")
    print(f"AndroidManifest.xml actualizado: label={label!r}, INTERNET, queries y deep link OAuth")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("version", help="Versión semántica, ej. 2.0.0 o v2.0.0")
    parser.add_argument("--app-dir", default="flutter_app", help="Carpeta del proyecto Flutter")
    parser.add_argument(
        "--production",
        action="store_true",
        help="Usa el applicationId oficial io.github.fleond.cuadernodocente y nombre 'Cuaderno del docente'",
    )
    args = parser.parse_args()

    version_name = args.version.strip().lstrip("v")
    version_code = compute_version_code(version_name)
    app_dir = pathlib.Path(args.app_dir)

    if args.production:
        app_id = "io.github.fleond.cuadernodocente"
        label = "Cuaderno del docente"
    else:
        app_id = "io.github.fleond.cuaderno_docente_flutter"
        label = "Cuaderno Flutter"

    patch_gradle(app_dir, version_name, version_code, app_id)
    patch_manifest(app_dir, label)


if __name__ == "__main__":
    main()

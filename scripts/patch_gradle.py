"""Ajusta android/app/build.gradle.
Uso: python3 scripts/patch_gradle.py <versionCode> [versionName]
Si existen KEYSTORE_FILE, KEYSTORE_PASSWORD, KEY_ALIAS y KEY_PASSWORD (variables de entorno),
configura la firma de la versión de lanzamiento (release) con esa llave."""
import os, re, sys, pathlib
build = int(sys.argv[1])
name = sys.argv[2] if len(sys.argv) > 2 else "1.%d" % build
p = pathlib.Path("android/app/build.gradle")
s = p.read_text()
s = re.sub(r"versionCode\s+\d+", "versionCode %d" % build, s, count=1)
s = re.sub(r'versionName\s+"[^"]*"', 'versionName "%s"' % name, s, count=1)
env = {k: os.environ.get(k, "") for k in ("KEYSTORE_FILE", "KEYSTORE_PASSWORD", "KEY_ALIAS", "KEY_PASSWORD")}
if all(env.values()) and "signingConfigs.release" not in s:
    block = '''
    signingConfigs {
        release {
            storeFile file(System.getenv("KEYSTORE_FILE"))
            storePassword System.getenv("KEYSTORE_PASSWORD")
            keyAlias System.getenv("KEY_ALIAS")
            keyPassword System.getenv("KEY_PASSWORD")
        }
    }
'''
    s, n = re.subn(r"(\n\s*buildTypes\s*\{)", block + r"\1", s, count=1)
    assert n == 1, "No se encontró buildTypes en build.gradle"
    s, n = re.subn(r"(buildTypes\s*\{\s*release\s*\{)", r"\1\n            signingConfig signingConfigs.release", s, count=1)
    assert n == 1, "No se encontró el bloque release en build.gradle"
p.write_text(s)
print(re.findall(r"versionCode.*|versionName.*|signingConfig.*", s))

# Garantiza que FileProvider exponga cache, files y external para compartir PDF y copias en Android
fp = pathlib.Path("android/app/src/main/res/xml/file_paths.xml")
fp.parent.mkdir(parents=True, exist_ok=True)
fp.write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<paths xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <cache-path name="my_cache_images" path="." />\n'
    '    <files-path name="my_internal_files" path="." />\n'
    '    <external-path name="my_images" path="." />\n'
    '    <external-files-path name="my_external_files" path="." />\n'
    '    <external-cache-path name="my_external_cache" path="." />\n'
    '</paths>\n',
    encoding="utf-8",
)
print("file_paths.xml actualizado")

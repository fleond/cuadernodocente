import re, sys, pathlib
build = int(sys.argv[1])
p = pathlib.Path("android/app/build.gradle")
s = p.read_text()
s = re.sub(r"versionCode\s+\d+", "versionCode %d" % build, s, count=1)
s = re.sub(r'versionName\s+"[^"]*"', 'versionName "1.%d"' % build, s, count=1)
if "signing/debug.keystore" not in s:
    block = '''
    signingConfigs {
        debug {
            storeFile file("../../signing/debug.keystore")
            storePassword "android"
            keyAlias "androiddebugkey"
            keyPassword "android"
        }
    }
'''
    s = re.sub(r"(\n\s*buildTypes\s*\{)", block + r"\1", s, count=1)
    assert "signing/debug.keystore" in s, "No se pudo insertar signingConfigs"
p.write_text(s)
print(re.findall(r"versionCode.*|versionName.*", s))

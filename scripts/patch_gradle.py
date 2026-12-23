"""Ajusta el proyecto Android generado por Capacitor antes de compilar:
- versionCode determinista (SemVer -> MAJOR*10000 + MINOR*100 + PATCH), versionName y firma release
- dependenciesInfo { includeInApk = false; includeInBundle = false } (requerido para IzzyOnDroid / F-Droid)
- file_paths.xml para FileProvider (PDF y copias)
- Plugin nativo OAuthLoopbackPlugin.java + registro en MainActivity.java + deep link de retorno en AndroidManifest.xml

Uso: python3 scripts/patch_gradle.py <versionCode|auto> [versionName]"""
import os, re, sys, pathlib

raw_build = sys.argv[1]
name = sys.argv[2] if len(sys.argv) > 2 else ("1.%s" % raw_build)
if raw_build == "auto":
    m = re.match(r"^v?(\d+)\.(\d+)\.(\d+)", name.strip())
    if not m:
        raise ValueError("Versión semántica no válida para versionCode automático: %r" % (name,))
    build = int(m.group(1)) * 10000 + int(m.group(2)) * 100 + int(m.group(3))
else:
    build = int(raw_build)

p = pathlib.Path("android/app/build.gradle")
s = p.read_text(encoding="utf-8")
s = re.sub(r"versionCode\s+\d+", "versionCode %d" % build, s, count=1)
s = re.sub(r'versionName\s+"[^"]*"', 'versionName "%s"' % name, s, count=1)

# Desactiva el bloque propietario SigningBlock/dependenciesInfo de Google (limpieza IzzyOnDroid/F-Droid)
if "dependenciesInfo" not in s:
    dep_block = '''
    dependenciesInfo {
        includeInApk = false
        includeInBundle = false
    }
'''
    s, n = re.subn(r"(\n\s*buildTypes\s*\{)", dep_block + r"\1", s, count=1)
    assert n == 1, "No se encontró buildTypes en build.gradle para dependenciesInfo"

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
p.write_text(s, encoding="utf-8")
print(re.findall(r"versionCode.*|versionName.*|signingConfig.*", s))

# 1. Garantiza que FileProvider exponga cache, files y external para compartir PDF y copias en Android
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

# 2. Plugin nativo OAuthLoopbackPlugin para OAuth 2.0 + PKCE vía loopback 127.0.0.1 (sin Play Services)
pkg_dir = pathlib.Path("android/app/src/main/java/io/github/fleond/cuadernodocente")
pkg_dir.mkdir(parents=True, exist_ok=True)

plugin_java = r'''package io.github.fleond.cuadernodocente;

import android.content.Intent;
import android.net.Uri;
import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.net.URLDecoder;
import java.net.URLEncoder;
import java.util.HashMap;
import java.util.Map;

@CapacitorPlugin(name = "OAuthLoopback")
public class OAuthLoopbackPlugin extends Plugin {
    private volatile ServerSocket activeServer;

    private synchronized void closeActive() {
        if (activeServer != null) {
            try { activeServer.close(); } catch (Exception ignored) {}
            activeServer = null;
        }
    }

    @PluginMethod
    public void cancel(PluginCall call) {
        closeActive();
        call.resolve();
    }

    @PluginMethod
    public void start(final PluginCall call) {
        final String clientId = call.getString("clientId", "");
        final String scope = call.getString("scope", "https://www.googleapis.com/auth/drive.file");
        final String challenge = call.getString("challenge", "");
        final String method = call.getString("method", "S256");
        final String expectedState = call.getString("state", "");

        if (clientId == null || clientId.isEmpty()) {
            call.reject("Falta el ID de cliente");
            return;
        }

        closeActive();

        final ServerSocket server;
        final int port;
        try {
            server = new ServerSocket(0, 4, InetAddress.getByName("127.0.0.1"));
            server.setSoTimeout(300000);
            port = server.getLocalPort();
            activeServer = server;
        } catch (Exception e) {
            call.reject("No se pudo iniciar el receptor local: " + e.getMessage());
            return;
        }

        final String redirectUri = "http://127.0.0.1:" + port + "/callback";
        try {
            String authUrl = "https://accounts.google.com/o/oauth2/v2/auth"
                + "?client_id=" + URLEncoder.encode(clientId, "UTF-8")
                + "&redirect_uri=" + URLEncoder.encode(redirectUri, "UTF-8")
                + "&response_type=code"
                + "&scope=" + URLEncoder.encode(scope, "UTF-8")
                + "&access_type=offline"
                + "&prompt=consent"
                + "&code_challenge=" + URLEncoder.encode(challenge, "UTF-8")
                + "&code_challenge_method=" + URLEncoder.encode(method, "UTF-8")
                + "&state=" + URLEncoder.encode(expectedState, "UTF-8");

            Intent intent = new Intent(Intent.ACTION_VIEW, Uri.parse(authUrl));
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            getActivity().startActivity(intent);
        } catch (Exception e) {
            closeActive();
            call.reject("No se pudo abrir el navegador: " + e.getMessage());
            return;
        }

        new Thread(new Runnable() {
            @Override
            public void run() {
                try {
                    while (!server.isClosed()) {
                        Socket sock = server.accept();
                        try {
                            sock.setSoTimeout(10000);
                            BufferedReader in = new BufferedReader(new InputStreamReader(sock.getInputStream(), "UTF-8"));
                            String line = in.readLine();
                            if (line == null || line.isEmpty()) {
                                sock.close();
                                continue;
                            }
                            String[] parts = line.split(" ");
                            String target = parts.length > 1 ? parts[1] : "/";
                            while (true) {
                                String h = in.readLine();
                                if (h == null || h.isEmpty()) break;
                            }

                            if (!target.startsWith("/callback")) {
                                sendHttp(sock, "404 Not Found", "text/plain; charset=utf-8", "Not found");
                                sock.close();
                                continue;
                            }

                            Map<String, String> q = parseQuery(target);
                            String err = q.get("error");
                            String code = q.get("code");
                            String st = q.get("state");

                            if (err != null && !err.isEmpty()) {
                                sendHttp(sock, "200 OK", "text/html; charset=utf-8",
                                    pageHtml(false, "Autorización cancelada", "Vuelve a Cuaderno del docente."));
                                sock.close();
                                closeActive();
                                call.reject("access_denied".equals(err)
                                    ? "Cancelaste la autorización en Google."
                                    : "Google respondió: " + err);
                                return;
                            }

                            if (code == null || code.isEmpty() || (expectedState != null && !expectedState.isEmpty() && !expectedState.equals(st))) {
                                sendHttp(sock, "400 Bad Request", "text/html; charset=utf-8",
                                    pageHtml(false, "Respuesta no válida", "Vuelve a intentarlo desde la app."));
                                sock.close();
                                closeActive();
                                call.reject("Respuesta de autorización no válida (state).");
                                return;
                            }

                            sendHttp(sock, "200 OK", "text/html; charset=utf-8",
                                pageHtml(true, "¡Cuenta conectada!", "Volviendo a Cuaderno del docente…"));
                            sock.close();
                            closeActive();

                            JSObject res = new JSObject();
                            res.put("code", code);
                            res.put("state", st);
                            res.put("redirectUri", redirectUri);
                            call.resolve(res);
                            return;
                        } catch (Exception inner) {
                            try { sock.close(); } catch (Exception ignored) {}
                        }
                    }
                    call.reject("Autorización cancelada.");
                } catch (Exception e) {
                    closeActive();
                    call.reject("Autorización cancelada o tiempo agotado.");
                }
            }
        }).start();
    }

    private static Map<String, String> parseQuery(String target) {
        Map<String, String> map = new HashMap<>();
        int qi = target.indexOf('?');
        if (qi < 0) return map;
        String qs = target.substring(qi + 1);
        for (String pair : qs.split("&")) {
            if (pair.isEmpty()) continue;
            int eq = pair.indexOf('=');
            try {
                String k = eq >= 0 ? URLDecoder.decode(pair.substring(0, eq), "UTF-8") : URLDecoder.decode(pair, "UTF-8");
                String v = eq >= 0 ? URLDecoder.decode(pair.substring(eq + 1), "UTF-8") : "";
                map.put(k, v);
            } catch (Exception ignored) {}
        }
        return map;
    }

    private static void sendHttp(Socket sock, String status, String ct, String body) throws Exception {
        byte[] b = body.getBytes("UTF-8");
        String head = "HTTP/1.1 " + status + "\r\nContent-Type: " + ct
            + "\r\nContent-Length: " + b.length
            + "\r\nConnection: close\r\n\r\n";
        OutputStream out = sock.getOutputStream();
        out.write(head.getBytes("UTF-8"));
        out.write(b);
        out.flush();
    }

    private static String pageHtml(boolean ok, String title, String msg) {
        String col = ok ? "#0B6B55" : "#A12A2A";
        return "<!doctype html><html lang=\"es\"><head><meta charset=\"utf-8\">"
            + "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"
            + "<title>" + title + "</title>"
            + "<script>setTimeout(function(){location.href='cuadernodocente://oauth-done';},250);</script>"
            + "</head><body style=\"font-family:system-ui,sans-serif;background:#F5F6F2;color:#17302A;text-align:center;padding:48px 20px\">"
            + "<div style=\"background:#fff;border:1px solid #DDE3DE;border-radius:16px;padding:28px 20px;max-width:400px;margin:0 auto\">"
            + "<h2 style=\"margin:0 0 10px;color:" + col + "\">" + title + "</h2>"
            + "<p style=\"color:#4F625C;line-height:1.5\">" + msg + "</p>"
            + "<a href=\"cuadernodocente://oauth-done\" style=\"display:inline-block;margin-top:14px;padding:12px 22px;background:#0B6B55;color:#fff;border-radius:10px;text-decoration:none;font-weight:700\">Volver a la app</a>"
            + "</div></body></html>";
    }
}
'''
(pkg_dir / "OAuthLoopbackPlugin.java").write_text(plugin_java, encoding="utf-8")

main_act = pkg_dir / "MainActivity.java"
main_act.write_text(
    "package io.github.fleond.cuadernodocente;\n\n"
    "import android.os.Bundle;\n"
    "import com.getcapacitor.BridgeActivity;\n\n"
    "public class MainActivity extends BridgeActivity {\n"
    "    @Override\n"
    "    public void onCreate(Bundle savedInstanceState) {\n"
    "        registerPlugin(OAuthLoopbackPlugin.class);\n"
    "        super.onCreate(savedInstanceState);\n"
    "    }\n"
    "}\n",
    encoding="utf-8",
)
print("OAuthLoopbackPlugin.java y MainActivity.java actualizados")

# 3. Deep link cuadernodocente://oauth-done en AndroidManifest.xml para volver a la app tras autorizar
manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
if manifest.exists():
    ms = manifest.read_text(encoding="utf-8")
    if 'android:scheme="cuadernodocente"' not in ms:
        deep_link = (
            '\n            <intent-filter>\n'
            '                <action android:name="android.intent.action.VIEW" />\n'
            '                <category android:name="android.intent.category.DEFAULT" />\n'
            '                <category android:name="android.intent.category.BROWSABLE" />\n'
            '                <data android:scheme="cuadernodocente" android:host="oauth-done" />\n'
            '            </intent-filter>\n'
        )
        ms, n = re.subn(r"(\s*</activity>)", deep_link + r"\1", ms, count=1)
        assert n == 1, "No se encontró </activity> en AndroidManifest.xml"
        manifest.write_text(ms, encoding="utf-8")
        print("AndroidManifest.xml actualizado con deep link cuadernodocente://oauth-done")

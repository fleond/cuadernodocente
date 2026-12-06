# Cuaderno del docente: proyecto para generar el APK

Este proyecto envuelve la app web en una app Android (Capacitor). El APK se compila gratis en GitHub; no necesitas instalar nada en tu computador.

## Pasos (unos 10 minutos)

1. Crea una cuenta en https://github.com (si no tienes) y un repositorio nuevo, por ejemplo `cuaderno-docente`, privado o público.
2. Sube todo el contenido de esta carpeta al repositorio:
   - En el repositorio pulsa **Add file > Upload files** y arrastra los archivos y las carpetas `www` y `resources`.
   - La carpeta `.github` es oculta y a veces no se arrastra. Si no aparece: **Add file > Create new file**, escribe en el nombre `.github/workflows/build-apk.yml` y pega el contenido de ese archivo.
3. Entra a la pestaña **Actions**. La compilación arranca sola al subir los archivos (o pulsa **Compilar APK > Run workflow**). Tarda de 5 a 10 minutos.
4. Al terminar (check verde), abre la ejecución y descarga **cuaderno-docente-apk** al final de la página (es un zip que contiene `app-debug.apk`).
5. Pasa el APK al celular (cable, Drive o WhatsApp), ábrelo y acepta **instalar apps de origen desconocido** cuando Android lo pida.

## Notas

- El APK es de depuración: sirve para probar e instalar en tu celular, pero no para publicar en Google Play (eso requiere firmarlo).
- Si la compilación falla, abre el paso en rojo en Actions y envíame el mensaje de error.
- La app guarda los datos en el celular. Usa **Más > Copias de seguridad > Enviar copia a Drive / nube** para respaldarlos: dentro del APK abre el menú nativo de compartir de Android.
- Para actualizar la app, reemplaza los archivos de `www/` en el repositorio y se compila un APK nuevo.

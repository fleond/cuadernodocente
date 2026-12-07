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

## Actualizar sin perder datos (firma fija)

Esta carpeta incluye `signing/debug.keystore`. El flujo de trabajo la usa en cada compilación, así que **todos los APK nuevos tienen la misma firma y se instalan encima del anterior conservando tus datos**.
Sube también la carpeta `signing` al repositorio.

Importante: el primer APK que instalaste antes de este cambio tenía otra firma. Para pasar a la firma fija solo esa vez:
1. En la app abre **Más > Copias de seguridad** y envía una copia a tu Drive (o usa la sincronización con Drive si ya la tenías).
2. Desinstala la app, instala el APK nuevo y restaura la copia (**Más > Copias de seguridad > Restaurar**) o conecta la sincronización.
Desde ahí, cada versión nueva se instala encima sin desinstalar.

## Sincronización con Google Drive

En **Más > Sincronización** conectas tu cuenta de Google con un código (sin Play Services). Necesitas crear una vez un «ID de cliente OAuth» de tipo *Televisores y dispositivos de entrada limitada* en https://console.cloud.google.com (la guía paso a paso está dentro de la app). Usa los mismos ID y secreto en todos tus dispositivos. Los datos viajan en un archivo de tu propio Drive.

## Años lectivos

En **Más > Años lectivos** (o tocando el año en el encabezado) eliges el año con el que trabajas. Cada año guarda por separado sus cursos, estudiantes, notas, asistencia, nivelaciones y distribución del aula. Al crear un año nuevo puedes copiar los cursos, las categorías con sus porcentajes y, si quieres, los estudiantes (sin notas ni asistencia). Los datos que ya tenías quedan en el año de sus fechas más recientes. Las copias de seguridad y la sincronización con Drive incluyen todos los años.

Si ya usas la sincronización en dos dispositivos: sincroniza en ambos antes de actualizar la app, y luego actualiza los dos.

## Orden de listas y ruleta

- En Estudiantes, Notas y Asistencia puedes ordenar la lista **por nombre o por apellido**. En **Más > Ajustes > Listados de estudiantes** indicas cómo escribes los nombres (nombres y luego apellidos, o al revés) y si tienen uno o dos apellidos. Si algún estudiante no se ordena bien, escribe sus apellidos en el campo opcional «Apellidos» de su ficha.
- **Ruleta** (botón en Estudiantes y en Inicio): elige un estudiante al azar (por defecto solo presentes hoy y sin repetir hasta terminar la ronda) y desde la misma pantalla guardas su nota en la **actividad en curso** o como **Participación**.

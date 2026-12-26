<div align="center">

<img src="fastlane/metadata/android/es-ES/images/featureGraphic.png" alt="Cuaderno del docente" width="100%" />

# Cuaderno del docente

**Cuaderno académico, asistencia, observador de convivencia, plano interactivo del aula e informes PDF — 100 % offline, gratuito y de código abierto.**

[![Última versión](https://img.shields.io/github/v/release/fleond/cuadernodocente?label=Versi%C3%B3n&color=0B6B55)](https://github.com/fleond/cuadernodocente/releases/latest)
[![Licencia GPL-3.0](https://img.shields.io/github/license/fleond/cuadernodocente?label=Licencia&color=1F4E8C)](LICENSE)
[![Plataformas](https://img.shields.io/badge/Plataformas-Android%20%7C%20Windows%20%7C%20Linux-2E7D32)](#descarga-e-instalación)
[![Privacidad](https://img.shields.io/badge/Privacidad-100%25%20Offline%20%C2%B7%20Sin%20rastreadores-455A64)](PRIVACIDAD.md)

[Descargar](#descarga-e-instalación) · [Capturas](#capturas-de-pantalla) · [Funcionalidades](#funcionalidades-a-profundidad) · [Sincronización Drive](#8-copias-de-seguridad-y-sincronización-con-google-drive) · [Privacidad](#privacidad-y-arquitectura) · [Compilar](#compilar-desde-el-código-fuente)

</div>

---

**Cuaderno del docente** es una aplicación diseñada para el trabajo diario en el aula y en el laboratorio. Permite gestionar notas ponderadas, asistencia, convivencia escolar, distribución interactiva de puestos y grupos, horario, planeación e informes en PDF **sin depender de internet**, **sin registros**, **sin anuncios** y **sin servidores externos**: todos los datos viven en tu dispositivo y, si lo deseas, se sincronizan directamente con tu propio Google Drive.

---

## 📸 Capturas de pantalla

<table>
  <tr>
    <td align="center" width="25%">
      <img src="fastlane/metadata/android/es-ES/images/phoneScreenshots/1.jpg" alt="Inicio y accesos rápidos" width="190" /><br />
      <sub><b>Inicio y curso activo</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="fastlane/metadata/android/es-ES/images/phoneScreenshots/2.jpg" alt="Horario docente y recordatorios" width="190" /><br />
      <sub><b>Horario y recordatorios</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="fastlane/metadata/android/es-ES/images/phoneScreenshots/3.jpg" alt="Control de asistencia y uniforme" width="190" /><br />
      <sub><b>Asistencia y uniforme</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="fastlane/metadata/android/es-ES/images/phoneScreenshots/4.jpg" alt="Estudiantes, cursos y avisos" width="190" /><br />
      <sub><b>Estudiantes y cursos</b></sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="25%">
      <img src="fastlane/metadata/android/es-ES/images/phoneScreenshots/5.jpg" alt="Informes y avisos a acudientes" width="190" /><br />
      <sub><b>Informes a acudientes</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="fastlane/metadata/android/es-ES/images/phoneScreenshots/6.jpg" alt="Copias de seguridad automáticas" width="190" /><br />
      <sub><b>Copias de seguridad</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="fastlane/metadata/android/es-ES/images/phoneScreenshots/7.jpg" alt="Temas de apariencia y Papel sepia" width="190" /><br />
      <sub><b>Temas especiales</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="fastlane/metadata/android/es-ES/images/phoneScreenshots/8.jpg" alt="Modo oscuro y colores de acento" width="190" /><br />
      <sub><b>Modo oscuro y acentos</b></sub>
    </td>
  </tr>
</table>

---

## ⬇️ Descarga e instalación

Descarga la última versión oficial desde **[GitHub Releases](https://github.com/fleond/cuadernodocente/releases/latest)**:

| Sistema | Archivo | Notas de instalación |
|---|---|---|
| **Android (ARM64)** | `Cuaderno-del-docente-*-arm64.apk` | Recomendado para celulares modernos (~11 MB, firmado). No requiere Google Play Services. |
| **Android (Universal)** | `Cuaderno-del-docente-*.apk` | Compatible con cualquier arquitectura Android (~24 MB, firmado). |
| **Windows (Instalador)** | `Cuaderno-del-docente-*-windows-x64-Setup.exe` | Instalador nativo (~11 MB) sin permisos de administrador. Si aparece SmartScreen: *Más información → Ejecutar de todas formas*. |
| **Windows (Portable)** | `Cuaderno-del-docente-*-windows-x64-portable.zip` | Extrae y abre `cuaderno_docente_flutter.exe` sin instalar. |
| **Linux** | `Cuaderno-del-docente-*-linux-x64.tar.gz` | Paquete nativo (~10,5 MB) con `.desktop`, ícono y script `instalar-acceso-directo.sh`. |
| **Integridad** | `SHA256SUMS.txt` | Sumas SHA-256 de todos los instaladores publicados. |

> **Migración desde v1.x (Web/Capacitor) a v2.0 (Flutter):** antes de instalar v2.0 encima de v1.x, exporta una copia en *Más → Copias de seguridad* o sincroniza con Google Drive. En v2.0 restaura el archivo desde *Más → Copias de seguridad → Importar archivo .json* o conecta Drive con tu código `CD-SYNC:` — los datos son 100 % compatibles. En futuras actualizaciones de v2.x los datos se conservan automáticamente.

---

## ✨ Funcionalidades a profundidad

### 📝 1. Notas, categorías ponderadas y nivelaciones
- **Categorías con porcentajes personalizables** por curso (por ejemplo: Tareas, Talleres, Laboratorio, Quices, Evaluación), con opción para copiar la estructura de categorías entre cursos.
- **Periodos flexibles (1 a 6 periodos)** por año lectivo con fechas de inicio configurables y cálculo automático de definitiva ponderada y promedio del grupo.
- **Captura rápida secuencial** (avanza de estudiante en estudiante con `Enter`) y botón **Misma nota** para calificar al grupo completo en un paso (omitiendo opcionalmente ya calificados, no presentes y siempre eximidos).
- **Control inteligente de ausencias y entregas:**
  - Marca *No entregó* (genera aviso opcional para acudientes).
  - Detecta automáticamente estudiantes ausentes o en evasión en la fecha de la actividad; mientras no se justifiquen, cuentan con la nota mínima configurable (ej. `1,0*`).
  - **Exenciones y justificaciones** (incapacidad médica, ausencia justificada, ingreso tardío al colegio u otro motivo): se excluyen del promedio (`EX`) y se aplican automáticamente si se justifica la inasistencia o si la fecha de ingreso del estudiante es posterior a la actividad.
- **Nivelaciones, validaciones y recuperaciones:** registra la nota nueva eligiendo la regla institucional (*reemplaza*, *promedia* o *tope en nota mínima aprobatoria*) conservando siempre la nota original en el historial.
- **Planilla completa** lista para copiar y pegar directamente en Excel o Google Sheets.

### ✅ 2. Asistencia y cumplimiento del uniforme
- Registro diario de **Presente (`P`)**, **Ausente (`A`)**, **Retardo (`R`)**, **Evasión de clase (`E`)**, **Justificación con motivo** e **incumplimiento de uniforme** con observación.
- Botón **Todos presentes** para agilizar el llamado a lista, contadores en vivo y vistas de **Día**, **Resumen del periodo** y **Matriz por fecha** (exportable a Excel/Sheets).
- **Avisos automáticos configurables:** al registrar retardo, falta, evasión o incumplimiento de uniforme, la app deja listo el mensaje personalizado para enviarlo al acudiente en un toque.

### 📋 3. Observador de convivencia
- Registro de **Anotaciones positivas** (participación, compañerismo, liderazgo, progreso, responsabilidad), **Llamados de atención** (indisciplina, celular, respeto, normas, materiales) y **Seguimientos / compromisos** (acuerdos pedagógicos, citaciones, remisión a orientación).
- **Registro rápido de 1 toque** para situaciones frecuentes y formulario completo para aplicar una misma anotación a **uno o varios estudiantes a la vez**, con campo de compromiso pedagógico y seguimiento de si el acudiente ya fue informado.
- **Exportación e integración:**
  - Se incluye automáticamente en el **Informe PDF integral del estudiante**.
  - Genera la **Hoja del Observador en PDF** (por estudiante o por grupo) con **3 líneas de firma** (docente, estudiante y acudiente).
  - Envío directo de la observación al acudiente por WhatsApp, SMS o correo, y copia TSV para hojas de cálculo.

### 🪑 4. Plano interactivo del aula y laboratorios
Una sola vista visual —compatible con **Salón de clases** (filas y columnas configurables) y **múltiples Laboratorios** (mesas con número individual de sillas)— con **4 modos de trabajo en clase**:

- **Mover:** intercambio táctil de puestos, orden `A–Z`, `Mezclar`, `Preferenciales al frente`, **Vista docente (invertida)** (espejo desde la perspectiva del tablero hacia el grupo) y **PDF imprimible del plano** en formato horizontal A4.
- **Asistencia en el plano:** toma asistencia tocando cada puesto en modo *Ciclar P · A · R · E* o *Rápido P / A*, con contadores en vivo y *Todos P*.
- **Participación y nota rápida:** visualiza sobre cada puesto la nota actual en *Participación de hoy* o en cualquier actividad del periodo; al tocar a un estudiante se abre una hoja rápida para calificar en 1 toque, actualizar asistencia/uniforme o registrar una anotación rápida en el Observador.
- **Grupos y equipos de trabajo:**
  - Generador por **tamaño máximo**, **número de equipos** o **mesas del laboratorio**.
  - 3 estrategias: **Aleatorios**, **Equilibrados por promedio** (reparto en serpentina según definitiva del periodo) y **Por puestos actuales**, con filtro **Solo presentes hoy**.
  - Intercambio y reubicación manual de integrantes, botón **Aplicar al plano** (sienta juntos a los miembros de cada equipo o asigna un equipo por mesa), **Nota por equipo** (califica a todo un equipo a la vez omitiendo eximidos y opcionalmente ausentes), **PDF de equipos** y copia TSV.

### 👥 5. Estudiantes, cursos y Ruleta de participación
- Ficha completa con documento, fecha de ingreso, marca de **ubicación preferencial**, estado activo/inactivo (retirado) y datos de contacto del acudiente (nombre, parentesco, celular/WhatsApp y correo).
- **Importación masiva** pegando listados desde Excel/CSV (`Nombre; Acudiente; Celular; Correo`), búsqueda instantánea, **orden por nombre o por apellido** configurable y acciones en lote (cambiar de curso, reactivar, marcar inactivos o eliminar).
- **Ruleta aleatoria:** sortea estudiantes (por defecto solo presentes hoy y sin repetir hasta terminar la ronda) y permite asignar la nota de participación o de la actividad en curso desde la misma pantalla.

### 🗓️ 6. Horario docente y Planeación de clases
- **Horario semanal:** registra clases por día, hora, curso, asignatura y aula (impide cruces de horario), calcula la **carga académica semanal**, selecciona automáticamente el grupo de la clase en curso al abrir la app y envía **recordatorios locales** antes de cada clase.
- **Planeación por grupo:** vistas de **Lista**, **Semana** (integrada con tus clases) y **Mes**; soporta crear actividades para **varios grupos a la vez**, marcar entregas realizadas y vincular una planeación directamente como **actividad calificable en Notas**.
- Exporta la planeación semanal o mensual a **PDF horizontal**, **CSV** o texto tabulado, y crea o actualiza documentos en **Google Docs** si conectaste tu Drive.

### 📄 7. Informes PDF locales y comunicación con acudientes
- **Generador PDF 100 % local y sin internet** (sin dependencias externas):
  - **Informe integral del estudiante** (por periodo o anual): resumen visual, desglose de notas por categoría y recuperaciones, récord de asistencia, faltas de uniforme, anotaciones del observador y observación general del docente.
  - **Hoja del Observador** con espacios de firma.
  - **Plano del aula / laboratorio** y **listado de equipos de trabajo**.
  - **Planeación semanal o mensual**.
- **Plantillas editables** con variables automáticas (`[Estudiante]`, `[Acudiente]`, `[Nota]`, `[Faltas]`, `[Observacion]`, etc.) y filtros automáticos de destinatarios sugeridos (inasistencias por encima del umbral, bajo rendimiento, uniforme, felicitaciones) listos para enviar por **WhatsApp**, **SMS** o **correo**.

### 🔄 8. Copias de seguridad y sincronización con Google Drive
- **Almacenamiento local en IndexedDB** (alta capacidad, con migración transparente desde versiones anteriores) y **copias automáticas** configurables (*al cerrar*, *diaria* o *semanal*) más exportación/restauración en JSON y recordatorio semanal en Android.
- **Sincronización opcional con tu propio Google Drive** (sin servidores intermedios ni Google Play Services):
  - Autenticación **OAuth 2.0 + PKCE** en el navegador (loopback local en Windows, Linux y Android), manteniendo *Device Flow* como alternativa.
  - Sincronización bidireccional en segundo plano (tras editar, al abrir, al salir o periódica) con **reloj lógico híbrido (HLC)** para proteger contra desfases de reloj, control optimista de concurrencia, deduplicación automática y registro visible de conflictos resueltos.
  - **Código de transferencia `CD-SYNC:`** para configurar tu segundo dispositivo en segundos sin volver a escribir credenciales.
  - Sincroniza todos los años lectivos, cursos, estudiantes, categorías, notas, asistencia, nivelaciones, horario, planeación, observador, plano, grupos, plantillas y ajustes.

### 🏫 9. Años lectivos, multiusuario, búsqueda global y apariencia
- **Años lectivos separados:** crea nuevos años copiando cursos, categorías, horario y (opcionalmente) estudiantes sin arrastrar notas ni asistencia anteriores.
- **Varios usuarios en un mismo dispositivo:** perfiles independientes con **PIN opcional** y archivo de Drive propio para cada docente.
- **Búsqueda global instantánea:** encuentra estudiantes (por nombre, documento o acudiente), actividades, planeación y anotaciones del observador desde la lupa de la barra superior.
- **Apariencia personalizable:** nuevos estilos **Moderno** (tarjeta *hero* con degradado y gráficas nativas de analítica) y **Cuaderno Tinta** (editorial minimalista en blanco y negro), junto a 8 temas clásicos y especiales (*Papel sepia*, *Claro*, *Oscuro*, *Alto contraste*, *Matrix*, *Blade Runner*, *Terminal ámbar* y *Synthwave*), 8 colores de acento y ajuste de tamaño de texto.

---

## 🔒 Privacidad y arquitectura

- **Privacidad total:** sin cuentas obligatorias, sin anuncios, sin analíticas, sin rastreadores y sin servicios propietarios de Google Play. Lee la política completa en [PRIVACIDAD.md](PRIVACIDAD.md).
- **Arquitectura nativa en Flutter (`flutter_app/`):** código Dart modular con Material 3 y gráficas nativas (`CustomPainter`), compilado a código nativo para Android, Windows y Linux (reduciendo el peso en escritorio de ~80–107 MB en Electron a ~10–12 MB). La edición anterior v1.x (`www/` y `desktop/`) permanece como referencia histórica.
- **Transparencia en compilaciones:** los instaladores oficiales se construyen de forma pública y verificable mediante [GitHub Actions](.github/workflows/publicar.yml), con pruebas automatizadas (`flutter test` y `tests/test-fastlane.js`) y `SHA256SUMS.txt`.

---

## 🛠️ Compilar desde el código fuente

**Requisitos:** Flutter (canal `stable`), Java 17 (Temurin/OpenJDK), Python 3, Node.js 20 (para validar Fastlane) y Android SDK (`ANDROID_HOME`) para Android.

```bash
git clone https://github.com/fleond/cuadernodocente.git
cd cuadernodocente
node tests/test-fastlane.js
cd flutter_app
flutter pub get
flutter analyze --no-fatal-infos
flutter test
```

### Android (APK)
```bash
cd flutter_app
flutter create --project-name cuaderno_docente_flutter --org io.github.fleond --platforms=android .
rm -f test/widget_test.dart
flutter pub get
dart run flutter_launcher_icons -f ../scripts/icons_android.yaml
python3 ../scripts/patch_flutter_android.py 2.0.0 --app-dir . --production
flutter build apk --release --split-per-abi
flutter build apk --release
```

### Escritorio (Windows / Linux)
```bash
cd flutter_app
# En Linux (requiere libgtk-3-dev, clang, cmake, ninja-build):
flutter create --project-name cuaderno_docente_flutter --org io.github.fleond --platforms=linux .
flutter build linux --release

# En Windows (requiere Visual Studio C++ workload):
flutter create --project-name cuaderno_docente_flutter --org io.github.fleond --platforms=windows .
dart run flutter_launcher_icons -f ../scripts/icons_windows.yaml
flutter build windows --release
```

---

## 📚 Documentación adicional

- [Política de privacidad](PRIVACIDAD.md)
- [Guía técnica del proyecto y arquitectura](LEEME.md)
- [Guía para publicar nuevas versiones](GUIA-PUBLICAR.md)
- [Metadatos y publicación en IzzyOnDroid / F-Droid](IZZYONDROID.md)

---

## 📄 Licencia

Distribuido bajo la licencia **GNU General Public License v3.0 (GPL-3.0)** — consulta el archivo [LICENSE](LICENSE) para más detalles.

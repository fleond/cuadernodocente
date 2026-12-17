# Cuaderno del docente: proyecto (Android, Windows y Linux)

Una sola app web (`www/`) empaquetada para tres sistemas: Android con Capacitor y Windows/Linux con Electron. Todo se compila gratis en GitHub; no necesitas instalar nada en tu computador.

- **Publicar una versión oficial:** sigue `GUIA-PUBLICAR.md`.
- **Privacidad:** `PRIVACIDAD.md`. **Licencia:** GPL-3.0 (`LICENSE`).

## Flujos de GitHub Actions

| Flujo | Cuándo corre | Para qué |
|---|---|---|
| `publicar.yml` | Al subir una etiqueta `v*` (ej. `v1.0.0`) | Compila el APK **firmado**, el instalador de Windows y el AppImage, y los publica en **Releases** con sumas de verificación. |
| `build-apk.yml` | A mano (Actions → Run workflow) | APK de prueba (depuración). No es para distribuir. |
| `build-escritorio.yml` | A mano | Instaladores de prueba de Windows y Linux. |

## Datos y copias

La app guarda los datos en el propio dispositivo. Usa **Más > Copias de seguridad** o la sincronización con Google Drive para respaldarlos y llevarlos entre dispositivos. Actualizar la app (misma firma e identificador) conserva los datos.

## Sincronización con Google Drive

En **Más > Sincronización** conectas tu cuenta de Google con un código (sin Play Services). Necesitas crear una vez un «ID de cliente OAuth» de tipo *Televisores y dispositivos de entrada limitada* en https://console.cloud.google.com (la guía paso a paso está dentro de la app). Usa los mismos ID y secreto en todos tus dispositivos. Los datos viajan en un archivo de tu propio Drive.

## Varios usuarios en el mismo dispositivo

**Más > Usuarios:** cada docente tiene su propio perfil, con sus cursos, estudiantes, notas, asistencia, horario, planeación, copias de seguridad y su propia cuenta de Google Drive (archivo de sincronización aparte). Los datos de un usuario nunca se mezclan con los de otro. Los datos que ya tenías quedan en el «Usuario principal».

- Cada perfil puede tener un **PIN** de 4 a 8 números (evita entrar por descuido; no cifra los datos).
- Con dos o más usuarios, al abrir la app pregunta quién la usa (se puede desactivar). Un chip con las iniciales en el encabezado permite cambiar de usuario en cualquier momento.
- Los recordatorios de clase del celular son los del usuario que está en uso.
- Eliminar un usuario borra sus datos de este dispositivo; si usa Drive, sus datos siguen allí.

## Horario docente y planeación

- **Más > Horario docente:** registras tus clases por día y hora (varios días a la vez), con curso, asignatura y aula. Ves la carga académica semanal, el aviso de la clase en curso y, al tocar una clase, entras directo a **Pasar lista**, **Ver notas** o la **Planeación** de ese grupo. No permite dos clases que se crucen. Al abrir la app durante una clase se selecciona sola el grupo (se puede apagar).
- **Recordatorios de clase:** en el celular son notificaciones programadas (funcionan con la app cerrada; la primera vez Android pide permiso). En Windows y Linux, y en la web, avisan mientras la app está abierta.
- **Más > Planeación:** actividades pendientes y por desarrollar por grupo, con fecha, tipo (clase, actividad, evaluación, tarea), descripción y enlace. Se agrupan en atrasadas, hoy, próximas y sin fecha, y se marcan como hechas.
- **Con Google Drive:** el horario y la planeación viajan con la sincronización (necesitas haberla conectado en Más > Sincronización). Además, en cada actividad puedes **Crear documento en Drive** (un Google Docs con la plantilla de la clase, cuyo enlace queda guardado) y en la lista **Copia en Drive** crea o actualiza un Google Docs con toda la planeación.
- El horario es por año lectivo; al crear un año nuevo copiando los cursos, también se copia el horario.

## Planeación: varios grupos, notas y calendario

- **Varios grupos:** al crear una actividad marca todos los grupos que quieras; se crea una actividad por grupo (cada una con su propia fecha, estado de “hecha” y nota). Al editar una, puedes aplicar título, descripción, tipo y enlace a las demás del mismo lote.
- **¿Será una nota?** Si lo activas, eliges la categoría de cada grupo y la actividad aparece en **Notas** (en el periodo que corresponde a la fecha). Si luego la desmarcas o borras la planeación, la actividad y sus calificaciones se conservan en Notas.
- **Vistas:** Lista, Semana (lunes a domingo, con tus clases del horario) y Mes. Toca un día del mes para ver o agregar actividades.
- **Exportar:** de la semana o del mes que estás viendo, en PDF horizontal, CSV para Excel o copiando la tabla. Respeta el filtro de grupo.

## Notas: misma nota para todos y estudiantes no presentes

- **Misma nota para todos:** en Notas, con una actividad abierta, el botón “Misma nota” pone la misma calificación al grupo. Por defecto solo llena a quienes no tienen nota y omite a los no presentes; puedes cambiarlo y la app avisa cuántas notas reemplazaría.
- **Estudiantes no presentes:** al crear o editar una actividad aparece la lista del grupo con quienes tienen falta o evasión en la lista de asistencia de esa fecha ya marcados; puedes marcar o quitar a mano. **Mientras no se justifique, la nota de un no presente cuenta como 1,0** (o la que fijes en Ajustes › “Nota por ausencia sin justificar”). Si después se le pone una nota real, cuenta esa.
- **Justificar o eximir:** en cada estudiante, “Justificar / eximir” permite elegir incapacidad médica, ausencia justificada, ingresó después del registro u otro motivo. La nota de esa actividad deja de contar en el promedio. Si justificas la falta en la lista de asistencia, la exención se aplica sola. Si el estudiante tiene “Fecha de ingreso” (en su ficha), las actividades anteriores quedan eximidas automáticamente. Una exención manual omite incluso una nota ya escrita (la nota no se borra).
- **Se marca en las listas:** `1,0*` = cuenta la nota por ausencia, `EX` = eximido. También aparece en la planilla, la captura rápida y el informe PDF. “Misma nota” siempre omite a los eximidos.
- **Si falla el menú de compartir en Android:** la app prueba compartir, luego guarda el archivo en Documentos/CuadernoDocente, y si tampoco puede, muestra el detalle técnico del error.

## Años lectivos

En **Más > Años lectivos** (o tocando el año en el encabezado) eliges el año con el que trabajas. Cada año guarda por separado sus cursos, estudiantes, notas, asistencia, nivelaciones y distribución del aula. Al crear un año nuevo puedes copiar los cursos, las categorías con sus porcentajes y, si quieres, los estudiantes (sin notas ni asistencia). Los datos que ya tenías quedan en el año de sus fechas más recientes. Las copias de seguridad y la sincronización con Drive incluyen todos los años.

Si ya usas la sincronización en dos dispositivos: sincroniza en ambos antes de actualizar la app, y luego actualiza los dos.

## Orden de listas y ruleta

- En Estudiantes, Notas y Asistencia puedes ordenar la lista **por nombre o por apellido**. En **Más > Ajustes > Listados de estudiantes** indicas cómo escribes los nombres (nombres y luego apellidos, o al revés) y si tienen uno o dos apellidos. Si algún estudiante no se ordena bien, escribe sus apellidos en el campo opcional «Apellidos» de su ficha.
- **Ruleta** (botón en Estudiantes y en Inicio): elige un estudiante al azar (por defecto solo presentes hoy y sin repetir hasta terminar la ronda) y desde la misma pantalla guardas su nota en la **actividad en curso** o como **Participación**.


## Versión para Windows y Linux

La carpeta `desktop/` envuelve la misma app con Electron. El flujo de publicación copia `www/` a `desktop/app/` y compila:

- **Windows**: artefacto `cuaderno-docente-windows` (instalador `.exe`; no necesita permisos de administrador).
- **Linux**: artefacto `cuaderno-docente-linux` (`.AppImage`). Dale permiso de ejecución (clic derecho → Propiedades → Permitir ejecutar, o `chmod +x`) y ábrelo con doble clic.

Los instaladores oficiales salen en Releases.

**Sincronizar con el celular:** en Más → Sincronización escribe el mismo ID y secreto de cliente de Google y autoriza con el código. Ambas versiones usan el mismo archivo de Drive.

Notas:
- Windows mostrará "Windows protegió su PC" porque el instalador no tiene certificado de pago: Más información → Ejecutar de todas formas.
- Los datos quedan en el perfil de usuario del equipo; instalar una versión nueva encima no los borra.
- Los recordatorios de copia semanal solo existen en el celular; en el escritorio usa la sincronización o Más → Copias de seguridad.
- Cuando cambies `www/index.html` (nueva versión de la app), súbelo y se regeneran el APK y los instaladores de escritorio.

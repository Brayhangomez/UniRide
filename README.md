# UniRide

> **Transporte compartido entre estudiantes**
> Unidades Tecnológicas de Santander (UTS) — Tecnología en Desarrollo de Sistemas Informáticos

UniRide es una aplicación móvil Android que conecta a estudiantes de las UTS que
ofrecen y buscan viajes compartidos hacia y desde la universidad. La interfaz sigue
el wireframe **"Prototipo móvil UniRide Wireframe Editable.pdf"** y los datos se
guardan en **Firebase** y se actualizan **en tiempo real** entre celulares.

---

## Funcionalidades

| Módulo | Qué hace |
|---|---|
| Registro e inicio de sesión | Firebase Authentication. **Solo correos `@uts.edu.co`**, enlace de verificación al correo institucional, recuperación de contraseña y sesión que se conserva al cerrar la app. El conductor registra su **vehículo y placa**. |
| Google Maps | Origen y destino tocando el mapa o con lugares frecuentes, **ubicación actual (GPS)**, punto de recogida del pasajero, ruta dibujada con distancia y tiempo, y mapa con todos los viajes disponibles. |
| Tiempo real | Cloud Firestore con *streams*: lo que publica un conductor aparece al instante a los pasajeros; cupos, solicitudes y estados se actualizan solos. El conductor **inicia el viaje** y los pasajeros lo **siguen en el mapa en vivo**. Búsqueda **"Cerca de mí"** (viajes que salen a menos de 5 km). |
| Base de datos | Colecciones `usuarios`, `viajes`, `solicitudes` y `calificaciones` (ver `firestore.rules`). Transacciones para no sobrevender cupos. |
| Reglas de negocio | Precio `$3.000`, filtro por hora, viajes pasados o llenos ocultos, botón sin cupos deshabilitado, no se borra una ruta con pasajeros, estado "cancelada", calificación al conductor e historial. |

Las rutas se calculan con el servicio público OSRM (gratis, sin clave).

---

## Cuentas de demostración

Todas usan la contraseña **`Uniride2026`** y ya tienen viajes, solicitudes y calificaciones.

| Rol | Correos (`@uts.edu.co`) |
|---|---|
| Conductor | `carlos.mendez`, `laura.rincon`, `andres.pabon` |
| Pasajero | `maria.ortiz`, `santiago.rojas`, `valentina.diaz`, `juan.suarez` |

---

## Equipo

**Equipo:** Brayhan David Gómez Navarro, Yehiner Julian Lobo Guerrero, Juan José Navarro y Johan Javier Jiménez Alfonso. **Docente:** Manny Len Villa.

---

## Configuración (una sola vez)

1. **Firebase**: proyecto `uniride-f3e49` con *Authentication → Correo/contraseña*
   activado y *Cloud Firestore* creado. Los datos de conexión están en
   `lib/firebase_config.dart`. Publica las reglas de `firestore.rules` en
   *Firestore → Reglas* (el "modo de prueba" vence a los 30 días).
2. **Google Maps**: habilita *Maps SDK for Android* en Google Cloud, copia
   `android/local.properties.example` como `android/local.properties` y pega tu clave
   en `MAPS_API_KEY` (o define la variable de entorno `GOOGLE_MAPS_API_KEY`). Ese
   archivo no se sube al repositorio. Sin la clave el mapa se ve gris.

---

## Ejecutar en el teléfono

Conecta el teléfono por USB con **Depuración USB** activada y, desde la carpeta del
proyecto, en PowerShell:

```powershell
$env:GOOGLE_MAPS_API_KEY = "TU_CLAVE_DE_GOOGLE_MAPS"
flutter pub get
flutter run
```

Para generar el APK e instalarlo copiándolo al teléfono:

```powershell
flutter build apk --release
# El APK queda en build\app\outputs\flutter-apk\app-release.apk
```

---

## Pantallas

| Pantalla | Contenido |
|---|---|
| **Login** | Logo, "Transporte compartido entre estudiantes", CORREO INSTITUCIONAL, CONTRASEÑA, INICIAR SESIÓN, ¿Olvidaste tu contraseña?, REGISTRARSE |
| **Registro** | Paso 1: rol PASAJERO / CONDUCTOR. Paso 2: datos de la cuenta y, si es conductor, vehículo y placa |
| **Inicio** | Saludo, modo activo, indicadores y viajes recientes o rutas publicadas |
| **Buscar viajes** | ¿Desde dónde? / ¿A dónde?, fecha, rango de hora, Cerca de mí, Ver en mapa, viajes disponibles |
| **Detalle del viaje** | Conductor, calificación, verificado, salida, vehículo y placa, punto de recogida, SOLICITAR CUPO |
| **Ruta en el mapa** | Origen, destino, recorrido, distancia, duración y conductor en vivo |
| **Mis viajes** | Solicitudes del pasajero (cancelar, seguir, calificar) o solicitudes recibidas por el conductor (confirmar, rechazar) |
| **Perfil** | Datos del usuario, vehículo, verificación del correo, estadísticas, CERRAR SESIÓN |
| **Publicar ruta** | Formulario del conductor con origen y destino en el mapa, horario, cupos, precio y punto de recogida |

Barra inferior: **Inicio | Buscar | Mis viajes | Perfil**

---

## Identidad visual

| Color | Uso | Hex |
|---|---|---|
| Azul | Fondos principales, cabeceras | `#2B70E4` |
| Azul marino | Bloque hero, títulos, logo | `#06327D` |
| Amarillo mostaza | Botones, barra inferior, carro del logo | `#FFD034` |
| Verde | Acento de conductor, verificado | `#209D5C` |
| Verde oscuro | Iconografía sobre amarillo | `#2B524A` |
| Blanco | Tarjetas y fondos | `#FFFFFF` |

Todos están centralizados en `lib/theme/app_theme.dart` (clase `UniColors`). El
ícono de la app y la pantalla de arranque usan el mismo logo: cuadro azul marino
con el carro amarillo.

---

## Estructura del proyecto

```
lib/
├── main.dart                     # Punto de entrada, tema y revisión de sesión
├── firebase_config.dart          # Datos de conexión a Firebase
├── models/models.dart            # Usuario, Vehículo, Viaje, Solicitud, Rol, Fechas
├── data/database_helper.dart     # Firebase Auth + Cloud Firestore (tiempo real)
├── services/ubicacion_service.dart  # GPS, rutas (OSRM) y polilíneas
├── theme/app_theme.dart          # UniColors + UniTheme
├── widgets/uniride_widgets.dart  # Botón, tarjeta de viaje, encabezado, barra, etc.
└── pages/
    ├── login_page.dart           # Inicio de sesión
    ├── registro_page.dart        # Registro en dos pasos
    ├── home_shell.dart           # Contenedor con barra inferior
    ├── inicio_page.dart          # Pantalla principal
    ├── buscar_viajes_page.dart   # Búsqueda y mapa de viajes
    ├── detalle_viaje_page.dart   # Detalle y solicitud de cupo
    ├── ruta_mapa_page.dart       # Ruta y seguimiento en vivo
    ├── selector_ubicacion_page.dart  # Elegir un punto en el mapa
    ├── mis_viajes_page.dart      # Solicitudes, rutas e historial
    ├── perfil_page.dart          # Perfil y cierre de sesión
    └── publicar_ruta_page.dart   # Publicar ruta (conductor)
test/
├── widget_test.dart              # La pantalla de acceso se dibuja completa
└── reglas_test.dart              # Reglas de negocio (correo, precio, fechas, cupos, mapas)
```

---

## Pruebas

```powershell
flutter analyze
flutter test
```

---

## Equipo

- Brayhan David Gómez Navarro
- Yehiner Julian Lobo Guerrero
- Juan José Navarro
- Johan Javier Jiménez Alfonso

**Docente:** Manny Len Villa — UTS, Bucaramanga 2026

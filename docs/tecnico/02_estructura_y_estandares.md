# 02 · Estructura del código y estándares

## Monorepo

```
abba-app/
├── apps/
│   ├── cliente/                  # Flutter: web, android, ios
│   │   └── lib/
│   │       ├── main.dart
│   │       ├── app/              # router, tema, arranque
│   │       └── features/
│   │           ├── carta/        # inicio, categorías, detalle, buscador
│   │           ├── carrito/
│   │           ├── checkout/     # pago
│   │           ├── pedido/       # seguimiento en vivo
│   │           └── cuenta/       # login opcional, historial, "pide de nuevo"
│   └── panel/                    # Flutter: web, windows, macos
│       └── lib/features/
│           ├── barra/            # cola de pedidos en vivo
│           ├── carta_admin/
│           ├── mesas/
│           ├── reportes/
│           ├── ajustes/          # horario, conexión con pasarela
│           └── plataforma/       # comisiones (solo rol plataforma)
├── packages/
│   ├── core/                     # modelos (freezed), repositorios, cliente Supabase, errores
│   └── ui/                       # tema Abba, componentes compartidos
├── supabase/
│   ├── config.toml
│   ├── migrations/               # 0001_esquema.sql, 0002_rls.sql, ...
│   ├── seed.sql                  # carta de Abba
│   ├── tests/                    # pruebas SQL (pgTAP) de RLS
│   └── functions/
│       ├── _shared/              # cors, auth, errores, pasarelas/
│       ├── crear-pedido/
│       ├── crear-pago/
│       ├── webhook-mp/
│       ├── webhook-culqi/
│       ├── mp-conectar/
│       ├── r2-firmar-subida/
│       ├── notificar/
│       └── liquidacion-mensual/
├── docs/                         # esta documentación
├── pubspec.yaml                  # workspace de Dart (une apps y packages)
└── .github/workflows/
```

Arquitectura por **features**: cada carpeta tiene `data/` (repositorios), `domain/` (modelos y reglas) y `presentation/` (pantallas, widgets, providers).

## Paquetes principales

| Uso | Paquete |
|---|---|
| Backend | `supabase_flutter` |
| Estado | `flutter_riverpod` + `riverpod_generator` |
| Navegación | `go_router` |
| Modelos | `freezed`, `json_serializable` |
| Imágenes | `cached_network_image` |
| Push | `firebase_core`, `firebase_messaging` |
| Errores | `sentry_flutter`, `firebase_crashlytics` |
| Pagos | SDK JS de MP / Culqi (`dart:js_interop`) en web; `webview_flutter` en móvil |
| Fotos (panel) | `image_picker`, `image` (compresión a WebP) |
| Sonido (barra) | `audioplayers` |
| Monorepo | pub workspaces de Dart (nativo, sin herramientas extra) |
| Pruebas | `flutter_test`, `mocktail`, `integration_test`, `patrol` (opcional) |
| Lint | `very_good_analysis` |

## Estándares

### Código
- `dart format` y `very_good_analysis` sin advertencias (CI falla si hay).
- Nada de `print`: usar logger con niveles.
- Montos de dinero **en céntimos (int)**, nunca `double`. `S/ 12.50` = `1250`.
- Fechas en UTC en la base; se muestran en `America/Lima`.
- Textos de interfaz en archivos `.arb` (`flutter_localizations`), aunque por ahora solo haya español.

### Git
- Rama principal `main` (protegida, siempre desplegable).
- Ramas: `feat/ABBA-12-carrito`, `fix/ABBA-40-doble-cobro`.
- Commits convencionales: `feat:`, `fix:`, `chore:`, `docs:`, `test:`.
- Todo entra por Pull Request con CI verde y una revisión.
- Versionado semántico: `1.0.0+1` (versión + número de build).

### Definition of Done (para cada historia)
- [ ] Cumple los criterios de aceptación.
- [ ] Pruebas unitarias / de widget de la lógica nueva.
- [ ] RLS revisada si toca tablas.
- [ ] Funciona en web móvil (Chrome Android y Safari iOS) y en el tamaño de pantalla del panel.
- [ ] Sin errores nuevos en Sentry en el ambiente dev.
- [ ] Revisado en PR y desplegado a dev.
- [ ] Documentación actualizada si cambia algo de esta carpeta.

### Gestión
- Tablero: GitHub Projects (columnas: Backlog → Sprint → En curso → Revisión → Hecho).
- Historias con ID `ABBA-<n>` (las de los archivos de sprint).
- Estimación en puntos (1, 2, 3, 5, 8). Capacidad de referencia: ~20 puntos por semana con 1 desarrollador.

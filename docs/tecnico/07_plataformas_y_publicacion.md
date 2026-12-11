# 07 · Plataformas y publicación

## ¿En qué funciona?

Flutter compila el **mismo código** para todas estas plataformas:

| Plataforma | App cliente | Panel Abba | Cómo se distribuye |
|---|---|---|---|
| **Web (cualquier celular o PC)** | ✅ principal | ✅ principal | `pide.<dominio>` / `panel.<dominio>` (Cloudflare Pages) |
| **Android** | ✅ | ✅ (tablet de barra, opcional) | Google Play |
| **iOS (iPhone)** | ✅ | — | App Store |
| **iPadOS** | ✅ (misma app iOS) | ✅ opcional | App Store |
| **macOS** | opcional | ✅ | Archivo `.dmg` firmado o Mac App Store |
| **Windows** | opcional | ✅ (PC de caja) | Instalador `.msix` / `.exe` |
| **Linux** | opcional | opcional | `.deb` / AppImage |

**Recomendación:**
- Cliente: **web** (para el QR) + **Android** + **iOS**.
- Panel: **web** (funciona en cualquier equipo); versión **Windows/macOS** solo si Abba quiere un ícono en el escritorio, sonido siempre activo o imprimir tickets directo a la impresora.

## Requisitos para publicar

### Google Play (Android)
- Cuenta de desarrollador (US$ 25, una vez). Recomendado: cuenta de **organización** con D-U-N-S si se publica a nombre de una empresa.
- Ficha: nombre, descripción, capturas, ícono 512 px, gráfico 1024×500.
- Formulario de seguridad de datos, política de privacidad (URL), clasificación de contenido.
- Las cuentas personales nuevas deben hacer una **prueba cerrada con testers** durante un tiempo antes de producción — planificarlo en el Sprint 3. Con cuenta de organización este requisito no aplica.
- Build: `flutter build appbundle --flavor prod` → AAB firmado.

### App Store (iOS / iPadOS / macOS)
- Apple Developer Program (US$ 99/año). A nombre de empresa requiere D-U-N-S.
- **Compilar requiere macOS + Xcode** → en nuestro caso, runner macOS en GitHub Actions o Codemagic (ver [05](05_infraestructura_y_devops.md)).
- Ficha: capturas para iPhone 6.7" y 6.5" (y iPad si aplica), descripción, palabras clave, URL de privacidad y soporte.
- Etiquetas de privacidad; **Sign in with Apple** si se ofrece Google; **eliminar cuenta** desde la app.
- Pago de pedidos con pasarela externa permitido (bienes físicos, guideline 3.1.3(e)).
- Revisión: 1–3 días normalmente; prever rechazos y reenvío → **subir a revisión al menos 7 días antes del lanzamiento**.

### Web / PWA
- Instalable desde el navegador ("Agregar a pantalla de inicio").
- Funciona sin tienda y se actualiza al instante con cada despliegue.

### Escritorio (panel)
- Windows: `flutter build windows` → paquete `.msix` (firmar con certificado de código para evitar avisos de Windows).
- macOS: `flutter build macos` → firmar y notarizar con la cuenta de Apple.

## Versionado y actualizaciones

- Versión semántica igual en todas las plataformas: `1.2.0+15`.
- Web: se actualiza sola en el siguiente ingreso.
- Móvil: tabla `config_app` con `version_minima`; si la app instalada es menor, se pide actualizar (para cambios incompatibles en pagos).
- Notas de versión en `CHANGELOG.md`.

## Activos de marca necesarios
- Ícono de app (1024 px, sin transparencia para iOS) — a partir del logo de Abba.
- Pantalla de inicio (splash) oliva con el logotipo.
- Capturas de tienda (se generan en el Sprint 3 con datos reales).
- Textos de tienda en español.

<div align="center">

<img src="assets/icon/scalex_icon_rounded.png" width="112" alt="ScaleX">

# ScaleX

**Composición corporal con criterio científico para básculas iComon de 8 electrodos.**
Sin cuenta, sin nube, sin publicidad: tus datos nunca salen del teléfono.

![Flutter](https://img.shields.io/badge/Flutter-3.44-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.12-0175C2?logo=dart&logoColor=white)
![Android](https://img.shields.io/badge/Android-BLE-3DDC84?logo=android&logoColor=white)
![Offline](https://img.shields.io/badge/100%25-offline-C6F34A)
![Tests](https://img.shields.io/badge/tests-26%20passing-C6F34A)

<br>

<img src="docs/screenshots/inicio.png" width="19%" alt="Inicio">
<img src="docs/screenshots/resultado.png" width="19%" alt="Resultado">
<img src="docs/screenshots/segmentos.png" width="19%" alt="Análisis por segmento">
<img src="docs/screenshots/tendencias.png" width="19%" alt="Tendencias">
<img src="docs/screenshots/comparar.png" width="19%" alt="Comparación">

</div>

---

## Por qué existe

La báscula iComon (MY_SCALE / FG2015B‑A) mide **10 impedancias segmentarias**: brazos, tronco y piernas, a 20 y 100 kHz. Es el mismo principio que usan equipos de 8 electrodos como los de consulta. La app oficial (Fitdays) aprovecha ese hardware, pero lo envuelve en una cuenta obligatoria, sincronización en la nube y métricas sin respaldo publicado, como un puntaje corporal opaco, un índice visceral sin validar o un peso objetivo genérico.

ScaleX habla directamente con la báscula por Bluetooth, usa el mismo algoritmo de composición que la báscula (verificado bit a bit) y reemplaza todo lo que no tiene evidencia por indicadores de la literatura científica, cada uno con su referencia.

## Qué cambia respecto a la app original

| | App original | ScaleX |
|---|---|---|
| **Cuenta y nube** | Registro obligatorio, datos en servidores externos | Nada: base de datos local (SQLite) en el teléfono |
| **% de grasa** | Rango «estándar» del fabricante | Rangos por sexo y edad de **Gallagher et al. 2000** (AJCN), derivados de IMC 18,5 / 25 / 30 |
| **IMC** | Se reporta solo | Clasificación **OMS**, descompuesta en **IMG + IMLG** (VanItallie 1990). Si el IMC alto se debe a la masa magra, se marca como «referencial» en vez de «sobrepeso» |
| **Índice de masa grasa** | No existe | Clasificación de **Kelly, Wilson & Heymsfield 2009** (NHANES, DXA) |
| **Índice de masa libre de grasa** | No existe | Comparado con la mediana de adultos jóvenes de **Schutz, Kyle & Pichard 2002** |
| **Masa muscular baja** | Rango propio | Umbral de ASMI de **EWGSOP2** (Cruz‑Jentoft 2019): < 7,0 kg/m² hombres, < 5,5 kg/m² mujeres |
| **Grasa visceral** | Índice 1–30 sin validación publicada | Área visceral en cm² con la ecuación de **Samouda 2013**, validada contra tomografía (usa cintura y muslo). El índice de la báscula se muestra como «referencial» |
| **Peso objetivo** | Supone IMC 22 con 15 % de grasa para todos | Conserva tu masa libre de grasa actual y calcula el peso con el que llegas al límite sano de Gallagher |
| **Gasto energético** | Solo metabolismo basal | Metabolismo basal × nivel de actividad física según **FAO/OMS/UNU 2004** |
| **Proteína** | — | 0,8 g/kg (RDA) en personas sedentarias, 1,4–2,0 g/kg (**ISSN 2017**) si entrenas |
| **Agua, proteína, minerales** | Sin distinguir lo medido de lo estimado | Se etiquetan **ESTIMADO**: el algoritmo los deriva como proporción fija de la masa libre de grasa |
| **Calidad de la medición** | — | Revisa el contacto de los 8 electrodos, detecta impedancias repetidas que la báscula reutiliza (y las excluye de las tendencias) y verifica que el peso sea coherente con tus mediciones recientes |
| **Cambios entre mediciones** | Diferencias sobre valores sin redondear | Diferencias calculadas sobre los mismos valores que ves en pantalla, y una línea de tendencia que suaviza el ruido de ±1 punto propio de la bioimpedancia |

> Cada constante de [`lib/core/algorithms/evidence.dart`](lib/core/algorithms/evidence.dart) cita su fuente en el código. Lo que no tiene fuente no está en la app.

## Funciones

- **Conexión directa por BLE**: protocolo propio de la báscula. Recibe peso en vivo, la medición estable y el historial que la báscula guarda sin conexión.
- **Composición completa**: grasa, músculo esquelético, masa magra, agua, proteína, minerales, metabolismo basal y análisis segmentario de músculo y grasa.
- **Evaluación con referencias**: cada indicador muestra su rango, su estado y la publicación de donde sale.
- **Tendencias**: peso, grasa, músculo y visceral en 7 días, 30 días, 90 días o 1 año, con tendencia suavizada y ritmo semanal.
- **Historial y comparación**: todas las mediciones agrupadas por mes; elige dos y compáralas lado a lado, por composición, índices y segmentos.
- **Informe para compartir**: hoja de resultados a color de 2480 × 3508 px (A4), con zoom antes de compartir.
- **Varios perfiles** en el mismo teléfono, con tema claro y oscuro.

<div align="center">
<img src="docs/screenshots/informe.png" width="70%" alt="Informe para compartir">
<br><sub>Informe para compartir (datos ficticios)</sub>
</div>

## Cómo funciona

```
Báscula iComon ──BLE──▶ protocol.dart ──▶ wla37.dart ──▶ evidence.dart ──▶ UI
 10 impedancias          tramas A2/A3/A4    algoritmo de    indicadores
 + peso                  handshake BA/B0    la báscula      con referencias
```

| Módulo | Qué hace |
|---|---|
| `lib/core/scale/` | Sesión BLE y decodificación de tramas: checksum, peso en 18 bits y 10 impedancias en 0,1 Ω |
| `lib/core/algorithms/wla37.dart` | Port a Dart del algoritmo de composición del fabricante, verificado contra la librería nativa con miles de casos sin diferencias |
| `lib/core/algorithms/evidence.dart` | Índices publicados: Gallagher, OMS, Kelly, Schutz, EWGSOP2, Samouda, FAO/OMS/UNU, ISSN |
| `lib/core/analysis.dart` | Une todo en un `BodyReport` por medición |
| `lib/data/` | Persistencia local con SQLite |
| `lib/ui/` | Pantallas, gráficos propios (`CustomPainter`) y el informe |

## Compilar

Requisitos: Flutter 3.44 o superior y un teléfono Android con Bluetooth LE.

```bash
git clone https://github.com/Frossic/ScaleX.git
cd ScaleX
flutter pub get
flutter test
flutter build apk --release
```

El APK queda en `build/app/outputs/flutter-apk/app-release.apk`.

## Pruebas

- **Protocolo**: decodificación de tramas con el formato real de la báscula, con valores ficticios y checksums válidos.
- **Algoritmo**: vectores de referencia generados con la librería nativa; el port debe reproducirlos exactamente.
- **Pantallas**: pruebas *golden* que renderizan cada pantalla con un perfil de demostración.

> Algunas pruebas *golden* muestran la fecha del día. Si fallan en otra fecha, regenéralas con `flutter test --update-goldens`.

## Limitaciones

- La bioimpedancia **estima** la composición corporal. Depende de la hidratación, la comida reciente y la postura; entre mediciones seguidas varía cerca de ±1 punto de grasa. Mira la tendencia de varias semanas, no una medición aislada.
- Los rangos de Gallagher y Kelly se derivaron con DXA en adultos de 20 a 79 años, y el error propio de la bioimpedancia se suma a esa clasificación.
- Probado con el modelo FG2015B‑A. Otras básculas iComon pueden usar otro protocolo.
- ScaleX no es un dispositivo médico ni reemplaza una evaluación profesional.

## Aviso legal

Proyecto personal e independiente, **sin relación con iComon ni Fitdays**. El protocolo y el algoritmo se obtuvieron por ingeniería inversa con fines de interoperabilidad con una báscula propia. Las marcas mencionadas pertenecen a sus dueños.

Los datos de `test/` y de las capturas son ficticios.

La conexión Bluetooth usa [`flutter_blue_plus`](https://pub.dev/packages/flutter_blue_plus), cuya licencia permite uso no comercial; el uso comercial requiere una licencia aparte.

# ScaleX

App Android (Flutter) para básculas de bioimpedancia iComon de 8 electrodos (modelo MY_SCALE / FG2015B-A, la que usa la app Fitdays). Funciona sin cuenta, sin nube y sin conexión a internet: las mediciones quedan solo en el teléfono.

## Qué hace

- Conexión directa por Bluetooth LE con la báscula: 10 impedancias segmentarias (brazos, tronco y piernas a 20 y 100 kHz).
- Composición corporal: grasa, músculo esquelético, agua, proteína, minerales, grasa visceral, metabolismo basal y análisis por segmento.
- Solo métricas con respaldo: los rangos de grasa siguen a Gallagher 2000, el IMC a la OMS, el ASMI a EWGSOP2 y el gasto energético a FAO/OMS/UNU.
- Tendencias, historial completo y comparación lado a lado entre dos mediciones.
- Informe a color en formato A4 (2480 × 3508 px) para compartir.
- Varios perfiles en el mismo teléfono, tema claro u oscuro según el sistema.

## Compilar

```bash
flutter pub get
flutter test
flutter build apk --release
```

## Aviso

Proyecto personal, sin relación con iComon ni Fitdays. El protocolo y el algoritmo de composición se obtuvieron por ingeniería inversa con fines de interoperabilidad con una báscula propia. Los resultados de una báscula de bioimpedancia son estimaciones y no reemplazan una evaluación médica.

Los datos de las pruebas (`test/`) son ficticios.

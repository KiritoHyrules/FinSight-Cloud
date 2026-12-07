# datasets

I1 · D1/F2. SQL PIT, ingesta registrada/manifiesto, controles de calidad y particiones cronológicas. Contrato G1 y reglas del PDF. Reutilizar 11_pit_v2.sql como referencia privada; no asumir suficiencia temporal. Pendiente implementación.

## D1: ruta crítica
Registrar tabla de factibilidad por instante/corte accesible/horizonte/madurez/n elegible por partición. Vincular la carga heredada con snapshot versionado, o materialización selectiva registrada si falta evidencia; controlar conteos, duplicados, nulos, cobertura y linaje. Alinear entidad/período/horizonte, verificar cardinalidad de joins y distinguir ausencia, cero y negativo. Etiquetas en objeto separado; scoring recibe solo features disponibles. No inventar ventanas ni usar fixtures para métricas reales. Mantener PC4 inmutable.

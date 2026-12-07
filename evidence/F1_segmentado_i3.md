# F1 segmentado · comprobación efectiva de I3

El 2026-12-07 a las 16:24:36 UTC, I3 ejecutó una comprobación de solo lectura
con `R_AUDITOR`, roles secundarios desactivados y `WH_PC4`. Se consultó
`V_AG_AHORRO_CORTE_ACL` en el esquema analítico de PC4 para C1/C2,
`period_1`, meses 11–12 y el segmento de control
`SIM_SEG_type_2_category_2`. El recálculo condicionó la población **antes**
de agregar el ahorro, por corte, período, mes, segmento y `AUTH_SEGMENT_ID`.

| Observación | C1 | C2 |
|---|---:|---:|
| Meses visibles para el segmento, de 2 esperados | 0 | 0 |
| Ámbitos autorizados del segmento, de 1 esperado | 0 | 0 |
| Pares elegibles en la ejecución ACL | 0 | 0 |

Resultado `BLOCKED`. Los KPI quedaron nulos. El diagnóstico posterior
encontró cero filas visibles en `V_AG_AHORRO_CORTE_ACL` antes de filtrar el
segmento y cero cortes C1/C2 en `V_PC4_KPI_CORTE_ACL`. La sesión pudo consultar
ambas vistas. El siguiente paso requiere que
I2 confirme qué identidad o relación efectiva debe habilitar el segmento para
el consumidor, y después conciliar K03/K04 con el oráculo, la pantalla y el
CSV en ese mismo ámbito. Se preserva el resultado histórico de F1 para
ámbito completo. La consulta e identidad son localizables por fecha y
etiqueta `FIN-F1-SEGMENTED-ACL-I3` en el historial restringido de Snowflake.

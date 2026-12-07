-- F1, solo lectura. Recalcula K03 y K04 desde el hecho de ahorro.
-- Adaptado del oráculo O1 de I2. Ejecutar con el rol y warehouse autorizados.
WITH ahorro_cliente_mes AS (
    SELECT TARGET_CUT_ID AS cut_id, PERIOD AS period, CLIENTE_ID, MONTH_NUMBER,
           SUM(INDICE_AHORRO) AS ahorro
    FROM PC4_G9_R20261206T160021.ANALYTICS.V_FACT_AHORRO_SELECCION
    WHERE TARGET_CUT_ID IN ('C1', 'C2')
      AND PERIOD = 'period_1'
      AND MONTH_NUMBER IN (11, 12)
      AND INDICE_AHORRO > 0
    GROUP BY TARGET_CUT_ID, PERIOD, CLIENTE_ID, MONTH_NUMBER
),
pares AS (
    SELECT cut_id, period,
           MAX(IFF(MONTH_NUMBER = 11, ahorro, NULL)) AS s11,
           MAX(IFF(MONTH_NUMBER = 12, ahorro, NULL)) AS s12
    FROM ahorro_cliente_mes
    GROUP BY cut_id, period, CLIENTE_ID
),
componentes AS (
    SELECT cut_id, period,
           COUNT(*) AS pares_validos,
           SUM(IFF(s12 < s11, 1, 0)) AS caidas,
           SUM((s12 - s11) / s11) AS suma_variaciones
    FROM pares
    WHERE s11 > 0 AND s12 IS NOT NULL
    GROUP BY cut_id, period
)
SELECT cut_id, period,
       caidas / pares_validos AS k03,
       suma_variaciones / pares_validos AS k04,
       caidas, suma_variaciones, pares_validos
FROM componentes
ORDER BY cut_id;

-- Entrada lógica de solo lectura y limitada a las fases autorizadas.
-- Sustituir M2_INPUT_SAVINGS por la vista acordada de una versión y corte.
WITH monthly AS (
    SELECT entity_key, cohort_id, relative_month, MIN(savings_index) AS savings_index
    FROM M2_INPUT_SAVINGS
    WHERE entity_key IS NOT NULL
      AND cohort_id IS NOT NULL
      AND relative_month BETWEEN 1 AND 12
    GROUP BY entity_key, cohort_id, relative_month
    HAVING COUNT(*) = 1
), history AS (
    SELECT entity_key, cohort_id, relative_month, savings_index,
           LAG(relative_month) OVER (PARTITION BY entity_key, cohort_id ORDER BY relative_month) AS previous_month,
           LAG(relative_month, 2) OVER (PARTITION BY entity_key, cohort_id ORDER BY relative_month) AS first_month,
           LAG(savings_index) OVER (PARTITION BY entity_key, cohort_id ORDER BY relative_month) AS previous_savings,
           LAG(savings_index, 2) OVER (PARTITION BY entity_key, cohort_id ORDER BY relative_month) AS first_savings
    FROM monthly
)
SELECT entity_key, cohort_id, relative_month,
       savings_index AS savings_level,
       savings_index - previous_savings AS savings_change,
       GREATEST(savings_index, previous_savings, first_savings)
         - LEAST(savings_index, previous_savings, first_savings) AS savings_range,
       CASE WHEN savings_index = 0 THEN 'ZERO_SAVINGS'
            WHEN savings_index > 0 THEN 'POSITIVE_SAVINGS'
            ELSE 'NEGATIVE_SAVINGS' END AS reference_segment
FROM history
WHERE previous_month = relative_month - 1
  AND first_month = relative_month - 2
  AND savings_index BETWEEN -1.7976931348623157e308 AND 1.7976931348623157e308
  AND previous_savings BETWEEN -1.7976931348623157e308 AND 1.7976931348623157e308
  AND first_savings BETWEEN -1.7976931348623157e308 AND 1.7976931348623157e308;

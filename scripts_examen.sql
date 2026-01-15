--Contar registros.
SELECT count(*) as conteo_registros_clientes_x_buro_credito from clientes_x_buro_credito -- hay 2489 registros de clientes_x_buro_credito
SELECT count(*) as conteo_registros_buro_credito FROM buro_credito -- hay 2500 registros de buro credito
SELECT count(*) as conteo_registros_clientes_raw FROM clientes_raw -- hay 2583 registros de clientes raw
SELECT count(*) as conteo_registros_pagos_historicos FROM pagos_historicos -- hay 2400 registros de pagos historicos
SELECT count(*) as conteo_registros_solicitudes_raw FROM solicitudes_raw -- hay 33 registros de solicitudes raw
SELECT count(*) as conteo_registros_contratos_map FROM contratos_map -- hay 2340 registros de contratos map

-- Unificación de fuentes y vista solicitudes_enriquecidas
-- Hacer JOIN con buró y clientes.

/*
En mi caso agregue una tabla adicional que se llama clientes_x_buro_credito, la razón por la que la agregue es porque al hacer una relación de uno a muchos
entre las tablas clientes_raw y buro_credito yo observaba que habian registros que estaban en la tabla clientes_raw 
pero que no estaban en la tabla buro_credito, lo que se debia hacer era insertar esos registros en la tabla buro_credito.

Por eso cree esa tabla adicional, la lógica en la que pense es que hay clientes que no tienen buro de credito y también existen clientes que sí tienen buro de credito
así funcionaria la relación 1 a muchos, pero se agrego esa tabla intermedia con la idea de que no omita información, que la información vaya lo más completa posible
y no haga falta nada y eso es lo que pasa cuando el join falla, es porque no encuentra esos registros adicionales en la tabla independiente, hasta que ya esten ahí
es que va a funcionar bien
*/
create view solicitudes_enriquecidas as 
select 
b.id_cliente, b.fecha_nacimiento, b.ingreso_mensual_declarado_hnl, b.segmento,
c.doc_id,c.score_buro,c.moras_12m,c.deudas_total_hnl,c.consulta_ult_90d
from clientes_x_buro_credito a 
left join  clientes_raw b on a.id_cliente = b.id_cliente 
left join buro_credito c on a.doc_id = c.doc_id


select * from solicitudes_enriquecidas




--- TABLA MENSUAL DE PAGOS POR CLIENTES 
-- se hace una agrupación por clientes, también se agrupa por año y por mes y se suma lo que los clientes pagaron durante ese mes
-- se hace un promedio de dias de atraso por mes, por cada cliente, esto es el dpd_prom
-- por ultimo se ordena de la fecha más reciente a la fecha más vieja
select ph.id_cliente,
substring(convert(varchar(20),ph.fecha_pago),1,7) Anio_Mes,
sum(ph.monto_pagado_hnl) as Total_Pagado,
avg(dias_atraso) as DPD_PROM,  -- promedio de días de atraso que tuvo un cliente durante un mes,
max(dias_atraso) AS DPD_MAX--DPD_MAX Es el mayor atraso que tuvo un cliente en el mes.
from pagos_historicos ph
group by ph.id_cliente,
substring(convert(varchar(20),ph.fecha_pago),1,7)
order by substring(convert(varchar(20),ph.fecha_pago),1,7) desc


-- Tasa de > 30 días (30+ Rate)
-- porcentaje de clientes en mora severa (>30 dias)
select
substring(convert(varchar(20),ph.fecha_pago),1,7) Anio_Mes,
round(100.0 * SUM(CASE WHEN dias_atraso > 30 then 1 else 0 end)/ COUNT(*),2) as tasa_30_dias
from pagos_historicos ph
group by substring(convert(varchar(20),ph.fecha_pago),1,7)
order by substring(convert(varchar(20),ph.fecha_pago),1,7) desc








-- roll rate simple
/*
El roll rate mide la probabilidad de que un cliente pase de un bucket de mora a otro más alto.

Es decir:
“¿Qué porcentaje de la gente en 1–30 días pasa a 31–60 el siguiente mes?”

Ejemplo:

Bucket inicio	Clientes	Pasaron al siguiente bucket
1–30 DPD	1000	120

Entonces:

Roll Rate Simple
=
120
/
1000
=
12
%
Roll Rate Simple=120/1000=12%

Sirve para predecir cuántos clientes empeorarán su mora.
*/

--correr este scrip completo
WITH base AS (
    SELECT
        ph.id_cliente,
        YEAR(ph.fecha_pago) AS anio,
        MONTH(ph.fecha_pago) AS mes,
        ph.dias_atraso,
        CASE 
            WHEN ph.dias_atraso BETWEEN 0 AND 30  THEN 'B1_0_30'
            WHEN ph.dias_atraso BETWEEN 31 AND 60 THEN 'B2_31_60'
            WHEN ph.dias_atraso BETWEEN 61 AND 90 THEN 'B3_61_90'
            ELSE 'B4_90_mas'
        END AS bucket
    FROM pagos_historicos ph
),
roll_rate_simple AS (
    SELECT
        a.id_cliente,
        a.anio,
        a.mes AS mes_actual,
        a.bucket AS bucket_actual,
        b.bucket AS bucket_siguiente
    FROM base a
    LEFT JOIN base b
        ON a.id_cliente = b.id_cliente
        AND (
            (b.anio = a.anio AND b.mes = a.mes + 1) -- mismo año
            OR (b.anio = a.anio + 1 AND b.mes = 1 AND a.mes = 12) -- cambio de año
        )
)
SELECT * FROM roll_rate_simple ;



/*
✔️ En resumen
Métrica	                 Significado	               Para qué sirve
--------------------------------------------------------------------------
dpd_prom	             Atraso promedio	           Estado general de mora
dpd_max	                 Peor atraso	               Identificar riesgo alto
Tasa >30 días	         % con más de 30 DPD	       Morosidad severa
Roll rate simple	     % que pasan a peor bucket	   Predicción de empeoramiento
*/









/*
Reporte de KPIs desde SQL

Objetivo: Entregar una consulta que un gerente pueda leer para tomar acción.
● Qué hacer:

○ Ejemplo de salida esperada: Mes | Producto | % score bajo | % registros con flags de calidad | DPD promedio.
*/

WITH base AS (
    SELECT
        FORMAT(ph.fecha_pago, 'yyyy-MM') AS Mes,
        sr.producto,
        ph.dias_atraso,
        bc.score_buro,
        bc.moras_12m,
        bc.consulta_ult_90d
    FROM pagos_historicos ph
    INNER JOIN solicitudes_raw sr
        ON ph.id_cliente = sr.id_cliente
    INNER JOIN clientes_x_buro_credito cb
        ON ph.id_cliente = cb.id_cliente
    INNER JOIN buro_credito bc
        ON cb.doc_id = bc.doc_id
)
SELECT
    Mes,
    producto,
    AVG(dias_atraso) AS DPD_Promedio,
    100.0 * SUM(CASE WHEN score_buro < 600 THEN 1 ELSE 0 END) / COUNT(*) AS Porc_Score_Bajo,
    100.0 * SUM(CASE WHEN moras_12m > 0 OR consulta_ult_90d > 0 THEN 1 ELSE 0 END) / COUNT(*) AS Porc_Flags_Calidad
FROM base
GROUP BY Mes, producto
ORDER BY Mes, producto;
USE [Reportes_BI]
GO

/****** Object:  View [dbo].[Trafico_para_comp_Dim]    Script Date: 03/01/2023 15:49:29 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO


ALTER   VIEW  [dbo].[Trafico_para_comp_Dim] as 
 SELECT 
case 
when D.SERVICIO = 'BNF SALIENTES' AND cast(FECHA as date) < '2022-08-01' THEN 'BNF COBRANZAS'
else 
D.SERVICIO
end as SERVICIO
,Fecha as Fecha 
,count(*)as 'Recibidas' ,  sum(Aten_Totales) as 'Atendidas'
,CASE 
	WHEN sum(Aten_Totales)= 0 THEN 0 
	ELSE (SUM(Para_tmo)/ sum(Aten_Totales)) 
	END as TMO
,sum(case when (util is null or util = 0) then 0 else convert(int,util)end) Sal_Contactos_Utiles
,sum(case when ([Tpo. Aten]> 0 and [Codificacion 1]<>'N/A') then 1 else 0 end) Sal_Voz_Humana
,case 
 when (sum(case when ([Tpo. Aten]> 0 and [Codificacion 1]<>'N/A') then 1 else 0 end)) = 0 
			then 0
 else 
	cast(sum(case when (util is null or util = 0) then 0 else convert(int,util)end) as float)/
	cast(sum(case when ([Tpo. Aten]> 0 and [Codificacion 1]<>'N/A') then 1 else 0 end) as float)
    end as '%_contactacion Real'
FROM [Reportes_BI].[dbo].[pwbi_detalle_llamada_por_camp_y_agent] CA
LEFT JOIN Reportes_BI..Diccionario D ON CA.Campaign = D.CAMPANA
GROUP BY 
D.SERVICIO
,Fecha 

 union all 

 select 'EXPERTA_ENTRANTE' as 'SERVICIO' , Fecha, SUM(CAST(Recibidas AS INT) ) AS Recibidas, SUM(CAST(Atendidas AS INT) ) AS Atendidas,
'0' AS 'TMO' , '0' AS 'Sal_Contactos_Utiles' , '0' AS 'Sal_Voz_Humana' , '0' AS '%_contactacion Real'
from Reportes_BI..PDI_Experta_ROI 
group by 
Fecha
 union all 
 -- Aca se traen las interacciones de Whatsapp 
  select   d.SERVICIO, cast( substring(EndDate,1,10) as date) as Fecha  , count(whatsappinitialmessageid) AS 'Recibidas' ,'0' AS Atendidas,
  '0' AS 'TMO' , '0' AS 'Sal_Contactos_Utiles' , '0' AS 'Sal_Voz_Humana' , '0' AS '%_contactacion Real'
   from 
  Reportes_BI..PBI_Whatsapp_Detalle_Por_Campana w
  left join Reportes_BI..Diccionario d on w.Campaign = d.CAMPANA
  WHERE CAMPAIGN <> 'hua_digital' --- Agregado 28/12
  group by cast( substring(EndDate,1,10) as date),d.SERVICIO




GO



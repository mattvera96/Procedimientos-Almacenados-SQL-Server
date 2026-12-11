USE [dwh_bi]
GO

/****** Object:  View [dbo].[Log_por_servicio]    Script Date: 03/01/2023 15:13:42 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

--select * from [dbo].[Log_por_servicio]


 create or  ALTER   view [dbo].[Log_por_servicio] as
SELECT  [Fecha]      
      ,[Servicio_Relacion_PBI]       
      ,sum([Log_seg]) as 'Log en seg'
	  ,sum([Avail_seg]) as 'Avail en Seg', sum([Horas_Prog])*3600 as 'Hs programadas en seg'
  FROM [dwh_bi].[dbo].[Log_por_ag_y_Servicio] d
  group by [Fecha] ,[Servicio_Relacion_PBI]
   union all 
   select t.Fecha as 'Fecha' ,  'EXPERTA_ENTRANTE'AS 'Servicio Relacion PBI',
	 sum (case when conexion_Tiempo is not null  and len(conexion_Tiempo)= 8 then 
	 datepart(HOUR, conexion_Tiempo)*3600 +datepart(MINUTE, conexion_Tiempo)*60 + datepart(SECOND, conexion_Tiempo) else 0 end) as 'Log en seg' ,
    SUM(cast(0 as int)) as 'Avail en Seg',
    sum(p.[Horas Prog])  as 'Hs programadas en seg'
  
  from Reportes_BI..PDI_EXPERTA_Trafico t
 left join Reportes_BI..PDI_Usuarios_Externos u on t.Nombre = u.[Usuario Experta]
 left join Reportes_BI..Programacion_con_cantidades p on t.Fecha = p.Fecha and u.nro_doc = p.ACD and 'EXPERTA ART' = p.Campaña
 left join Reportes_BI.SGI.v_personas_campanas pe on u.nro_doc = pe.nro_doc
  WHERE  t.Fecha  >= '2021-10-01' and u.nro_doc is not null  and pe.puesto = 'OPERADOR'
  group by  t.Fecha 
 
GO



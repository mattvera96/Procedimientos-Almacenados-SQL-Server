USE [DWH_BI]
GO
/****** Object:  StoredProcedure [dbo].[sp_carga_detalle_llamada_camp_y_agent]    Script Date: 06/01/2023 9:08:37 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO


 ALTER     procedure [dbo].[sp_carga_detalle_llamada_camp_y_agent]
as
declare 
@v_max_fecha_destino date,
@v_max_fecha_origen date,
@v_fecha_dia date = '2023-01-01',--cast(getdate() as date),
@v_count_origen int,
@v_count_destino int,
@v_nombre_proceso varchar(100) = 'sp_carga_detalle_llamada_camp_y_agent',
@v_mensaje_error  varchar(3000) = ''
begin try 
	exec dbo.sp_carga_log_process @v_nombre_proceso,'I',@v_mensaje_error
	begin 
			
			
			

			--trae la maxima fecha de los datos del destino
			select @v_max_fecha_destino = max(fecha) 
			from [dbo].[log_por_ag_y_servicio]

	
	
			----- Y LE RESTAMOS 7 DIAS ---
			set @v_fecha_dia = dateadd(day,-7,@v_max_fecha_destino)

			/*Reemplaza las Vistas : Q_servicios_logueados_por_dia_y_ag;Detalle_servicio_Unico_logueados_por_dia_y_ag */

			SELECT * into #detalle_servicios_logueados_por_dia_y_ag 
				FROM (
					  SELECT la.Fecha , la.Agent , la.[Servicios_Asociados], l.SERVICIO
					  FROM [Reportes_BI].[dbo].[Detalle_servicios_logueados_por_dia_y_ag] l
					  left join ( select  * from 
					  (select CAST(SUBSTRING(ca.SLICE ,1,10) AS DATE) as Fecha 
					   , ca.Agent,  count(distinct (d.servicio)) AS 'Servicios_Asociados'
					   from Reportes_BI..Equipo_Sum_Estados_por_Camp_y_A_sin_duplicado ca --Equipo_Sum_Estados_por_Camp_y_Ag ca 
					   left join Reportes_BI..Diccionario d on ca.Campaign = d.CAMPANA where ca.Campaign NOT IN ('skyteltest','premedic_digital') -- le saco esta campaña por que no esta en el diccionario y la lleva como null a la vista
					   group by  CAST(SUBSTRING(ca.SLICE ,1,10) AS DATE) 
					   , ca.Agent ) as das where das.[Servicios_Asociados] = 1 ) as la on l.Fecha = la.Fecha and l.Agent = la.Agent 
					   where la.[Servicios_Asociados] = 1 and la.Fecha >=@v_fecha_dia
		 
				union all

					  select 
						cast(substring(ca.slice ,1,10) as date) as fecha 
						, ca.agent,  count(distinct (d.servicio)) as 'servicios_asociados'
						,null as servicio
			
					 from reportes_bi.dbo.[equipo_sum_estados_por_camp_y_a_sin_duplicado] ca 
					 left join reportes_bi..diccionario d on ca.campaign = d.campana  
					 where ca.campaign not in ('skyteltest','premedic_digital') and
					 cast(substring(ca.slice ,1,10) as date)>=@v_fecha_dia		
					 group by  cast(substring(ca.slice ,1,10) as date) 
					 , ca.agent
					 having(count(distinct (d.servicio))>1)
			      ) AS B


		 -----------------------------------------------------------

		 select * into #Equipo_Sum_Estados_por_agentes 
		 from  [Reportes_BI].[dbo].[Equipo_Sum_Estados_por_agentes_sin_duplicados]
		 where CAST(SUBSTRING(SLICE ,1,10) AS DATE) >=@v_fecha_dia
		------------------------------------------------------------

		 SELECT a.Agent , CAST(SUBSTRING(a.SLICE ,1,10) AS DATE)  AS Fecha  , i.nro_doc as ACD
			  , p.[Servicio] as 'Servicio programado' 
			  , vis.[Servicios_Asociados] as 'Q servicios logueados'
			  , vis.SERVICIO as 'Servicio Logueado'
			  , case 
				when vis.SERVICIO is null then  UPPER(p.[Servicio])
				else UPPER(vis.SERVICIO )
				end as 'Servicio Relacion PBI'
				,p.[Servicios Asociados]
				,p.[Horas Prog]
				,p.[Entrada Prog]
				,p.[Salida Prog]
				,p.[% a aplicar]
		
				, case
				when p.[Servicios Asociados] = 2 THEN (sum(cast( a.StateTimeActiveIdle as int)) )*p.[% a aplicar]/100
				ELSE (sum(cast( a.StateTimeActiveIdle as int)))
				END AS 'Avail en seg'
				, case
				when p.[Servicios Asociados] = 2 THEN (sum(cast( a.StateTimePauseIdle as int)) +sum(cast( a.StateTimePauseIdle as int)) )*p.[% a aplicar]/100
				ELSE (sum(cast( a.StateTimeNoACDIdle as int)))
				END AS 'Avail en Pausa seg'
				 ,case
				when p.[Servicios Asociados] = 2 THEN sum(cast( a.StateTimeLogged as int))*p.[% a aplicar]/100
				ELSE sum(cast( a.StateTimeLogged as int))
				END AS 'Log en seg'

				 ,case
				when p.[Servicios Asociados] = 2 THEN sum(cast( a.StateTimeNoACD as int))*p.[% a aplicar]/100
				ELSE sum(cast( a.StateTimeNoACD as int))
				END AS 'No ACD'

					 ,case
				when p.[Servicios Asociados] = 2 THEN sum(cast( a.[StateTimeNoACDIdle] as int))*p.[% a aplicar]/100
				ELSE sum(cast( a.[StateTimeNoACDIdle] as int))
				END AS 'No ACD en Ocio'

					 ,case
				when p.[Servicios Asociados] = 2 THEN sum(cast( a.[StateTimeNoACDAttending] as int))*p.[% a aplicar]/100
				ELSE sum(cast( a.[StateTimeNoACDAttending] as int))
				END AS 'No ACD Atencion'

					 ,case
				when p.[Servicios Asociados] = 2 THEN sum(cast( a.[StateTimeNoACDWrapping] as int))*p.[% a aplicar]/100
				ELSE sum(cast( a.[StateTimeNoACDWrapping] as int))
				END AS 'No ACD Concluyendo '


				 ,case
				when p.[Servicios Asociados] = 2 THEN sum(cast(a.StateTimeActive as int))*p.[% a aplicar]/100
				ELSE sum(cast( a.StateTimeActive as int))
				END AS 'Activo'
		
				Into [#log_por_ag_y_servicio_TMP]		
			FROM [dwh_BI].[dbo].[#Equipo_Sum_Estados_por_agentes] A
			left join Reportes_BI.SGI.v_personas_campanas i on a.Agent = i.AD_USERNAME
			left join #detalle_servicios_logueados_por_dia_y_ag  vis on a.Agent  = vis.Agent and CAST(SUBSTRING(a.SLICE ,1,10) AS DATE) = vis.Fecha
			left join Reportes_BI..Programacion_con_cantidades p on i.nro_doc = p.ACD  and CAST(SUBSTRING(a.SLICE ,1,10) AS DATE) = cast( p.Fecha as date) 
			where i.nro_doc is not null  AND I.puesto = 'OPERADOR' 
		GROUP BY a.Agent ,  CAST(SUBSTRING(a.Slice ,1,10) AS DATE) , i.nro_doc ,  p.[Servicio], vis.[Servicios_Asociados] ,vis.SERVICIO, p.[Servicios Asociados],p.[Horas Prog]
		,p.[Entrada Prog], p.[Salida Prog],p.[% a aplicar]
		order by acd

			select @v_max_fecha_origen = max(Fecha)
			from [#log_por_ag_y_servicio_TMP] CA

			
		--si la fecha de origen es mayor a  la fecha de destino entonces se cargan nuevos datos, sino no
		if @v_max_fecha_origen >@v_max_fecha_destino 
		begin
				--cuenta los datos del origen para la ultima fecha cargada en el destino
				select @v_count_origen =  count(*) 
				FROM [Reportes_BI].[dbo].[Llamadas_Detalle_Por_Campana] CA
				left join [Reportes_BI].[Skytel].[DatosEncuesta] e on  ca.id collate SQL_Latin1_General_CP1_CI_AS  = e.[Interaction] collate SQL_Latin1_General_CP1_CI_AS
	/*vista*/	left join Reportes_BI..Codificaciones_Inconcert c on ca.DispositionTreePath = [Codificaciones_pbi] and ca.Campaign = c.CampaignId
				left join Reportes_BI..Diccionario d on d.CAMPANA = ca.Campaign 
				--left join Reportes_BI.[SKYHEALTH].[pb_tipificacion_salud_new] sk on CA.id = sk.uniqueid
				where cast(substring([EndDate],1,10) as date) >= @v_max_fecha_destino
				and cast(substring([EndDate],1,10) as date) < @v_max_fecha_origen
				AND ( SERVICIO <>'ROSSI_LABORATORIOS' AND SERVICIO<>'HIDALGO')
				AND ca.campaign not in ('testing','skytel','skyhealth-testing','skyhealth-desarrollo','skyhealth-demo','skyhealth_demo_sal')
				--and cast(substring([EndDate],1,10) as date)  < @v_fecha_dia 

				print('@v_count_origen: '+ cast(@v_count_origen as varchar(10)))
				--cuenta los datos del destino para la ultima fecha cargada 
				select @v_count_destino = count(*) 
				from  [Reportes_BI].[dbo].[pwbi_detalle_llamada_por_camp_y_agent]
				where fecha =  @v_max_fecha_destino

				print('@v_count_destino: '+ cast(@v_count_destino as varchar(10)))

				--si las cantidades son iguales entonces carga los datos mayores a la fecha  @v_max_fecha_destino
				if @v_count_origen = @v_count_destino
				begin 
						print('entra count iguales')
						INSERT INTO [dbo].[log_por_ag_y_servicio]
						([agent]
						,[fecha]
						,[acd]
						,[servicio_programado]
						,[q_servicios_logueados]
						,[servicio_logueado]
						,[servicio_relacion_pbi]
						,[servicios_asociados]
						,[horas_prog]
						,[entrada_prog]
						,[salida_prog]
						,[%_a_aplicar]
						,[avail_seg]
						,[avail_pausa_seg]
						,[log_seg]
						,[no_acd]
						,[no_acd_ocio]
						,[no_acd_atencion]
						,[no_acd_concluyendo]
						,[activo]
						)
				select 
						[agent]
						,[fecha]
						,[acd]
						,[Servicio programado]
						,[Q servicios logueados]
						,[Servicio Logueado]
						,[Servicio Relacion PBI]
						,[Servicios Asociados]
						,[Horas Prog]
						,[Entrada Prog]
						,[Salida Prog]
						,[% a aplicar]
						,[Avail en seg]
						,[Avail en Pausa seg]
						,[Log en seg]
						,[No ACD]
						,[No ACD en Ocio]
						,[No ACD Atencion]
						,[No ACD Concluyendo ]
						,[activo]
			   
					from  [#log_por_ag_y_servicio_TMP]
								
				end 
				else --las cantidades son diferentes para la ultima fecha cargada
				begin
					print('entra count distintos')
					--se eliminan los datos de esa fecha y se vuelven a cargar 
					delete from [Reportes_BI].[dbo].[pwbi_detalle_llamada_por_camp_y_agent]
					where fecha = @v_max_fecha_destino

						INSERT INTO [dbo].[log_por_ag_y_servicio]
										([agent]
										,[fecha]
										,[acd]
										,[servicio_programado]
										,[q_servicios_logueados]
										,[servicio_logueado]
										,[servicio_relacion_pbi]
										,[servicios_asociados]
										,[horas_prog]
										,[entrada_prog]
										,[salida_prog]
										,[%_a_aplicar]
										,[avail_seg]
										,[avail_pausa_seg]
										,[log_seg]
										,[no_acd]
										,[no_acd_ocio]
										,[no_acd_atencion]
										,[no_acd_concluyendo]
										,[activo]
										)
								select 
										[agent]
										,[fecha]
										,[acd]
										,[Servicio programado]
										,[Q servicios logueados]
										,[Servicio Logueado]
										,[Servicio Relacion PBI]
										,[Servicios Asociados]
										,[Horas Prog]
										,[Entrada Prog]
										,[Salida Prog]
										,[% a aplicar]
										,[Avail en seg]
										,[Avail en Pausa seg]
										,[Log en seg]
										,[No ACD]
										,[No ACD en Ocio]
										,[No ACD Atencion]
										,[No ACD Concluyendo ]
										,[activo]
			   
									from  [#log_por_ag_y_servicio_TMP]

					end
				end
			 

		

	end
	exec dbo.sp_carga_log_process @v_nombre_proceso,'F',@v_mensaje_error
end try
begin catch
		select @v_mensaje_error = ERROR_MESSAGE()

		exec dbo.sp_carga_log_process @v_nombre_proceso,'E',@v_mensaje_error
end catch



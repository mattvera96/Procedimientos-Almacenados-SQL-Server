
USE [dwh_BI]
GO
/****** Object:  StoredProcedure [dbo].[sp_carga_detalle_llamada_camp_y_agent]    Script Date: 06/01/2023 16:51:00 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO


create or ALTER     procedure [dbo].[sp_carga_detalle_llamada_camp_y_agent]
as
declare 
@v_max_fecha_destino date,
@v_max_fecha_origen date,
@v_fecha_dia date = cast(getdate() as date),
@v_count_origen int,
@v_count_destino int,
@v_nombre_proceso varchar(100) = 'sp_carga_detalle_llamada_camp_y_agent',
@v_mensaje_error  varchar(3000) = ''
begin try 
	exec dbo.sp_carga_log_process @v_nombre_proceso,'I',@v_mensaje_error
	begin 
			--formatea dos nuevas columnas para obtener inicio y fin de tramos con segundos 
			select * into #aux_Tramos_Horarios
			from (select id,tramo_inconcert,
				dateadd(ss,1,cast(SUBSTRING(tramo_inconcert,1,5) as time(0))) as tramo_inconcert_inicio,
				cast(SUBSTRING(tramo_inconcert,9,5) as time(0)) as tramo_inconcert_fin,
				tramo_media_hora,tramo_hora
				from Reportes_BI.dbo.Tramos_Horarios	
				) as tramos

			--trae la maxima fecha de los datos del destino
			select @v_max_fecha_destino = max(fecha) 
			from [dbo].[Llamadas_Detalle_Por_Campana]

			select @v_max_fecha_origen = max(cast(substring([EndDate],1,10) as date))
			from [Reportes_BI].[dbo].[Llamadas_Detalle_Por_Campana] CA

			--si la tabla de origen esta vacia entonces vuelve a cargar los datos desde la fecha 2021-10-01
			if @v_max_fecha_destino is null 
			begin 
				print('entra esta vacia la tabla de destino')
				INSERT INTO [dbo].[Llamadas_Detalle_Por_Campana]
			   ([Campaign]
				,[Fecha]
				,[Tramo]
				,[Tramo_Inconcert]
				,[FirstAgent]
				,[tipo_llamada]
				,[Aten_Totales]
				,[Aband]
				,[Canceladas]
				,[fantasma]
				,[ring_seg]
				,[tpo_aten]
				,[tpo_conc]
				,[tpo_hold]
				,[tpo_espera]
				,[en_ivr]				
				,[Tipificacion]
				,[Codificacion]
				,[Para_tmo]
				,[transf_encuesta]			  
				,[ID]
				,[SERVICIO]
				,[DNIS]
				,[Llamadas transferidas]
				,[ContactAddress]
				,[Cliente_Espera]
			   
			   )
			   SELECT 
				[Campaign]
				,cast(substring([EndDate],1,10) as date) as Fecha
				,substring([EndDate],12,14) as Tramo
				,(select tramo_inconcert from #aux_Tramos_Horarios
					where substring([EndDate],12,14) >= tramo_inconcert_inicio
					and substring([EndDate],12,14) <= tramo_inconcert_fin ) as  [Tramo_Inconcert]

				,[FirstAgent]
				,Initiative as 'Tipo de llamada'
				,cast(replace([IsTaken],'true',1) as int) as 'Aten_Totales'
				,cast(replace(IsAbandoned,'true',1) as int) 'Aband'
				,cast(replace(IsCanceled,'true',1) as int) as 'Canceladas'
				,cast(replace(IsGhost,'true',1) as int) as 'Fant'
				,cast(CA.[RingingTime] as float) as [Ring en seg]
				,CAST([AttentionTime]  AS INT) as 'Tpo. Aten'     
				,case when cast([WrapupTime] as int)>900 then 900 else cast([WrapupTime] as int) end as [WrapupTime]
				,CAST([HoldTime] AS INT) as 'Tpo. Hold.'
				,CAST(WaitingTime AS INT) as 'Tpo. Espera'
				,CAST(CA.IVRTime AS INT)  as 'En IVR'
				,case	
					when ca.DispositionCode = 'N/A' then 0
					else 1
				end as 'Tipificacion'
				, ca.DispositionTreePath as 'Codificacion'
				,cast([AttentionTime]  as int ) + cast([WrapupTime] as Int ) as 'Para_tmo'
				,case
					when ca.IsTransferred = 'true' and ca.TransferDestination in ('encuestas', 'encuestas_ventas') then 1
					else 0
				end as 'Transf a la encuesta' 			
				,ca.ID
				, d.SERVICIO
				,CA.CallDnis
				,case
				when ca.IsTransferred = 'true'  then 1
				else 0
				end as 'Llamadas transferidas'
				,CA.[ContactAddress]
				,case when CAST(WaitingTime AS INT)<= 20 then 'T espera < 20 seg' 
				when CAST(WaitingTime AS INT)>= 30 then 'T espera > 30 seg'
				else 'T espera > 20 seg y < 30 seg' end as  'Cliente Espera'
				FROM [Reportes_BI].[dbo].[Llamadas_Detalle_Por_Campana] CA
				left join Reportes_BI..Diccionario d on d.CAMPANA = ca.Campaign 
			
				where cast(substring([EndDate],1,10) as date) > = '2021-10-01' 
				and cast(substring([EndDate],1,10) as date) < @v_fecha_dia
				and  d.CAMPANA is not null 
				AND ( SERVICIO <>'ROSSI_LABORATORIOS'
                      AND SERVICIO<>'HIDALGO')
				AND ca.campaign not in ('testing','skytel','skyhealth-testing','skyhealth-desarrollo','skyhealth-demo','skyhealth_demo_sal')

				

			end
			else -- la tabla destino tiene datos entonces se carga lo nuevo nada mas
			begin 
				--si la fecha de origen es mayor a  la fecha de destino entonces se cargan nuevos datos, sino no
				if @v_max_fecha_origen >@v_max_fecha_destino 
				begin
						--cuenta los datos del origen para la ultima fecha cargada en el destino
						select @v_count_origen =  count(*) 
						FROM [Reportes_BI].[dbo].[Llamadas_Detalle_Por_Campana] CA
						--left join [Reportes_BI].[Skytel].[DatosEncuesta] e on  ca.id collate SQL_Latin1_General_CP1_CI_AS  = e.[Interaction] collate SQL_Latin1_General_CP1_CI_AS
			/*vista*/	--left join Reportes_BI..Codificaciones_Inconcert c on ca.DispositionTreePath = [Codificaciones_pbi] and ca.Campaign = c.CampaignId
						left join Reportes_BI..Diccionario d on d.CAMPANA = ca.Campaign 
						
						where cast(substring([EndDate],1,10) as date) >= @v_max_fecha_destino
						and cast(substring([EndDate],1,10) as date) < @v_max_fecha_origen
						AND ( SERVICIO <>'ROSSI_LABORATORIOS' AND SERVICIO<>'HIDALGO')
						AND ca.campaign not in ('testing','skytel','skyhealth-testing','skyhealth-desarrollo','skyhealth-demo','skyhealth_demo_sal')
						

						print('@v_count_origen: '+ cast(@v_count_origen as varchar(10)))
						--cuenta los datos del destino para la ultima fecha cargada 
						select @v_count_destino = count(*) 
						from  [dbo].[Llamadas_Detalle_Por_Campana]
						where fecha =  @v_max_fecha_destino

						print('@v_count_destino: '+ cast(@v_count_destino as varchar(10)))

						--si las cantidades son iguales entonces carga los datos mayores a la fecha  @v_max_fecha_destino
						if @v_count_origen = @v_count_destino
						begin 
								print('entra count iguales')
								INSERT INTO [dbo].[Llamadas_Detalle_Por_Campana]
							   ([Campaign]
							   ,[Fecha]
							   ,[Tramo]
							   ,[Tramo_Inconcert]
							   ,[FirstAgent]
							   ,[tipo_llamada]
							   ,[Aten_Totales]
							   ,[Aband]
							   ,[Canceladas]
							   ,[fantasma]
							   ,[ring_seg]
							   ,[tpo_aten]
							   ,[tpo_conc]
							   ,[tpo_hold]
							   ,[tpo_espera]
							   ,[en_ivr]				
							   ,[Tipificacion]
							   ,[Codificacion]
							   ,[Para_tmo]
							   ,[transf_encuesta]			  
							   ,[ID]
							   ,[SERVICIO]
							   ,[DNIS]
							   ,[Llamadas_transferidas]
							   ,[ContactAddress]
							   ,[Cliente_Espera]
			
								)

							   SELECT 
								[Campaign]
								,cast(substring([EndDate],1,10) as date) as Fecha
								,substring([EndDate],12,14) as Tramo
								,(select tramo_inconcert from #aux_Tramos_Horarios
									where substring([EndDate],12,14) >= tramo_inconcert_inicio
									and substring([EndDate],12,14) <= tramo_inconcert_fin ) as  [Tramo_Inconcert]

								,[FirstAgent]
								,Initiative as 'Tipo de llamada'
								,cast(replace([IsTaken],'true',1) as int) as 'Aten_Totales'
								,cast(replace(IsAbandoned,'true',1) as int) 'Aband'
								,cast(replace(IsCanceled,'true',1) as int) as 'Canceladas'
								,cast(replace(IsGhost,'true',1) as int) as 'Fant'
								,cast(CA.[RingingTime] as float) as [Ring en seg]
								,CAST([AttentionTime]  AS INT) as 'Tpo. Aten'     
								,case when cast([WrapupTime] as int)>900 then 900 else [WrapupTime] end as [WrapupTime]
								,CAST([HoldTime] AS INT) as 'Tpo. Hold.'
								,CAST(WaitingTime AS INT) as 'Tpo. Espera'
								,CAST(CA.IVRTime AS INT)  as 'En IVR'
								,case	
									when ca.DispositionCode = 'N/A' then 0
									else 1
								end as 'Tipificacion'
								,ca.DispositionTreePath								
								,cast([AttentionTime]  as int ) + cast([WrapupTime] as Int ) as 'Para_tmo'
								,case
									when ca.IsTransferred = 'true' and ca.TransferDestination in ('encuestas', 'encuestas_ventas') then 1
									else 0
								end as 'Transf a la encuesta' 
								
								,ca.ID
								, d.SERVICIO
								,CA.CallDnis
								,case
								when ca.IsTransferred = 'true'  then 1
								else 0
								end as 'Llamadas transferidas' 
								,CA.[ContactAddress]
								,case when CAST(WaitingTime AS INT)<= 20 then 'T espera < 20 seg' 
								when CAST(WaitingTime AS INT)>= 30 then 'T espera > 30 seg'
								else 'T espera > 20 seg y < 30 seg' end as  'Cliente Espera'								
								FROM [Reportes_BI].[dbo].[Llamadas_Detalle_Por_Campana] CA
								left join Reportes_BI..Diccionario d on d.CAMPANA = ca.Campaign 
								where cast(substring([EndDate],1,10) as date) > @v_max_fecha_destino 					        	
									AND ( SERVICIO <>'ROSSI_LABORATORIOS' AND SERVICIO<>'HIDALGO')
								AND ca.campaign not in ('testing','skytel','skyhealth-testing','skyhealth-desarrollo','skyhealth-demo','skyhealth_demo_sal')

				
								
						end 
						else --las cantidades son diferentes para la ultima fecha cargada
						begin
							print('entra count distintos')
							--se eliminan los datos de esa fecha y se vuelven a cargar 
							delete from [dbo].[Llamadas_Detalle_Por_Campana]
							where fecha = @v_max_fecha_destino

								INSERT INTO [dbo].[Llamadas_Detalle_Por_Campana]
							   ([Campaign]
							   ,[Fecha]
							   ,[Tramo]
							   ,[Tramo_Inconcert]
							   ,[FirstAgent]
							   ,[tipo_llamada]
							   ,[Aten_Totales]
							   ,[Aband]
							   ,[Canceladas]
							   ,[fantasma]
							   ,[ring_seg]
							   ,[tpo_aten]
							   ,[tpo_conc]
							   ,[tpo_hold]
							   ,[tpo_espera]
							   ,[en_ivr]				
							   ,[Tipificacion]
							   ,[Codificacion]
							   ,[Para_tmo]
							   ,[transf_encuesta]			  
							   ,[ID]
							   ,[SERVICIO]
							   ,[DNIS]
							   ,[Llamadas_transferidas]
							   ,[ContactAddress]
							   ,[Cliente_Espera]
								)

							  SELECT 
								[Campaign]
								,cast(substring([EndDate],1,10) as date) as Fecha
								,substring([EndDate],12,14) as Tramo
								,(select tramo_inconcert from #aux_Tramos_Horarios
									where substring([EndDate],12,14) >= tramo_inconcert_inicio
									and substring([EndDate],12,14) <= tramo_inconcert_fin ) as  [Tramo_Inconcert]

								,[FirstAgent]
								,Initiative as 'Tipo de llamada'
								,cast(replace([IsTaken],'true',1) as int) as 'Aten_Totales'
								,cast(replace(IsAbandoned,'true',1) as int) 'Aband'
								,cast(replace(IsCanceled,'true',1) as int) as 'Canceladas'
								,cast(replace(IsGhost,'true',1) as int) as 'Fant'
								,cast(CA.[RingingTime] as float) as [Ring en seg]
								,CAST([AttentionTime]  AS INT) as 'Tpo. Aten'     
								,case when cast([WrapupTime] as int)>900 then 900 else [WrapupTime] end as [WrapupTime]
								,CAST([HoldTime] AS INT) as 'Tpo. Hold.'
								,CAST(WaitingTime AS INT) as 'Tpo. Espera'
								,CAST(CA.IVRTime AS INT)  as 'En IVR'
								,case	
									when ca.DispositionCode = 'N/A' then 0
									else 1
								end as 'Tipificacion'
								,ca.DispositionTreePath								
								,cast([AttentionTime]  as int ) + cast([WrapupTime] as Int ) as 'Para_tmo'
								,case
									when ca.IsTransferred = 'true' and ca.TransferDestination in ('encuestas', 'encuestas_ventas') then 1
									else 0
								end as 'Transf a la encuesta' 
								
								,ca.ID
								, d.SERVICIO
								,CA.CallDnis
								,case
								when ca.IsTransferred = 'true'  then 1
								else 0
								end as 'Llamadas transferidas' 
								,CA.[ContactAddress]
								,case when CAST(WaitingTime AS INT)<= 20 then 'T espera < 20 seg' 
								when CAST(WaitingTime AS INT)>= 30 then 'T espera > 30 seg'
								else 'T espera > 20 seg y < 30 seg' end as  'Cliente Espera'	
								FROM [Reportes_BI].[dbo].[Llamadas_Detalle_Por_Campana] CA
								left join Reportes_BI..Diccionario d on d.CAMPANA = ca.Campaign 
								where cast(substring([EndDate],1,10) as date) >= @v_max_fecha_destino 
								AND ( SERVICIO <>'ROSSI_LABORATORIOS' AND SERVICIO<>'HIDALGO')
								AND ca.campaign not in ('testing','skytel','skyhealth-testing','skyhealth-desarrollo','skyhealth-demo','skyhealth_demo_sal')

							
							end
						end
					end 

		

	end
	exec dbo.sp_carga_log_process @v_nombre_proceso,'F',@v_mensaje_error
end try
begin catch
		select @v_mensaje_error = ERROR_MESSAGE()

		exec dbo.sp_carga_log_process @v_nombre_proceso,'E',@v_mensaje_error
end catch

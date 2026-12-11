USE [dwh_BI]
GO
/****** Object:  StoredProcedure [dbo].[sp_carga_detalle_llamada_camp_y_agent]    Script Date: 16/01/2023 9:19:40 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO


create or ALTER  procedure [dbo].[sp_carga_Log_por_camp_y_ag_dias]
as
declare 
@v_max_fecha_destino date,
@v_max_fecha_origen date,
@v_fecha_dia date = cast(getdate() as date),
@v_count_origen int,
@v_count_destino int,
@v_nombre_proceso varchar(100) = 'sp_carga_Log_por_camp_y_ag_dias',
@v_mensaje_error  varchar(3000) = ''
begin try 
	exec dbo.sp_carga_log_process @v_nombre_proceso,'I',@v_mensaje_error
	begin 
			
			--trae la maxima fecha de los datos del destino 1
			select  @v_max_fecha_destino = max(fecha) 
			from [dwh_BI].[dbo].[log_por_ag]

			--trae la maxima fecha de los datos del destino 1
			select @v_max_fecha_origen = max(cast(substring([slice],1,10) as date)) 
			from  [reportes_bi].[dbo].[equipo_sum_estados_por_camp_y_a_sin_duplicado]
			
			if @v_max_fecha_destino is null 
			begin 
				print('entra esta vacia la tabla de destino')
				INSERT INTO [dbo].[log_por_camp_y_ag_dias]
					   ([campaign]
					   ,[agent]
					   ,[fecha]
					   ,[log_seg]
					   ,[log_hh]
					   ,[avail_seg]
					   ,[avail_hh]
					   )
				 select [campaign] 
					  ,e.agent
					  ,cast(substring([slice],1,10) as date) as fecha
					  ,sum(cast([statetimebycampaignlogged] as int)) as 'log_seg'   
					  ,(sum(cast([statetimebycampaignlogged] as float)) /3600 )as 'log_hh'  
					  , sum(cast([statetimebycampaignactiveidle] as int)) as 'avail_seg'   
					  ,(sum(cast([statetimebycampaignactiveidle] as float)) /3600 )as 'avail_hh' 
					
				  from [reportes_bi].[dbo].[equipo_sum_estados_por_camp_y_a_sin_duplicado] e
				  left join reportes_bi.sgi.v_personas_campanas u on e.agent = u.ad_username 
				  where cast(substring([slice],1,10) as date)  > = '2021-10-01'  and u.ad_username not like  '%test%' 
				  group by [campaign] , e.agent,cast(substring([slice],1,10) as date)
			------------------------------------------------------------------------------------------------------------
				INSERT INTO [dbo].[log_por_ag]
					   ([agent]
					   ,[fecha]
					   ,[log_seg]
					   ,[log_hh]
					   ,[avail_seg]
					   ,[avail_hh]
					   )

				SELECT Agent
					  ,cast(substring([Slice],1,10) AS DATE) as Fecha
					  ,sum(cast([StateTimeLogged] as int)) as 'Log en seg'   
					  ,(sum(cast([StateTimeLogged] as float)) /3600 )as 'Log en HH'  
					  , sum(cast([StateTimeActiveIdle] as int)) as 'Avail en seg'   
					   ,(sum(cast([StateTimeActiveIdle] as float)) /3600 )as 'Avail en HH' 
				  FROM [Reportes_BI].[dbo].Equipo_Sum_Estados_por_agentes_sin_duplicados e
				  left join Reportes_BI.sgi.ldapUsers u on e.Agent = u.NAME_ID 
				  where cast(substring([Slice],1,10) AS DATE)  > = '2021-10-01'  and u.NAME not like  '%test%'
				  group by Agent ,cast(substring([Slice],1,10) AS DATE)

			end
			else -- la tabla destino tiene datos entonces se carga lo nuevo nada mas
			begin 
				--si la fecha de origen es mayor a  la fecha de destino entonces se cargan nuevos datos, sino no
				if @v_max_fecha_origen >@v_max_fecha_destino 
				begin
						--cuenta los datos del origen para la ultima fecha cargada en el origen
						  select @v_count_origen =  count(*) 
						   from (
							  SELECT Agent
									  ,cast(substring([Slice],1,10) AS DATE) as Fecha
									  ,sum(cast([StateTimeLogged] as int)) as 'Log en seg'   
									  ,(sum(cast([StateTimeLogged] as float)) /3600 )as 'Log en HH'  
									  , sum(cast([StateTimeActiveIdle] as int)) as 'Avail en seg'   
									   ,(sum(cast([StateTimeActiveIdle] as float)) /3600 )as 'Avail en HH' 
							  FROM [Reportes_BI].[dbo].Equipo_Sum_Estados_por_agentes_sin_duplicados e
								  left join Reportes_BI.sgi.ldapUsers u on e.Agent = u.NAME_ID 
							where cast(substring([Slice],1,10) AS DATE) >= @v_max_fecha_destino
								and cast(substring([Slice],1,10) AS DATE)  < @v_max_fecha_origen 								   
							  and u.NAME not like  '%test%'
								  group by Agent ,cast(substring([Slice],1,10) AS DATE)
							  ) as b
						  where cast(fecha as date) >= @v_max_fecha_destino
								and cast(fecha as date)  < @v_max_fecha_origen 
						-------------------------------------------------------------------------------------------
						print('@v_count_origen: '+ cast(@v_count_origen as varchar(10)))
						--cuenta los datos del destino para la ultima fecha cargada 
						select @v_count_destino = count(*) 
						from  [DWH_BI].[dbo].[log_por_ag]
						where fecha =  @v_max_fecha_destino
						 
						print('@v_count_destino: '+ cast(@v_count_destino as varchar(10)))

						--si las cantidades son iguales entonces carga los datos mayores a la fecha  @v_max_fecha_destino
						if @v_count_origen = @v_count_destino
						begin 
								print('entra count iguales')
								INSERT INTO [dbo].[log_por_camp_y_ag_dias]
									   ([campaign]
									   ,[agent]
									   ,[fecha]
									   ,[log_seg]
									   ,[log_hh]
									   ,[avail_seg]
									   ,[avail_hh]
									   )
								 select [campaign] 
									  ,e.agent
									  ,cast(substring([slice],1,10) as date) as fecha
									  ,sum(cast([statetimebycampaignlogged] as int)) as 'log_seg'   
									  ,(sum(cast([statetimebycampaignlogged] as float)) /3600 )as 'log_hh'  
									  , sum(cast([statetimebycampaignactiveidle] as int)) as 'avail_seg'   
									  ,(sum(cast([statetimebycampaignactiveidle] as float)) /3600 )as 'avail_hh' 
					
								  from [reportes_bi].[dbo].[equipo_sum_estados_por_camp_y_a_sin_duplicado] e
								  left join reportes_bi.sgi.v_personas_campanas u on e.agent = u.ad_username 
								  where cast(substring([slice],1,10) as date) > @v_max_fecha_destino and u.ad_username not like  '%test%' 
								  group by [campaign] , e.agent,cast(substring([slice],1,10) as date)
							------------------------------------------------------------------------------------------------------------
								INSERT INTO [dbo].[log_por_ag]
									   ([agent]
									   ,[fecha]
									   ,[log_seg]
									   ,[log_hh]
									   ,[avail_seg]
									   ,[avail_hh]
									   )

								SELECT Agent
									  ,cast(substring([Slice],1,10) AS DATE) as Fecha
									  ,sum(cast([StateTimeLogged] as int)) as 'Log en seg'   
									  ,(sum(cast([StateTimeLogged] as float)) /3600 )as 'Log en HH'  
									  , sum(cast([StateTimeActiveIdle] as int)) as 'Avail en seg'   
									   ,(sum(cast([StateTimeActiveIdle] as float)) /3600 )as 'Avail en HH' 
								  FROM [Reportes_BI].[dbo].Equipo_Sum_Estados_por_agentes_sin_duplicados e
								  left join Reportes_BI.sgi.ldapUsers u on e.Agent = u.NAME_ID 
								  where cast(substring([slice],1,10) as date) > @v_max_fecha_destino and u.NAME not like  '%test%'
								  group by Agent ,cast(substring([Slice],1,10) AS DATE)		
								
						end 
						else --las cantidades son diferentes para la ultima fecha cargada
						begin
							print('entra count distintos')


							--se eliminan los datos de esa fecha y se vuelven a cargar 
							delete from [dbo].[log_por_camp_y_ag_dias]
							where fecha = @v_max_fecha_destino
							delete from [dbo].[log_por_ag]
							where fecha = @v_max_fecha_destino

							INSERT INTO [dbo].[log_por_camp_y_ag_dias]
									   ([campaign]
									   ,[agent]
									   ,[fecha]
									   ,[log_seg]
									   ,[log_hh]
									   ,[avail_seg]
									   ,[avail_hh]
									   )
								 select [campaign] 
									  ,e.agent
									  ,cast(substring([slice],1,10) as date) as fecha
									  ,sum(cast([statetimebycampaignlogged] as int)) as 'log_seg'   
									  ,(sum(cast([statetimebycampaignlogged] as float)) /3600 )as 'log_hh'  
									  , sum(cast([statetimebycampaignactiveidle] as int)) as 'avail_seg'   
									  ,(sum(cast([statetimebycampaignactiveidle] as float)) /3600 )as 'avail_hh' 
					
								  from [reportes_bi].[dbo].[equipo_sum_estados_por_camp_y_a_sin_duplicado] e
								  left join reportes_bi.sgi.v_personas_campanas u on e.agent = u.ad_username 
								  where cast(substring([slice],1,10) as date) >= @v_max_fecha_destino and u.ad_username not like  '%test%' 
								  group by [campaign] , e.agent,cast(substring([slice],1,10) as date)
							------------------------------------------------------------------------------------------------------------
								INSERT INTO [dbo].[log_por_ag]
									   ([agent]
									   ,[fecha]
									   ,[log_seg]
									   ,[log_hh]
									   ,[avail_seg]
									   ,[avail_hh]
									   )

								SELECT Agent
									  ,cast(substring([Slice],1,10) AS DATE) as Fecha
									  ,sum(cast([StateTimeLogged] as int)) as 'Log en seg'   
									  ,(sum(cast([StateTimeLogged] as float)) /3600 )as 'Log en HH'  
									  , sum(cast([StateTimeActiveIdle] as int)) as 'Avail en seg'   
									   ,(sum(cast([StateTimeActiveIdle] as float)) /3600 )as 'Avail en HH' 
								  FROM [Reportes_BI].[dbo].Equipo_Sum_Estados_por_agentes_sin_duplicados e
								  left join Reportes_BI.sgi.ldapUsers u on e.Agent = u.NAME_ID 
								  where cast(substring([slice],1,10) as date) >= @v_max_fecha_destino and u.NAME not like  '%test%'
								  group by Agent ,cast(substring([Slice],1,10) AS DATE)			
				
								
							end
						end
					end 

		

	end
	exec dbo.sp_carga_log_process @v_nombre_proceso,'F',@v_mensaje_error
end try
begin catch
		select @v_mensaje_error = ERROR_MESSAGE()
		-----por si se rompe y solo cargo una tabla-----
		delete from [dbo].[log_por_camp_y_ag_dias]
		where fecha > @v_max_fecha_destino
		delete from [dbo].[log_por_ag]
		where fecha > @v_max_fecha_destino
		
		exec dbo.sp_carga_log_process @v_nombre_proceso,'E',@v_mensaje_error
end catch



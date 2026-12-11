USE [dwh_BI]
GO
/****** Object:  StoredProcedure [dbo].[sp_carga_detalle_llamada_camp_y_agent]    Script Date: 16/01/2023 9:19:40 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
--select * from [dbo].[objetivo_copc] 

create or ALTER  procedure [dbo].[sp_carga_objetivos_copc]
as
declare 
@v_max_fecha_destino date,
@v_max_fecha_origen date,
@v_fecha_dia date = cast(getdate() as date),
@v_count_origen int,
@v_count_destino int,
@v_nombre_proceso varchar(100) = 'sp_carga_objetivos_copc',
@v_mensaje_error  varchar(3000) = ''
begin try 
	exec dbo.sp_carga_log_process @v_nombre_proceso,'I',@v_mensaje_error
	begin 
				

			select  @v_max_fecha_destino = max(fecha) 
			from [dwh_BI].[dbo].[objetivo_copc]

			select * into #PDI_Objetivos_COPC 
					from (
						SELECT 
							cast(OCPOC.Fecha as date) as Fecha
							,[Servicio]
							,[Atributo]
							,CASE
								WHEN  Valor = '-' THEN ''
								when CHARINDEX(',',VALOR)>0 then CAST(REPLACE([Valor],',','.') as float)
							 END AS 'Valor'
							 ,[Unidades]  
							 ,case    
								WHEN Atributo = 'Nivel de atencion' THEN  ROUND(OSGI.[% Atencion_Dim] ,2)
								WHEN Atributo = '% ABANDONO OBJETIVO' THEN  1 - ROUND(OSGI.[% Atencion_Dim] ,2)
								WHEN Unidades = '%'  and charindex('-',Objetivo)=0 THEN CAST(REPLACE(Objetivo,',','.') as float)/100
							   ELSE cast(REPLACE(replace(Objetivo,'-',''),',','.') as float)
							  END AS 'Objetivo'
							  , N'' AS combinada 
							  ,0.0 as volumen_venta
							  ,0.0 as horas
							  ,'ENTRANTE' AS tipo_llamada
					  FROM [Reportes_BI].[dbo].[PDI_Objetivos_COPC_Entrantes] OCPOC
					  left join Reportes_BI.sgi.v_objetivos OSGI on cast(OCPOC.fecha as date) = CAST(OSGI.Fecha AS DATE) AND OCPOC.Servicio =  (case when OSGI.Campaña = 'EXPERTA ART' then 'EXPERTA_ENTRANTE' else OSGI.Campaña end)
		
					 UNION ALL
  
						SELECT 
							cast(OCPOC.[Fecha] as date) as Fecha, 
							Servicio,
							Atributo,
							CASE
								when  CHARINDEX(',',VALOR)>0 then CAST(REPLACE([Valor],',','.') as float)
								WHEN  Valor = '-' THEN 0
								ELSE Valor
								END AS 'Valor',
							Unidades , 
							case
								WHEN Atributo = '% Tasa de Contacto' THEN  ROUND(OSGI.Contactabilidad ,2)
								WHEN Unidades = '%'  and charindex('-',Objetivo)=0 THEN CAST(REPLACE(Objetivo,',','.') as float)/100
								ELSE cast(REPLACE(replace(Objetivo,'-',''),',','.') as float)
							end as 'Objetivo',
								[Combinda], 							 
   
							   CASE
									WHEN  [Volumen de ventas] = '-' THEN ''
									when [Volumen de ventas] like '%.%' then CAST(REPLACE([Volumen de ventas],'.',',') as float) END AS [Volumen de ventas]

							   ,CASE
									WHEN  OCPOC.Horas = '-' THEN ''
									when OCPOC.Horas like '%.%' then CAST(REPLACE(OCPOC.Horas,'.',',') as float) 
								END AS 'Horas'
							   ,'SALIENTES' AS tipo_llamada
  
						  FROM [Reportes_BI].[dbo].[PDI_Objetivos_COPC_Salientes] OCPOC
						   left join Reportes_BI.sgi.v_objetivos OSGI on cast(OCPOC.fecha as date) = CAST(OSGI.Fecha AS DATE) AND 
						   OCPOC.Servicio =  (case when OSGI.Campaña = 'EXPERTA ART' then 'EXPERTA_ENTRANTE' else OSGI.Campaña end)
					union all 

						SELECT 
						cast(OCPOC.[Fecha] as date) as Fecha, 
						Servicio, 
						Atributo,
						Valor, 
						Unidades , 
						case
							WHEN Unidades = '%'  and charindex('-',Objetivo)=0 THEN CAST(REPLACE(Objetivo,',','.') as float)/100
							ELSE cast(REPLACE(replace(Objetivo,'-',''),',','.') as float)
							end as 'Objetivo',
							  [Combinada]  
							  ,0.0 as volumen_venta
							  ,0.0 as horas
							  ,'DIGITAL' AS tipo_llamada
						FROM [Reportes_BI].[dbo].[PDI_Objetivos_COPC_Digital] OCPOC ) obj


			select  @v_max_fecha_origen = max(fecha) 
			from #PDI_Objetivos_COPC
			
			if @v_max_fecha_destino is null 
			begin 
				INSERT INTO [dbo].[objetivo_copc]
				   ([Fecha]
				   ,[Servicio]
				   ,[Atributo]
				   ,[Valor]
				   ,[Unidades]
				   ,[Objetivo]
				   ,[combinada]
				   ,[volumen_venta]
				   ,[horas]
				   ,[tipo_llamada])	
				select  
					Fecha
					,[Servicio]
					,[Atributo]
					,Valor
					,[Unidades]  
					,Objetivo
					,combinada 
					,volumen_venta
					,horas
					,tipo_llamada
				from #PDI_Objetivos_COPC

			end
			else -- la tabla destino tiene datos entonces se carga lo nuevo nada mas
			begin 
				--si la fecha de origen es mayor a  la fecha de destino entonces se cargan nuevos datos, sino no
				if @v_max_fecha_origen >@v_max_fecha_destino 
				begin
						--cuenta los datos del origen para la ultima fecha cargada en el origen
						  select @v_count_origen =  count(*) 
						  from #PDI_Objetivos_COPC
						  where cast(fecha as date) >= @v_max_fecha_destino
								and cast(fecha as date)  < @v_max_fecha_origen 
						
						print('@v_count_origen: '+ cast(@v_count_origen as varchar(10)))
						--cuenta los datos del destino para la ultima fecha cargada 
						select @v_count_destino = count(*) 
						from  [DWH_BI].[dbo].[objetivo_copc]
						where fecha =  @v_max_fecha_destino

						print('@v_count_destino: '+ cast(@v_count_destino as varchar(10)))

						--si las cantidades son iguales entonces carga los datos mayores a la fecha  @v_max_fecha_destino
						if @v_count_origen = @v_count_destino
						begin 
								print('entra count iguales')
								INSERT INTO [dbo].[objetivo_copc]
								   ([Fecha]
								   ,[Servicio]
								   ,[Atributo]
								   ,[Valor]
								   ,[Unidades]
								   ,[Objetivo]
								   ,[combinada]
								   ,[volumen_venta]
								   ,[horas]
								   ,[tipo_llamada])	
								select  
									Fecha
									,[Servicio]
									,[Atributo]
									,Valor
									,[Unidades]  
									,Objetivo
									,combinada 
									,volumen_venta
									,horas
									,tipo_llamada
								from #PDI_Objetivos_COPC						
						    where cast(fecha as date) > @v_max_fecha_destino 
								
								
								
						end 
						else --las cantidades son diferentes para la ultima fecha cargada
						begin
							print('entra count distintos')
							--se eliminan los datos de esa fecha y se vuelven a cargar 
							delete from [dbo].[objetivo_copc]
							where fecha = @v_max_fecha_destino

								INSERT INTO [dbo].[objetivo_copc]
								   ([Fecha]
								   ,[Servicio]
								   ,[Atributo]
								   ,[Valor]
								   ,[Unidades]
								   ,[Objetivo]
								   ,[combinada]
								   ,[volumen_venta]
								   ,[horas]
								   ,[tipo_llamada])	
								select  
									Fecha
									,[Servicio]
									,[Atributo]
									,Valor
									,[Unidades]  
									,Objetivo
									,combinada 
									,volumen_venta
									,horas
									,tipo_llamada
								from #PDI_Objetivos_COPC						
						        where cast(fecha as date) >= @v_max_fecha_destino 
				
								
								
								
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



USE [DWH_BI]
GO
/****** Object:  StoredProcedure [dbo].[sp_carga_detalle_llamada_camp_y_agent]    Script Date: 03/01/2023 16:29:27 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
--select * from Llamadas_Detalle_Por_Campana

 create or ALTER    procedure [dbo].[sp_carga_dim_diario]
as
declare 
@v_max_fecha_destino date,
@v_max_fecha_origen date,
@v_fecha_dia date = '2023-01-01',--cast(getdate() as date),
@v_count_origen int,
@v_count_destino int,
@v_nombre_proceso varchar(100) = 'sp_carga_dim_diario',
@v_mensaje_error  varchar(3000) = ''
begin try 
	exec dbo.sp_carga_log_process @v_nombre_proceso,'I',@v_mensaje_error
	begin 

		if @v_max_fecha_destino is not null
			begin
			print('entra aca')
			----- Y LE RESTAMOS 7 DIAS ---
				set @v_fecha_dia = dateadd(day,-15,@v_max_fecha_destino)

				delete from [dbo].[log_por_ag_y_servicio]
				where [fecha]>=@v_fecha_dia
			end

	    /* Reemplaza VISTA [dbo].[Trafico_para_comp_Dim]-172.30.2.199 */
		
		 select 
			 case 
				when ca.servicio = 'bnf salientes' and cast(fecha as date) < '2022-08-01' then 'bnf cobranzas' else ca.servicio
			 end as servicio
			,fecha as fecha 
			,count(*)as 'recibidas' ,  sum(aten_totales) as 'atendidas'
			,case when sum(aten_totales)= 0 then 0 else (sum(para_tmo)/ sum(aten_totales)) 
			 end as tmo
			--,sum(case when (util is null or util = 0) then 0 else convert(int,util)end) sal_contactos_utiles
			,sum(case when ([tpo_aten]> 0 and [codificacion]<>'n/a') then 1 else 0 end) sal_voz_humana
			--,case 
			-- when (sum(case when ([tpo_aten]> 0 and [codificacion]<>'n/a') then 1 else 0 end)) = 0 
			--			then 0
			-- else 
			--	cast(sum(case when (util is null or util = 0) then 0 else convert(int,util)end) as float)/
			--	cast(sum(case when ([tpo_aten]> 0 and [codificacion]<>'n/a') then 1 else 0 end) as float)
			--	end as '%_contactacion real'
			into #trafico_para_comp_dim
			from [dbo].[llamadas_detalle_por_campana] ca
			where  ca.fecha >= @v_fecha_dia
			group by 
			servicio
			,fecha 
			/*   [Log_por_servicio]     */

			INSERT INTO [dbo].[dim_diario]
           ([camp_dimensionamiento]
           ,[fecha]
           ,[horas_dim]
           ,[dim_recibidas]
           ,[dim_atendidas]
           ,[dim_aht]
           ,[recibidas_trafico]
           ,[tmo_trafico]
           ,[contactacion_dimensionado]
           --,[porc_contactacion_real]
		   --,[porc_pp_contactacion]
           ,[porc_dim_recibidas]
           ,[porc_dim_tmo]
           ,[recibidas]
           ,[atendidas]
           ,[porc_atencion_real]
           ,[dim_porc_atención]
           ,[log_hs_join]
           ,[porc_variacion_positiva]
           ,[porc_variacion_negativa]
		)
			select  
			 case 
				when  dim.[campaña] = 'experta art' then 'experta_entrante'
				when dim.campaña = 'bnf salientes' and cast(dim.día as date)  < '2022-08-01'  then 'bnf cobranzas'
				when dim.campaña = 'bnf saliente' and cast(dim.día as date)  < '2022-08-01'  then 'bnf cobranzas'
				else upper( dim.[campaña])
			  end as  'camp_dimensionamiento'	
			,cast(dim.[día] as date ) as fecha
			,[horas] as 'horas dim'
			,[llamadas recibidas] as 'dim recibidas'
			,[llamadas atendidas] as 'dim atendidas'
			,dim.aht	as 'dim aht'
			,t.recibidas as 'recibidas trafico'
			,t.tmo as 'tmo trafico'
			,case when (dim.[%] ='' or dim.[%] = '#ref!'or dim.[%] = '#div/0!')then 0 else cast(dim.[%]as float)/*replace(dim.[%],'.',',')*/ end as 'contactacion dimensionado'
			--,t.[porc_contactacion_real] 		  
			--,case when (case when (dim.[%] ='' or dim.[%] = '#ref!'or dim.[%] = '#div/0!')
			--	  then 0 else  cast(dim.[%]as float) end ) = 0 then 0
			--		else ((t.[porc_contactacion_real] - (case when (dim.[%] ='' or dim.[%] = '#ref!' or dim.[%] = '#div/0!')
			--	then 0 else  cast(dim.[%]as float) end ) ) /(case when (dim.[%] ='' or dim.[%] = '#ref!'or dim.[%] = '#div/0!')then 0 else  cast(dim.[%]as float) end ) )
			--	end as '% pp contactacion'	
 
		  ,case
			when [llamadas recibidas] = 0 then 0
			else round(((t.recibidas - round([llamadas recibidas],0)) /round([llamadas recibidas],0) ),2)
			end as '% dim recibidas'
		  ,case
		  when dim.aht = 0 then 0 
		  else ((t.tmo -dim.aht ) / dim.aht)
		  end as '% dim tmo'
		  ,t.recibidas 
		  ,t.atendidas
		  ,case
			when t.atendidas = 0 then 0
			else round(cast((cast(t.atendidas as float)/cast(t.recibidas as float)) as float),2)
			end as '% atencion real'
		, cast(dim.[% de atención]as float) as [dim % de atención]
	
		,cast(l.[log en seg]/3600 as float )  as 'log en hs del join'
		,a.[% variacion] as [% variacion +]
		,a.[% variacion]*-1 as [% variacion -]
	  from [reportes_bi].[sgi].[dimdiario] dim 
	   left join #trafico_para_comp_dim  t on cast(dim.[día] as date) = t.[fecha] and 
	   case 
		when  dim.[campaña] = 'experta art' then 'experta_entrante'
		else upper( dim.[campaña])
		end = t.servicio 
		left join log_por_servicio l  on cast(dim.[día] as date ) = l.fecha and case 
		when dim.[campaña] = 'experta art' then 'experta_entrante'
		else upper( dim.[campaña])
		end = l.[servicio_relacion_pbi] 
		left join reportes_bi..obj_adherencia  a on   cast(l.[log en seg]/3600 as float ) between  cast(a.[horas minimas]as  float)   and cast(a.[horas maximas]as float)  
	  where cast(dim.[día] as date )>= @v_fecha_dia


	end
	exec dbo.sp_carga_log_process @v_nombre_proceso,'F',@v_mensaje_error
end try
begin catch
		select @v_mensaje_error = ERROR_MESSAGE()

		exec dbo.sp_carga_log_process @v_nombre_proceso,'E',@v_mensaje_error
end catch



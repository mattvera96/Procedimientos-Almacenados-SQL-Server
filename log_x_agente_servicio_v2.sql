use Reportes_BI

select * from historicaldata.contactresultdetail
where campaign = 'cemdoe_sal_leads'
AND CAST(DATE AS DATE)='2023-01-03' AND Result = 'CONNECTED'
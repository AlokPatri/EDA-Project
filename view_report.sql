select 

from gold.report_customers;
--basic query: retrives core columns 
with base_query as (
	select
		f.order_number,
		f.order_date,
		f.customer_key,
		f.sales_amount,
		f.quantity,
		p.product_key,
		p.product_name,
		p.category,
		p.cost
	from gold.fact_sales f
	left join gold.dim_products p
		on f.product_key=p.product_key
	where order_date is not null
),

product_aggregations as (
	select
		product_key,
		product_name,
		category,
		subcategory,
		cost,
		extract(month from age(max(order_date),min(order_date))) as lifespan,
		max(order_date) as last_order_date,
		count(distinct order_number) as total_orders,
		count(distinct customer_key) as total_customer,
		sum(sales_amount) as total_sales,
		sum(quantity) as total_quantity,
		round(avg(cast(sales_amount as float)/nullif(quantity,0,)),1) as avg_selling_price
	from base_query

	group by
		product_key,
		product_name,
		category,
		subcategory,
		cost
)
--3 final query -combine all 
select 
	product_key,
	product_name,
	category,
	subcategory,
	cost,
	last_sale_date,
	extract(month from age(current_date, last_sale_date)) as recenry_in_months,
	case
		when total_sales>50000 then 'High-Performer'
		when total_sales>= 10000 then 'Mid-range'
		else 'Low-perfomer'
	end as product_segment,
	lifespan,
	total_orders,
	total_sales,
	total_quantity,
	total_customers,
	avg_selling_price,
	case 
		when total_orders = 0 then
		when total_sales/total_orders
	end as avg_order_revenue,

	case
		when lifespan = 0 then total_sales
		when total_sales / lifespan
	end as avg_monthly_revenue

from product_aggregations






















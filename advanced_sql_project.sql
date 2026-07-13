create schema gold;

CREATE TABLE gold.dim_customers(
	customer_key int,
	customer_id int,
	customer_number varchar(50),
	first_name varchar(50),
	last_name varchar(50),
	country varchar(50),
	marital_status varchar(50),
	gender varchar(50),
	birthdate date,
	create_date date
);

CREATE TABLE gold.dim_products(
	product_key int ,
	product_id int ,
	product_number varchar(50) ,
	product_name varchar(50) ,
	category_id varchar(50) ,
	category varchar(50) ,
	subcategory varchar(50) ,
	maintenance varchar(50) ,
	cost int,
	product_line varchar(50),
	start_date date 
);

CREATE TABLE gold.fact_sales(
	order_number varchar(50),
	product_key int,
	customer_key int,
	order_date date,
	shipping_date date,
	due_date date,
	sales_amount int,
	quantity int,
	price int 
);

TRUNCATE TABLE gold.dim_customers;

TRUNCATE TABLE gold.dim_products;

TRUNCATE TABLE gold.fact_sales;

-- analyze sales performance over time
 select 
 extract(year from order_date) as order_year,
 sum(sales_amount) as total_sales,
 count(distinct customer_key) as total_customers,
 sum(quantity) as total_quantity
 from gold.fact_sales
 where order_date is not null
 group by extract(year from order_date)
 order by extract(year from order_date);


select 
extract(year from order_date),
 extract(month from order_date) as order_month,
 sum(sales_amount) as total_sales,
 count(distinct customer_key) as total_customers,
 sum(quantity) as total_quantity
 from gold.fact_sales
 where order_date is not null
 group by extract(year from order_date),extract(month from order_date)
 order by extract(year from order_date),extract(month from order_date);

--
select 
 date_trunc('month',order_date)::date as order_year,
 sum(sales_amount) as total_sales,
 count(distinct customer_key) as total_customers,
 sum(quantity) as total_quantity
 from gold.fact_sales
 where order_date is not null
 group by date_trunc('month',order_date)::date
 order by  date_trunc('month',order_date)::date;

--
 -- 
-- cumulative analysis

-- (aggregate the data progressively over time helps to 
-- understand whether our business is growing or declining.)

-- using aggregate window funtion
/* calculate the total sales per month and the running
total of sales over time */
select 
order_date,
total_sales,
sum(total_sales) over(order by order_date) as running_total_sales,
avg(avg_price) over(order by order_date) as moving_avg_price
from
(
select 
date_trunc('month', order_date)::date as order_date,
sum(sales_amount) as total_sales,
avg(price) as avg_price
from gold.fact_sales
where order_date is not null
group by date_trunc('month', order_date)::date
);

 -- performance analysis---
 /* comparing the current value to a target value.*/
 --help measure success and compare performance
 
/* ( analyze the yearly performance of products by comparing
each products sales to both, it's avg sales performance
and the previou year's sales) */
-- 1st thing
with yearly_product_sales as (
select 
extract(year from order_date) as order_year,
p.product_name,
sum(f.sales_amount) as current_sales
from gold.fact_sales f
left join gold.dim_products p
on f.product_key=p.product_key
where f.order_date is not null
group by extract(year from order_date), p.product_name
)
select 
order_year,
product_name,
current_sales,
avg(current_sales) over(partition by product_name) as avg_sales,
current_sales - avg(current_sales) over(partition by product_name) as diff_avg,
case 
	when current_sales -avg(current_sales) over(partition by product_name)>0 then 'Above avg'
	when current_sales -avg(current_sales) over(partition by product_name)<0 then 'Below avg'
	else 'avg'
end avg_change 
from yearly_product_sales
order by product_name, order_year
;


--some extra changes
with yearly_product_sales as (
select 
extract(year from order_date) as order_year,
p.product_name,
sum(f.sales_amount) as current_sales
from gold.fact_sales f
left join gold.dim_products p
on f.product_key=p.product_key
where f.order_date is not null
group by extract(year from order_date), p.product_name
)
select 
order_year,
product_name,
current_sales,
avg(current_sales) over(partition by product_name) as avg_sales,
current_sales - avg(current_sales) over(partition by product_name) as diff_avg,
case 
	when current_sales -avg(current_sales) over(partition by product_name)>0 then 'Above avg'
	when current_sales -avg(current_sales) over(partition by product_name)<0 then 'Below avg'
	else 'avg'
end avg_change,
lag(current_sales) over(partition by product_name order by order_year) py_sales,
current_sales - lag(current_sales) over(partition by product_name order by order_year) as diff_py,
case 
	when current_sales - lag(current_sales) over(partition by product_name order by order_year)>0 then 'Increase'
	when current_sales - lag(current_sales) over(partition by product_name order by order_year)<0 then 'Decrease'
end py_change
from yearly_product_sales
order by product_name, order_year
; 


---- part-to-analysis
/* analyze how an individual paart is performing compared to the 
overall allowing us to udnersand which category has the greatest 
impact on the business */

-- which categories contribute the most to overall sales 
WITH category_sales AS (
    SELECT 
        category, 
        SUM(sales_amount) AS total_sales
    FROM gold.fact_sales f
    LEFT JOIN gold.dim_products p
        ON p.product_key = f.product_key
    GROUP BY category
)

SELECT 
    category,
    total_sales,
    SUM(total_sales) OVER () AS overall_sales,
    CONCAT(
        ROUND(
            (total_sales::NUMERIC / SUM(total_sales) OVER ()) * 100, 
            3
        ),
        '%'
    ) AS percentage_of_total
FROM category_sales
ORDER BY total_sales DESC;


--  data segmentation 

 /* group the data based on a specific rnage.
 helps understand the orrelation between two measures */

 /* sement products into cost ranges and count how many products
 fall into each segment */

with product_segments as (
 select 
 product_key,
 product_name,
 cost,
 case 
 	when cost < 100 then 'below 100'
	 when cost between 100 and 500 then '100-500'
	 when cost between 500 and 1000 then '500-1000'
	 else 'Above 1000'
	end cost_range
from gold.dim_products
)
select 
cost_range,
count(product_key) as total_products
from product_segments
group by cost_range
order by total_products desc;
	 


--Q2
-- group customers into three segments based on their spedning behavior
--      vip: at least 12 month of history and spending more the $5000.
--      regular: at least 12 months of history but spending $5000 or less.
--      new: lifespand less than 12 months.

with customer_spending as (
select 
c.customer_key,
sum(f.sales_amount) as total_spending,
min(order_date) as first_order,
max(order_date) as last_order,
extract(year from age(max(order_date), min(order_date)))*12 + extract(month from age(max(order_date), min(order_date))) as lifespan
from gold.fact_sales f
left join gold.dim_customers c
on f.customer_key=c.customer_key
group by c.customer_key)

select 
customer_segment,
count(customer_key) as total_customers
from (
	select 
	customer_key,
	case when lifespan >= 12 and total_spending > 5000 then 'VIP'
		 when lifespan >= 12 and total_spending <=5000 then 'Regular'
		 else 'New'
	end customer_segment
	from customer_spending) 
group by customer_segment
order by total_customers desc
;


--    customer reporting 

/* base query : retrives core columns from tables */
create view gold.report_customers as 
with base_query as (
 select 
 f.order_number,
 f.product_key,
 f.order_date,
 f.sales_amount,
 f.quantity,
 c.customer_key,
 c.customer_number,
 concat(c.first_name, ' ', c.last_name) as customer_name,
 extract(year from age(current_date, c.birthdate)) as age
 from gold.fact_sales f
 left join gold.dim_customers c
 on c.customer_key=f.customer_key
 where order_date is not null
 ),
customer_aggregation as (
/* customer aggregation: summarizes key metriecs at the customer level*/
 select 
	 customer_key,
	 customer_number,
	 customer_name,
	 age,
	 count(distinct order_number) as total_orders,
	 sum(sales_amount) as total_sales,
	 sum(quantity) as total_quantity,
	 count(distinct product_key) as total_products,
	 max(order_date) as last_order_date,
	 extract(year from age(max(order_date),min(order_date)))*12 + extract(month from age(max(order_date), min(order_date))) as lifespan
from base_query
	 GROUP BY 
	    customer_key,
	    customer_number,
	    customer_name,
	    age)

 select 
 	customer_key,
	customer_number,
	customer_name,
	age,
	 case 
	 		when age < 20 then 'Under 20'
			 when age between 20 and 29 then '20-29'
			 when age between 30 and 39 then '30-39'
			 when age between 40 and 49 then '40-49'
			 else '50 and above'
	end as age_group,
	case when lifespan >= 12 and total_sales > 5000 then 'VIP'
		 when lifespan >= 12 and total_sales <=5000 then 'Regular'
		 else 'New'
	end customer_segment,
	last_order_date,
	extract(month from age(current_date,last_order_date)) as recency,
	total_orders,
	total_sales,
	total_quantity,
	total_products,
	lifespan,
	--compute avg order value
	case when total_sales = 0 then 0
		else total_sales / total_orders
	end as avg_order_value,

	-- compute avg monthly spend
	case when lifespan = 0 then total_sales
		 else total_sales / lifespan
	end as avg_monthly_spend
from customer_aggregation
;



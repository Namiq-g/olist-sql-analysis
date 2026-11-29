-- =====================================================================
-- Olist Brazilian E-Commerce: SQL Analysis (Oracle)
-- Tables: customers, orders, order_items, products, category_translation
-- Note: date columns are stored as VARCHAR2, so TO_DATE(SUBSTR(...)) is used.
-- =====================================================================


-- 1. Order count by status
-- Question: how are orders distributed across statuses?
-- Technique: GROUP BY, COUNT
select order_status, count(*) as order_count
from orders
group by order_status
order by order_count desc;


-- 2. Order count by customer state
-- Question: which states place the most orders?
-- Technique: JOIN, GROUP BY
select customer_state, count(*) as order_count
from orders o
join customers c
  on o.customer_id = c.customer_id
group by c.customer_state
order by order_count desc;


-- 3. Unique customers by state
-- Question: how many real customers are in each state?
-- Note: customer_id is new for every order, so customer_unique_id is used.
-- Technique: COUNT(DISTINCT)
select customer_state, count(distinct customer_unique_id) as unique_customer_count
from customers
group by customer_state
order by unique_customer_count desc;


-- 4. Monthly order count
-- Question: how does order volume change over time?
-- Technique: date conversion (TO_DATE, SUBSTR, TO_CHAR)
select to_char(to_date(substr(order_purchase_timestamp, 1, 10), 'YYYY-MM-DD'), 'YYYY-MM') as order_month,
       count(*) as order_count
from orders
group by to_char(to_date(substr(order_purchase_timestamp, 1, 10), 'YYYY-MM-DD'), 'YYYY-MM')
order by order_month;


-- 5. Monthly revenue (delivered orders only)
-- Question: how much revenue does each month generate?
-- Technique: JOIN, SUM, filtering with WHERE
select to_char(to_date(substr(order_purchase_timestamp, 1, 10), 'YYYY-MM-DD'), 'YYYY-MM') as order_month,
       round(sum(oi.price), 2) as total_revenue
from orders o
join order_items oi
  on oi.order_id = o.order_id
where o.order_status = 'delivered'
group by to_char(to_date(substr(order_purchase_timestamp, 1, 10), 'YYYY-MM-DD'), 'YYYY-MM')
order by order_month;


-- 6. Top 10 categories by revenue
-- Question: which product categories bring in the most revenue?
-- Technique: multi-table JOIN, LEFT JOIN with NVL fallback, FETCH FIRST
select nvl(t.product_category_name_english, p.product_category_name) as category,
       round(sum(oi.price), 2) as total_revenue
from orders o
join order_items oi
  on o.order_id = oi.order_id
join products p
  on p.product_id = oi.product_id
left join category_translation t
  on t.product_category_name = p.product_category_name
where o.order_status = 'delivered'
group by nvl(t.product_category_name_english, p.product_category_name)
order by total_revenue desc
fetch first 10 rows only;


-- 7. On-time vs late deliveries
-- Question: how many orders arrived after the promised date?
-- Technique: CASE WHEN
select case
         when to_date(substr(order_delivered_customer_date, 1, 10), 'YYYY-MM-DD')
            > to_date(substr(order_estimated_delivery_date, 1, 10), 'YYYY-MM-DD')
         then 'late'
         else 'on_time'
       end as delivery_status,
       count(*) as total_orders
from orders
where order_status = 'delivered'
  and order_delivered_customer_date is not null
group by case
           when to_date(substr(order_delivered_customer_date, 1, 10), 'YYYY-MM-DD')
              > to_date(substr(order_estimated_delivery_date, 1, 10), 'YYYY-MM-DD')
           then 'late'
           else 'on_time'
         end;


-- 8. Late delivery rate and average delivery time
-- Question: what share of orders is late, and how many days does delivery take?
-- Technique: inline view (subquery in FROM), date arithmetic
select count(*) as total_orders,
       sum(is_late) as late_orders,
       round(sum(is_late) / count(*) * 100, 2) as late_percentage,
       round(avg(delivered_date - purchase_date), 1) as avg_delivery_days
from (
    select to_date(substr(order_purchase_timestamp, 1, 10), 'YYYY-MM-DD') as purchase_date,
           to_date(substr(order_delivered_customer_date, 1, 10), 'YYYY-MM-DD') as delivered_date,
           case
             when to_date(substr(order_delivered_customer_date, 1, 10), 'YYYY-MM-DD')
                > to_date(substr(order_estimated_delivery_date, 1, 10), 'YYYY-MM-DD')
             then 1
             else 0
           end as is_late
    from orders
    where order_status = 'delivered'
      and order_delivered_customer_date is not null
);


-- 9. Month-over-month revenue growth
-- Question: how much does revenue grow or fall compared to the previous month?
-- Technique: CTE, LAG window function
with monthly as (
    select to_char(to_date(substr(order_purchase_timestamp, 1, 10), 'YYYY-MM-DD'), 'YYYY-MM') as order_month,
           round(sum(oi.price), 2) as total_revenue
    from orders o
    join order_items oi
      on o.order_id = oi.order_id
    where o.order_status = 'delivered'
    group by to_char(to_date(substr(order_purchase_timestamp, 1, 10), 'YYYY-MM-DD'), 'YYYY-MM')
)
select order_month,
       total_revenue,
       lag(total_revenue) over (order by order_month) as prev_month_revenue,
       round((total_revenue - lag(total_revenue) over (order by order_month))
             / lag(total_revenue) over (order by order_month) * 100, 2) as growth_pct
from monthly
order by order_month;


-- 10. Top 3 products in each category
-- Question: which products generate the most revenue within their category?
-- Technique: multiple CTEs, RANK() with PARTITION BY
with product_revenue as (
    select nvl(t.product_category_name_english, p.product_category_name) as category,
           p.product_id,
           round(sum(oi.price), 2) as total_revenue
    from order_items oi
    join orders o
      on oi.order_id = o.order_id
    join products p
      on p.product_id = oi.product_id
    left join category_translation t
      on t.product_category_name = p.product_category_name
    where o.order_status = 'delivered'
    group by nvl(t.product_category_name_english, p.product_category_name), p.product_id
),
ranked as (
    select category,
           product_id,
           total_revenue,
           rank() over (partition by category order by total_revenue desc) as category_rank
    from product_revenue
)
select category, product_id, total_revenue, category_rank
from ranked
where category_rank <= 3
order by category, category_rank;


-- 11. Cumulative (running total) revenue
-- Question: how does total revenue build up over time?
-- Technique: SUM() OVER (ORDER BY ...)
with monthly as (
    select to_char(to_date(substr(o.order_purchase_timestamp, 1, 10), 'YYYY-MM-DD'), 'YYYY-MM') as order_month,
           round(sum(oi.price), 2) as total_revenue
    from orders o
    join order_items oi
      on o.order_id = oi.order_id
    where o.order_status = 'delivered'
    group by to_char(to_date(substr(o.order_purchase_timestamp, 1, 10), 'YYYY-MM-DD'), 'YYYY-MM')
)
select order_month,
       total_revenue,
       sum(total_revenue) over (order by order_month) as cumulative_revenue
from monthly
order by order_month;


-- 12. Customer segmentation by spending
-- Question: how much revenue comes from the top 25% of customers vs the rest?
-- Technique: NTILE, window function over aggregates
with customer_spent as (
    select c.customer_unique_id,
           round(sum(oi.price), 2) as total_spent
    from orders o
    join customers c
      on o.customer_id = c.customer_id
    join order_items oi
      on oi.order_id = o.order_id
    where o.order_status = 'delivered'
    group by c.customer_unique_id
),
segmented as (
    select customer_unique_id,
           total_spent,
           ntile(4) over (order by total_spent desc) as spent_group
    from customer_spent
)
select spent_group,
       count(*) as customer_count,
       round(sum(total_spent), 2) as group_revenue,
       round(100 * sum(total_spent) / sum(sum(total_spent)) over (), 2) as revenue_share_pct
from segmented
group by spent_group
order by spent_group;


-- 13. Sellers with above-average revenue
-- Question: which sellers earn more than the average seller?
-- Technique: scalar subquery in HAVING
select oi.seller_id,
       count(distinct o.order_id) as order_count,
       round(sum(oi.price), 2) as seller_revenue
from order_items oi
join orders o
  on o.order_id = oi.order_id
where o.order_status = 'delivered'
group by oi.seller_id
having sum(oi.price) > (
    select avg(seller_total)
    from (
        select sum(oi2.price) as seller_total
        from order_items oi2
        join orders o2
          on oi2.order_id = o2.order_id
        where o2.order_status = 'delivered'
        group by oi2.seller_id
    )
)
order by seller_revenue desc
fetch first 10 rows only;


-- 14. Customers spending above their state average
-- Question: who are the biggest spenders relative to their own state?
-- Technique: two inline views joined on state (subqueries in FROM)
select cs.customer_state,
       cs.customer_unique_id,
       cs.total_spent,
       round(sa.avg_spent, 2) as state_avg_spent
from (
    select c.customer_state,
           c.customer_unique_id,
           round(sum(oi.price), 2) as total_spent
    from orders o
    join customers c
      on o.customer_id = c.customer_id
    join order_items oi
      on o.order_id = oi.order_id
    where o.order_status = 'delivered'
    group by c.customer_state, c.customer_unique_id
) cs
join (
    select customer_state,
           avg(total_spent) as avg_spent
    from (
        select c2.customer_state,
               c2.customer_unique_id,
               sum(oi2.price) as total_spent
        from orders o2
        join customers c2
          on o2.customer_id = c2.customer_id
        join order_items oi2
          on o2.order_id = oi2.order_id
        where o2.order_status = 'delivered'
        group by c2.customer_state, c2.customer_unique_id
    )
    group by customer_state
) sa
  on cs.customer_state = sa.customer_state
where cs.total_spent > sa.avg_spent
order by cs.total_spent desc
fetch first 10 rows only;

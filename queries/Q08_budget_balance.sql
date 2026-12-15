\encoding UTF8
-- 사업·예산항목별 예산·승인 지출·잔액·집행률 조회.
-- q08_year: 사업연도 또는 ALL(기본 ALL)
-- 승인 지출만 잔액·집행률에 반영한다. 무지출 항목도 포함하며 0원 예산의 집행률은 NULL이다.

\if :{?q08_year}
\else
\set q08_year ALL
\endif
\pset null '-'

\echo '=== Q08 사업·예산항목별 예산·승인지출·잔액·집행률 / 연도:' :q08_year

WITH approved AS (
    SELECT project_id, budget_item_id,
           sum(amount) AS amount, count(*) AS cnt
      FROM expenditure
     WHERE status = 'APPROVED'
     GROUP BY project_id, budget_item_id
), pending AS (
    SELECT project_id, budget_item_id, sum(amount) AS amount
      FROM expenditure
     WHERE status = 'PENDING'
     GROUP BY project_id, budget_item_id
), base AS (
    SELECT bp.project_id,
           bp.project_year,
           bp.project_phase,
           bp.project_name,
           bi.item_code,
           bi.item_name,
           ib.status                      AS budget_status,
           ib.initial_amount,
           ib.expenditure_limit,
           COALESCE(a.amount, 0)          AS approved_amount,
           COALESCE(a.cnt, 0)             AS approved_count,
           COALESCE(pd.amount, 0)         AS pending_amount
      FROM initial_budget ib
      JOIN budget_project bp ON bp.project_id = ib.project_id
      JOIN budget_item bi    ON bi.budget_item_id = ib.budget_item_id
      LEFT JOIN approved a   ON a.project_id = ib.project_id
                            AND a.budget_item_id = ib.budget_item_id
      LEFT JOIN pending pd   ON pd.project_id = ib.project_id
                            AND pd.budget_item_id = ib.budget_item_id
     WHERE :'q08_year' = 'ALL' OR bp.project_year::text = :'q08_year'
)
SELECT project_year                                                    AS 사업연도,
       project_phase                                                   AS 차수,
       CASE WHEN GROUPING(item_code) = 1 THEN '◆ 사업 소계'
            ELSE item_name END                                         AS 예산항목,
       item_code                                                       AS 항목코드,
       sum(initial_amount)                                             AS 최초예산,
       sum(expenditure_limit)                                          AS 지출한도,
       sum(approved_amount)                                            AS 승인지출,
       sum(approved_count)                                             AS 승인건수,
       sum(initial_amount - approved_amount)                           AS 잔액,
       sum(expenditure_limit - approved_amount)                        AS 한도잔여,
       round(100.0 * sum(approved_amount) / NULLIF(sum(initial_amount), 0), 2) AS 집행률,
       sum(pending_amount)                                             AS 대기금액
  FROM base
 GROUP BY GROUPING SETS (
       (project_id, project_year, project_phase, item_code, item_name),
       (project_id, project_year, project_phase)
 )
 ORDER BY project_year, project_phase, GROUPING(item_code), item_code;

\encoding UTF8
-- ROLLBACK 직전에 불러와 테스트 결과를 출력한다.
\pset null '-'
SELECT no                                       AS 번호,
       CASE WHEN pass THEN 'PASS' ELSE 'FAIL' END AS 결과,
       item                                     AS 항목,
       detail                                   AS 상세
  FROM t_result
 ORDER BY no;

SELECT count(*)                          AS 전체,
       count(*) FILTER (WHERE pass)      AS 통과,
       count(*) FILTER (WHERE NOT pass)  AS 실패
  FROM t_result;

-- 실패하면 데이터를 롤백하고 비정상 종료해 자동 검증에도 실패를 전달한다.
SELECT NOT EXISTS(SELECT FROM t_result WHERE NOT pass) AS test_file_passed \gset
\if :test_file_passed
\else
ROLLBACK;
DO $$ BEGIN RAISE EXCEPTION 'SQL test assertions failed'; END $$;
\endif

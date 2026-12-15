\encoding UTF8
\set ON_ERROR_STOP on
CREATE OR REPLACE FUNCTION pbl3.fn_survey_followup(p_asof TIMESTAMPTZ, p_source TEXT DEFAULT 'pbl3',
                                                   p_include_same_program BOOLEAN DEFAULT TRUE)
RETURNS TABLE(response_id BIGINT,followup_status TEXT,rejoined BOOLEAN,opportunity_count BIGINT)
LANGUAGE sql STABLE SET search_path = pg_catalog, pbl3 AS $$
WITH b AS (
    SELECT x.response_id, x.student_no, x.program_id, x.submitted_at, x.submitted_at + interval '90 days' AS horizon
      FROM pbl3.v_survey_insight_base x
     WHERE p_source = 'pbl3' AND x.is_latest AND x.is_completed
), ev AS NOT MATERIALIZED (
    SELECT c.student_no, c.program_id, c.session_id,
           (c.session_date + c.start_time) AT TIME ZONE 'Asia/Seoul' AS scheduled_at,
           c.attended
      FROM pbl3.mv_candidate c
     WHERE c.session_status = 'COMPLETED'
), facts AS (
    SELECT b.response_id, b.submitted_at, b.horizon,
           EXISTS (SELECT 1 FROM ev
                    WHERE ev.student_no = b.student_no AND ev.attended
                      AND (p_include_same_program OR ev.program_id <> b.program_id)
                      AND ev.scheduled_at > b.submitted_at AND ev.scheduled_at <= least(b.horizon, p_asof)) AS positive,
           (SELECT count(*) FROM ev
             WHERE ev.student_no = b.student_no
               AND (p_include_same_program OR ev.program_id <> b.program_id)
               AND ev.scheduled_at > b.submitted_at AND ev.scheduled_at <= least(b.horizon, p_asof)) AS opportunities
      FROM b
), states AS (
    SELECT f.*, CASE
        WHEN p_asof IS NULL OR NOT isfinite(p_asof) OR f.submitted_at < c.observed_from THEN '기록 범위 불명'
        WHEN least(c.observed_through, p_asof) < f.horizon THEN '관찰 기간 부족'
        WHEN f.opportunities = 0 THEN '후속 기회 없음'
        ELSE '관찰 완료' END AS state
      FROM facts f
     CROSS JOIN pbl3.participation_coverage c
)
SELECT s.response_id, s.state,
       CASE WHEN s.state = '관찰 완료' THEN s.positive END,
       s.opportunities
  FROM states s
$$;

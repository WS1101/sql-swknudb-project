-- 시연용 psql 설정
-- 실패한 문장만 롤백해 시연을 계속한다.
\set ON_ERROR_STOP off
\set ON_ERROR_ROLLBACK on
\set ECHO queries
\pset pager off
\pset null '-'
\encoding UTF8

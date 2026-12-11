\encoding UTF8
\set ON_ERROR_STOP on
-- New disposable cluster only; all fixtures roll back, sequences do not.
-- Complement T03's TOPCIT interval tests with both academic-term schemas.
BEGIN;
SET LOCAL statement_timeout='30s';
DO $$
DECLARE blocked boolean;
BEGIN
 IF current_database()<>'swknu_audit_business' THEN RAISE EXCEPTION 'Sandbox guard failed'; END IF;

 INSERT INTO public.academic_term(term_year,term_code,start_date,end_date)
 VALUES(2099,'1',DATE '2099-01-01',DATE '2099-01-31');
 blocked:=false;
 BEGIN
  INSERT INTO public.academic_term(term_year,term_code,start_date,end_date)
  VALUES(2099,'S',DATE '2099-01-31',DATE '2099-02-28');
 EXCEPTION WHEN exclusion_violation THEN blocked:=true;
 END;
 IF NOT blocked THEN RAISE EXCEPTION 'X01 inclusive shared endpoint was accepted'; END IF;
 RAISE NOTICE 'X01 public academic term shared endpoint blocked: PASS';
 INSERT INTO public.academic_term(term_year,term_code,start_date,end_date)
 VALUES(2099,'S',DATE '2099-02-01',DATE '2099-02-28');
 RAISE NOTICE 'X02 public academic term next-day interval accepted: PASS';

 INSERT INTO pbl3.academic_term(term_year,term_code,start_date,end_date)
 VALUES(2099,'1',DATE '2099-01-01',DATE '2099-01-31');
 blocked:=false;
 BEGIN
  INSERT INTO pbl3.academic_term(term_year,term_code,start_date,end_date)
  VALUES(2099,'S',DATE '2099-01-31',DATE '2099-02-28');
 EXCEPTION WHEN exclusion_violation THEN blocked:=true;
 END;
 IF NOT blocked THEN RAISE EXCEPTION 'X03 inclusive shared endpoint was accepted'; END IF;
 RAISE NOTICE 'X03 PBL3 academic term shared endpoint blocked: PASS';
 INSERT INTO pbl3.academic_term(term_year,term_code,start_date,end_date)
 VALUES(2099,'S',DATE '2099-02-01',DATE '2099-02-28');
 RAISE NOTICE 'X04 PBL3 academic term next-day interval accepted: PASS';
END $$;
ROLLBACK;

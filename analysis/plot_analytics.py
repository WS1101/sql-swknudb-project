"""Produce slide-ready PNG/SVG/PDF and an offline report from measured audit data.

Also supports the README's original two-CSV analytics workflow when --current
is omitted. No network, external scripts or database write permissions needed.
"""
from __future__ import annotations

import argparse
import csv
from collections import Counter
import html
import json
import os
from pathlib import Path

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.backends.backend_pdf import PdfPages
from matplotlib import font_manager
import numpy as np

ROOT=Path(__file__).resolve().parents[1]


def read(path):return json.loads(path.read_text(encoding='utf-8-sig'))


def setup():
    have={f.name for f in font_manager.fontManager.ttflist}
    for name in ['Malgun Gothic','Noto Sans CJK KR','NanumGothic','AppleGothic']:
        if name in have:
            plt.rcParams['font.family']=name;break
    plt.rcParams.update({'axes.unicode_minus':False,'axes.spines.top':False,'axes.spines.right':False,
                         'figure.facecolor':'#fbfcfe','axes.facecolor':'#fbfcfe','font.size':10})


def csv_charts(data,out):
    import pandas as pd
    f=pd.read_csv(data/'student_features.csv');s=pd.read_csv(data/'satisfaction_summary.csv')
    fig,ax=plt.subplots(1,2,figsize=(12,5),layout='constrained')
    f.groupby('grade').approved_mileage.mean().plot.bar(ax=ax[0],color='#3468af',rot=0)
    ax[0].set(title='학년별 평균 승인 마일리지',xlabel='학년',ylabel='마일리지')
    g=s.groupby('program_type_name')[['score_sum','score_count']].sum()
    (g.score_sum/g.score_count).plot.barh(ax=ax[1],color='#258879')
    ax[1].set(title='프로그램 유형별 만족도 (합계/문항 수)',xlim=(0,5),xlabel='점수')
    out.mkdir(parents=True,exist_ok=True)
    for ext in ['png','svg','pdf']:fig.savefig(out/f'analytics.{ext}',dpi=180)
    plt.close(fig)


def audit_charts(current,baseline,out):
    out.mkdir(parents=True,exist_ok=True)
    result=read(current/'results.json');perf=read(current/'performance.json');stats=read(current/'statistics.json')
    base=read(baseline/'results.json') if baseline and (baseline/'results.json').exists() else None
    baseperf=read(baseline/'performance.json') if base else {}
    figures=[]
    def save(fig,name):
        figures.append((name,fig))
        for ext in ['png','svg']:fig.savefig(out/(name+'.'+ext),dpi=180)

    labels=['Current'] if base is None else ['Baseline','Current']
    rows=[result] if base is None else [base,result]
    fig,ax=plt.subplots(figsize=(8,4),layout='constrained')
    for i,r in enumerate(rows):
        ax.barh(i,r['passed'],color='#238577',label='Pass' if i==0 else None)
        ax.barh(i,r['failed'],left=r['passed'],color='#bd493d',label='Fail' if i==0 else None)
        ax.text(r['passed']+r['failed']+4,i,f"{r['passed']} pass / {r['failed']} fail",va='center')
    ax.set(yticks=range(len(labels)),yticklabels=labels,xlabel='Executed assertions',title='실제 PostgreSQL 검증 결과 (범위별 항목 수는 다를 수 있음)')
    ax.set_xlim(0,max(r['passed']+r['failed'] for r in rows)*1.45);ax.legend(loc='lower right')
    save(fig,'01_checks')

    names=list(perf);fig,axes=plt.subplots(1,len(names),figsize=(14,4.4),layout='constrained')
    perfrows=[]
    for ax,name in zip(axes,names):
        sets=[perf[name]['samples_ms']] if not base else [baseperf[name]['samples_ms'],perf[name]['samples_ms']]
        ax.boxplot(sets,tick_labels=labels,showmeans=True)
        ax.set(title=name,ylabel='ms (client fetch included)',ylim=(0,None));ax.tick_params(axis='x',rotation=25)
        for label,values in zip(labels,sets):
            perfrows.append({'query':name,'phase':label,'n':len(values),'median_ms':float(np.median(values)),
                             'p95_ms':float(np.percentile(values,95)),'rows':perf[name]['rows']})
    fig.suptitle('조회 성능: 워밍업 1회 뒤 20회 측정 · 동일 로컬 호스트 · 합성 데이터')
    save(fig,'02_performance')
    with (out/'performance.csv').open('w',encoding='utf-8-sig',newline='') as f:
        w=csv.DictWriter(f,fieldnames=list(perfrows[0]));w.writeheader();w.writerows(perfrows)

    categories=sorted({x[0] for x in stats['score_distribution']})
    fig,ax=plt.subplots(figsize=(9,4.5),layout='constrained');left=np.zeros(len(categories))
    for score,color in zip(range(1,6),['#bd493d','#d78b62','#d4c39c','#7aafa1','#238577']):
        n=np.array([sum(x[2] for x in stats['score_distribution'] if x[0]==cat and x[1]==score) for cat in categories])
        ax.barh(categories,n,left=left,color=color,label=str(score));left+=n
    ax.set(title='PBL3 완료 설문의 문항 점수 분포',xlabel='문항 응답 수');ax.legend(title='점수',ncol=5)
    save(fig,'03_survey_scores')

    fig,ax=plt.subplots(figsize=(8,4.5),layout='constrained')
    budget=stats['budget'];years=[str(x[0]) for x in budget]
    initial=np.array([float(x[1])/1e6 for x in budget]);used=np.array([float(x[3])/1e6 for x in budget])
    ax.bar(years,used,label='승인 지출',color='#3468af');ax.bar(years,initial-used,bottom=used,label='최초예산 기준 잔액',color='#d6e3f4')
    for i,x in enumerate(budget):ax.text(i,initial[i]+5,f'{100*used[i]/initial[i]:.2f}% 집행',ha='center')
    ax.set(title='미션 2: 승인 지출과 최초예산 기준 잔액',ylabel='백만 원',ylim=(0,max(initial)*1.15));ax.legend()
    save(fig,'04_budget')

    fig,ax=plt.subplots(figsize=(8,4.5),layout='constrained')
    for i,(conflict,total,registered,attended) in enumerate(stats['participation']):
        ax.bar(i,100*registered/total,color='#bd7046' if conflict else '#3468af')
        ax.text(i,100*registered/total+.1,f'{registered:,}/{total:,}',ha='center')
    ax.set(xticks=[0,1],xticklabels=['수업 충돌 없음','수업 충돌 있음'],ylabel='신청 비율 (%)',title='수업 충돌별 신청 비율 (단순 연관 비교)')
    ax.set_ylim(0,max(100*r[2]/r[1] for r in stats['participation'])*1.25)
    save(fig,'05_participation')

    with PdfPages(out/'presentation.pdf') as pdf:
        for _,fig in figures:pdf.savefig(fig);plt.close(fig)
    common=[]
    if base:
        old={x['name']:x for x in base['results']}
        for item in result['results']:
            if item['name'] in old:common.append((item['name'],old[item['name']]['passed'],item['passed']))
    comparison={'common_checks':len(common),'common_failures_before':sum(not b for _,b,_ in common),
                'common_failures_after':sum(not a for _,_,a in common),'current_passed':result['passed'],
                'current_failed':result['failed'],'baseline_passed':base['passed'] if base else None,
                'baseline_failed':base['failed'] if base else None}
    (out/'comparison.json').write_text(json.dumps(comparison,indent=2),encoding='utf-8')
    with (out/'assertions.csv').open('w',encoding='utf-8-sig',newline='') as f:
        w=csv.DictWriter(f,fieldnames=['name','category','passed','milliseconds','detail']);w.writeheader();w.writerows(result['results'])
    failures=''.join(f'<tr><td>{html.escape(x["name"])}</td><td>{html.escape(str(x["detail"]))}</td></tr>' for x in result['results'] if not x['passed'])
    table=''.join(f'<tr><td>{html.escape(r["query"])}</td><td>{r["phase"]}</td><td>{r["n"]}</td><td>{r["median_ms"]:.3f}</td><td>{r["p95_ms"]:.3f}</td><td>{r["rows"]}</td></tr>' for r in perfrows)
    model=stats.get('model',[])
    modeltext=html.escape(json.dumps(model,ensure_ascii=False,default=str))
    p1=read(current/'satisfaction_model.json') if (current/'satisfaction_model.json').exists() else {}
    p1rows=''.join(f'<tr><td>{html.escape(m["model"])}</td><td>{m["accuracy"]:.4f}</td><td>{m["precision"]:.4f}</td><td>{m["recall"]:.4f}</td><td>{m["f1"]:.4f}</td><td>{m["roc_auc"]:.4f}</td></tr>' for m in p1.get('metrics',[]))
    followup=read(current/'followup_performance.json') if (current/'followup_performance.json').exists() else {}
    pictures=''.join(f'<figure><img src="{name}.svg" alt="{name}"></figure>' for name,_ in figures)
    page=f'''<!doctype html><html lang="ko"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>시스템 검증 결과</title>
<style>body{{font:16px/1.7 system-ui;max-width:1100px;margin:40px auto;padding:0 24px;color:#183047;background:#fbfcfe}}table{{border-collapse:collapse;width:100%}}td,th{{padding:8px;border-bottom:1px solid #d1dce5;text-align:left}}img{{width:100%}}pre{{white-space:pre-wrap}}figure{{margin:32px 0}}</style>
<h1>SW중심대학사업 시스템 검증</h1><p>측정 시각: {html.escape(result['utc'])} · {html.escape(result['postgresql'])}</p>
<p>현재 <b>{result['passed']} 통과 / {result['failed']} 실패</b>. 같은 이름의 검증 {comparison['common_checks']}개: 실패 {comparison['common_failures_before']} → {comparison['common_failures_after']}.</p>
<p>실행 데이터는 저장소의 <b>합성 시드</b>입니다. 테스트·시간·DB 통계는 실제 실행에서 측정했습니다. 실제 학생 성과·운영 부하·인과효과를 나타내지 않습니다. PostgreSQL 독립 backend PID는 results.json에 보존합니다. warm-cache 측정이며 운영 SLO를 대신하지 않습니다.</p>
{pictures}<h2>조회 성능</h2><table><tr><th>조회</th><th>단계</th><th>측정 수</th><th>중앙값 ms</th><th>P95 ms</th><th>행 수</th></tr>{table}</table>
<h2>참여 모델 재측정</h2><pre>{modeltext}</pre><p>시간으로 분리한 평가이며 같은 학생이 다른 회차에 등장할 수 있습니다. 새 학생에 대한 일반화 성능은 별도 검증 대상입니다.</p>
<h2>만족도 재참여 모델</h2><p>학습 {p1.get('train_n','—')}건 · 평가 {p1.get('test_n','—')}건 · 학생 중복 {p1.get('student_overlap','—')}명. 라벨 90일 관찰과 학생·시간 분리를 적용했습니다. 다수 클래스 기준선과 함께 비교하며 운영 개선의 인과효과로 해석하지 않습니다.</p>
<table><tr><th>모델</th><th>정확도</th><th>정밀도</th><th>재현율</th><th>F1</th><th>ROC AUC</th></tr>{p1rows}</table>
<p>재참여 SQL은 수정 전 5초 제한에서 57014로 중단됐습니다. 수정 후 5회 측정 중앙값은 {followup.get('seconds',0):.3f}초입니다. 중단된 원본의 실제 완료 시간은 측정하지 않았습니다.</p>
<h2>실패 항목</h2><table>{failures or '<tr><td>없음</td></tr>'}</table><p><a href="presentation.pdf">발표용 PDF</a> · <a href="performance.csv">성능 CSV</a> · <a href="assertions.csv">검증 CSV</a></p></html>'''
    (out/'index.html').write_text(page,encoding='utf-8')
    print(json.dumps(comparison,ensure_ascii=False))


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--current',type=Path);p.add_argument('--baseline',type=Path)
    p.add_argument('--out',type=Path,default=ROOT/'analysis/charts')
    p.add_argument('--data',type=Path,default=ROOT/'analysis/data')
    a=p.parse_args();setup()
    if a.current:audit_charts(a.current,a.baseline,a.out)
    else:csv_charts(a.data,a.out)


if __name__=='__main__':main()

import { useEffect, useState } from 'react'
import { loadSubmissions, type Application, type Submission } from '../lib/data'
import { daysTo, loadDocTypes, loadDocs, typeName, worksNow, type DocType, type Worker, type WorkerDoc } from '../lib/workers'
import type { Lang } from '../lib/i18n'
import { Icon } from './ui'

// "What next": the head of the stage block in a person's card. One sentence about what the manager does now,
// a line about why, and where needed a button that leads there. The tint follows the state, as on every block:
// sage "on the way", amber "waiting too long", brick "something ran out".
// It only reads what the card already knows (stage, offers to clients, documents); it decides nothing.

type Tone = 'go' | 'heed' | 'stop'
export type Step = { title: string; sub?: string; tone: Tone; action?: { label: string; run: () => void }; works?: boolean }

const TEXT = {
  ru: {
    label: 'Что дальше',
    newTitle: 'Возьмите в проверку или откажите', newSub: (n: number) => (n ? `Новая заявка, ждёт ${n} дн.` : 'Новая заявка, пришла сегодня.'),
    reviewTitle: 'Свяжитесь с человеком и назначьте интервью', reviewSub: (n: number) => `В проверке ${n} дн.`,
    interviewTitle: 'Проведите интервью и предложите клиенту', interviewSub: (n: number) => `На интервью ${n} дн.`, toCv: 'CV для клиента',
    askTitle: 'Спросите клиента и отметьте итог', askSub: (c: string, n: number) => (n ? `CV у ${c} без ответа ${n} дн.` : `CV отправлено ${c} сегодня.`), openClient: 'Открыть клиента',
    waitTitle: 'Ждём ответ клиента', waitSub: (n: number) => `На этапе ${n} дн.`,
    approvedTitle: 'Подпишите документы и отметьте этап', approvedSub: 'Клиент утвердил.',
    signedTitle: 'Отметьте, когда человек выйдет на работу', signedSub: 'Документы подписаны.',
    nextIs: (s: string) => `Дальше: ${s}`, inStage: (n: number) => `На этапе ${n} дн.`,
    expiredTitle: (d: string) => `Загрузите новый документ: ${d}`, expiredSub: (n: number) => `Просрочен ${n} дн.`,
    missingTitle: (d: string) => `Добавьте документы: ${d}`, missingSub: 'Обязательные для работника.',
    soonTitle: (d: string) => `Обновите заранее: ${d}`, soonSub: (n: number) => (n === 0 ? 'Срок кончается сегодня.' : `Срок кончается через ${n} дн.`), toDocs: 'К документам',
    worksTitle: (c?: string | null) => (c ? `Уже работает у клиента ${c}` : 'Человек уже работает'), worksSub: 'По другой заявке. Эту можно оставить как есть.', openThat: 'Открыть ту заявку',
  },
  en: {
    label: 'What next',
    newTitle: 'Take into review or refuse', newSub: (n: number) => (n ? `A new application, waiting ${n} d.` : 'A new application, came today.'),
    reviewTitle: 'Contact the person and set an interview', reviewSub: (n: number) => `In review for ${n} d.`,
    interviewTitle: 'Hold the interview and offer to a client', interviewSub: (n: number) => `At interview for ${n} d.`, toCv: 'CV for the client',
    askTitle: 'Ask the client and mark the outcome', askSub: (c: string, n: number) => (n ? `The CV at ${c} has no answer for ${n} d.` : `The CV went to ${c} today.`), openClient: 'Open the client',
    waitTitle: 'Waiting for the client', waitSub: (n: number) => `At this stage for ${n} d.`,
    approvedTitle: 'Sign the documents and mark the stage', approvedSub: 'The client approved.',
    signedTitle: 'Mark when the person starts work', signedSub: 'The documents are signed.',
    nextIs: (s: string) => `Next: ${s}`, inStage: (n: number) => `At this stage for ${n} d.`,
    expiredTitle: (d: string) => `Upload a new document: ${d}`, expiredSub: (n: number) => `Ran out ${n} d. ago.`,
    missingTitle: (d: string) => `Add documents: ${d}`, missingSub: 'Required for a worker.',
    soonTitle: (d: string) => `Renew in advance: ${d}`, soonSub: (n: number) => (n === 0 ? 'Ends today.' : `Ends in ${n} d.`), toDocs: 'To the documents',
    worksTitle: (c?: string | null) => (c ? `Already works at ${c}` : 'This person already works'), worksSub: 'From another application. This one can stay as it is.', openThat: 'Open that application',
  },
} as const

const EXPECTED: Record<string, string> = { review: 'interview', interview: 'submitted', submitted: 'approved', approved: 'documents_signed', documents_signed: 'started' }
const scrollTo = (selector: string) => document.querySelector(selector)?.scrollIntoView({ behavior: 'smooth', block: 'start' })

export function NextStep({ app, days, next, nextLabel, worker, hasSource, lang, version, onOpenApp, onGo, phone }: {
  app: Application; days: number; next: string | null; nextLabel: string; worker: Worker | null; hasSource: boolean
  lang: Lang; version: number; onOpenApp: (id: string) => void; onGo: (path: string) => void; phone: boolean
}) {
  const x = TEXT[lang]
  const candidateId = app.candidate.id
  const working = app.status === 'started' && worker?.status === 'working' && (!worker.source_application_id || worker.source_application_id === app.id)
  const [subs, setSubs] = useState<Submission[]>([])
  const [docs, setDocs] = useState<{ docs: WorkerDoc[]; types: DocType[] } | null>(null)
  useEffect(() => {
    let live = true
    if (app.status === 'submitted') loadSubmissions({ candidateId }).then((s) => live && setSubs(s)).catch(() => live && setSubs([]))
    else setSubs([])
    return () => { live = false }
  }, [candidateId, app.status, version])
  useEffect(() => {
    let live = true
    if (working) Promise.all([loadDocs(candidateId), loadDocTypes()]).then(([d, ty]) => live && setDocs({ docs: d, types: ty })).catch(() => live && setDocs(null))
    else setDocs(null)
    return () => { live = false }
  }, [candidateId, working, version])

  const step = ((): Step | null => {
    if (worksNow(worker, app.id, app.status)) {
      return { works: true, tone: 'go', title: x.worksTitle(worker?.client_name), sub: x.worksSub,
        action: hasSource && worker?.source_application_id ? { label: x.openThat, run: () => onOpenApp(worker.source_application_id!) } : undefined }
    }
    const late: Tone = days >= 5 ? 'heed' : 'go'
    const generic = (): Step | null => (next ? { tone: late, title: x.nextIs(nextLabel), sub: x.inStage(days) } : null)
    switch (app.status) {
      case 'new': return { tone: days >= 2 ? 'heed' : 'go', title: x.newTitle, sub: x.newSub(days) }
      case 'review': return next === EXPECTED.review ? { tone: late, title: x.reviewTitle, sub: x.reviewSub(days) } : generic()
      case 'interview': return next === EXPECTED.interview
        ? { tone: late, title: x.interviewTitle, sub: x.interviewSub(days), action: { label: x.toCv, run: () => scrollTo('[role=dialog] [data-client-cv]') } } : generic()
      case 'submitted': {
        const waiting = subs.filter((s) => (s.outcome === 'sent' || s.outcome === 'interview') && (!s.vacancy_id || !app.vacancy || s.vacancy_id === app.vacancy.id))[0]
        if (!waiting) return { tone: late, title: x.waitTitle, sub: x.waitSub(days) }
        const n = Math.max(0, Math.floor((Date.now() - Date.parse(waiting.sent_at)) / 86_400_000))
        return { tone: n >= 3 ? 'heed' : 'go', title: x.askTitle, sub: x.askSub(waiting.client?.name ?? '—', n), action: { label: x.openClient, run: () => onGo(`/clients/${waiting.client_id}`) } }
      }
      case 'approved': return next === EXPECTED.approved ? { tone: late, title: x.approvedTitle, sub: x.approvedSub } : generic()
      case 'documents_signed': return next === EXPECTED.documents_signed ? { tone: late, title: x.signedTitle, sub: x.signedSub } : generic()
      case 'started': {
        if (!working || !docs) return null
        const toDocs = { label: x.toDocs, run: () => scrollTo('[role=dialog] [data-docs-block]') }
        const current = docs.docs.filter((d) => !d.replaced_at)
        const name = (id: string) => typeName(docs.types.find((ty) => ty.id === id), lang)
        const dated = current.filter((d) => d.expires_on).map((d) => ({ d, n: daysTo(d.expires_on!) })).sort((a, b) => a.n - b.n)
        const out = dated.filter((e) => e.n < 0)
        if (out.length) return { tone: 'stop', title: x.expiredTitle(out.map((e) => name(e.d.type_id)).join(', ')), sub: x.expiredSub(-out[0].n), action: toDocs }
        const missing = docs.types.filter((ty) => ty.active && ty.required && !current.some((d) => d.type_id === ty.id))
        if (missing.length) return { tone: 'stop', title: x.missingTitle(missing.map((ty) => typeName(ty, lang)).join(', ')), sub: x.missingSub, action: toDocs }
        const soon = dated.filter((e) => e.n <= 60)
        if (soon.length) return { tone: 'heed', title: x.soonTitle(name(soon[0].d.type_id)), sub: x.soonSub(soon[0].n), action: toDocs }
        return null
      }
      default: return null
    }
  })()
  if (!step) return null

  const ring = step.tone === 'stop' ? 'text-stop shadow-[inset_0_0_0_1px_color-mix(in_srgb,var(--color-stop)_35%,var(--color-line2))]'
    : step.tone === 'heed' ? 'text-heed shadow-[inset_0_0_0_1px_color-mix(in_srgb,var(--color-heed)_35%,var(--color-line2))]'
    : 'text-go shadow-[inset_0_0_0_1px_color-mix(in_srgb,var(--color-go)_35%,var(--color-line2))]'
  return (
    <div data-next-step data-tone={step.tone} data-works-now={step.works ? '' : undefined} role="note"
      className={`-mx-4 -mt-4 mb-0.5 flex items-center gap-x-3.5 gap-y-3 rounded-t-xl border-b border-line px-4 py-3.5 lg:px-[18px] tint-${step.tone} ${phone ? 'flex-wrap' : ''}`}>
      <span aria-hidden="true" className={`flex h-[30px] w-[30px] shrink-0 items-center justify-center rounded-full bg-sheet ${ring}`}><Icon name="arrow" size={14} strokeWidth={2} /></span>
      <span className="flex min-w-0 flex-1 flex-col gap-px">
        <span className="text-t1 text-muted">{x.label}</span>
        <span className="text-[15px] leading-[1.3] font-[650] tracking-[-.008em] text-ink lg:text-t4">{step.title}</span>
        {step.sub && <span className="mt-0.5 text-t2 text-muted">{step.sub}</span>}
      </span>
      {step.action && (
        <button type="button" onClick={step.action.run}
          className={`inline-flex shrink-0 items-center justify-center gap-1.5 rounded-[9px] bg-sheet px-3 text-t3 font-semibold text-ink shadow-[inset_0_0_0_1px_var(--color-line2)] hover:bg-hover ${phone ? 'h-11 w-full' : 'h-[34px]'}`}>
          {step.action.label} <Icon name="arrow" size={14} strokeWidth={2} />
        </button>
      )}
    </div>
  )
}
